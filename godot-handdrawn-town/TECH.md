# TECH · 纸屿钟楼

Godot **4.6 stable** / **GL Compatibility** / 正交等轴轨道 / 1280×720 默认，可 1920×1080。
目标机：macOS + **Intel HD Graphics 6000**（1536MB，OpenGL 4.1 Compatibility）。

## 1. 架构

| 文件 | 职责 |
| --- | --- |
| `scripts/main.gd` | 入口：太阳方向、纸感淡入、视角预设、HUD 事件、FPS 统计、描边宽度随缩放 |
| `scripts/orbit_camera.gd` | 正交轨道相机：拖拽环绕/俯仰、滚轮缩放、右键平移、自动环绕、平滑趋近 |
| `scripts/town_builder.gd` | 调色板/材质、岛体、广场、溪流、喷泉、钟面贴图、合批提交、动态生命初始化 |
| `scripts/town_buildings.gd` | 钟楼 + 8 栋房屋（参数化：墙高/屋顶/山墙/背窗/店铺） |
| `scripts/town_props.gd` | 树/灌木/草花/岩石/灯/长椅/市集/石桥/三角旗/水车/菜园 |
| `scripts/town_kit.gd` | 几何工具箱：box/cyl/cone/torus/ico/blob/disc、平面着色、溪流 ribbon、材质工厂 |
| `scripts/town_batch.gd` | 按「分组 × 材质」合并 ArrayMesh；static/foliage 额外合并反向外壳描边 |
| `scripts/town_life.gd` | 指针、MultiMesh 泡泡烟、鸟、喷泉涟漪/水花、水车旋转 |
| `scripts/hud.gd` | 代码构建的中文纸感 HUD（标题卡/视角胶囊/操作卡/字幕） |
| `shaders/toon_handdrawn.gdshader` | 手绘 toon：世界纸纹、三阶受光、暗面排线、树冠风摆 |
| `shaders/outline.gdshader` | 反向外壳墨线，按世界位置抖动，宽度由相机缩放驱动 |
| `shaders/water_handdrawn.gdshader` | 手绘水：流动笔触/白沫/同心涟漪，unshaded + cull_disabled |
| `shaders/paper_overlay.gdshader` | 全屏纸感后处理（screen texture + 噪声 + 暖纸暗角） |

## 2. 手绘视觉系统

### 2.1 色板（sRGB）
- 墨线 `#453a32`；纸背景 `#f4ecd9`；草 `#a7bd86`；土 `#b98f62`；沙 `#dcc394`；石 `#bcb39d`。
- 屋墙：奶油 `#f0e0c2`、蜜桃 `#efcdaa`、鼠尾草 `#cfd9b4`、深奶油 `#e9d3ae`。
- 屋顶：砖红 `#b75e4c`、橙 `#c9874e`、玫瑰 `#b87a7a`、青 `#6c978b`、蓝 `#7a8fa2`、芥末 `#c79a55`、紫 `#927086`、石板 `#6d7f8c`。
- 水：深 `#6ba7a1`、浅 `#9fd0c3`、白沫 `#eaf3e7`。金 `#d6ae5c`。

### 2.2 受光
- DirectionalLight `#ffe9cc`，能量 1.95，方向由 `main.gd` 用 `look_at(-SUN_DIR)` 对齐材质排线的 `sun_dir = (-0.48, 0.80, 0.36)`；阴影 2048、soft。
- 反方向补光 `#c7d9db`，能量 0.5，照亮岛底。
- Environment：背景纸色、ambient color 0.93/0.90/0.82、ambient energy **0.82**、Filmic。
- Toon 的 `light()` 用三阶：`band_min 0.50 → 1.0`，高光 +0.09；避免死黑，保留水彩通透。

### 2.3 纸纹 / 墨线
- 每个 toon 像素叠加世界空间低频纤维 + 高频颗粒（`paper_grain 0.085`，地面 0.10），物体转动时纹理不滑动。
- 暗面交叉排线：`hatch_amount` 0–0.12 × hatch 线，按世界坐标采样；墙/屋顶/土崖轻量使用。
- 描边：反向外壳，`cull_front`，世界位置 hash 控制宽度抖动；宽度由 `main.gd` 随相机 size 映射 `size * 0.00118`（clamp 0.016–0.07），树叶描边 ×0.68。缩放时屏幕线宽稳定约 1.5–2px。
- 全屏 `paper_overlay`：screen texture 采样 → 高频颗粒 0.05 + 纤维 0.04 + 暖纸洗色 0.35 + 奶油暗角 0.20；不改变几何亮度结构。

### 2.4 水
- 溪流是带 UV 的 ribbon（u 横向，v 沿长度）；水 shader 用两层噪声 + 流动浅色笔触 + 深色勾线 + 岸边白沫；`wave_amp 0.014` 做微起伏。
- 喷泉水面是扁平圆柱（`water_disc`），同心涟漪用 UV 半径方向的 sin 环，参数 0.16，避免抢戏。
- 瀑布使用同一 shader 的高流速版本，`cull_disabled` 保证任意视角可见。

## 3. 几何与合批

- **静态合批**：`TownKit` 的 box/cyl/cone/torus/ico/blob 把变换烘进顶点，按 `group|material` 合并成 ArrayMesh；约 60 个 MeshInstance。
- **描边合批**：static/foliage 各合并一份全几何到反向外壳 Mesh，共 2 个描边 draw；阴影关闭。
- **动态/独立对象**：时钟指针、泡泡烟 MultiMesh、鸟、喷泉涟漪/粒子、水车、广场圆盘、喷泉石构。
- **面数**：源场景 88,284 三角面（约 209k prims/frame 含阴影/后处理）。

### 3.1 绕序与法线（重要）
Godot 4.6 Compatibility 下，`SurfaceTool.generate_normals()` 产生的法线与我们用数学叉积判断的“外”方向相反；自建网格最初全部显示为暗面/内壁。实测修正：
1. 原生 PrimitiveMesh（Box/Cylinder/Torus）保持原生绕序，`deindex()+generate_normals()` 后**不再翻法线**。
2. 自建三角网格（岛体、山墙、ico、ribbon、blob）统一反向绕序：顶面数学叉积朝下（Godot 正面朝上），`generate_normals()` 后即外法线；不要额外翻转。

### 3.2 平面圆盘合批问题（已知限制 / workaround）
广场圆盘与喷泉石座（大而平的圆盘/圆柱顶盖）并入 SurfaceTool 合批后，在 Compatibility 下顶盖不显示（同一网格单独 MeshInstance 则正常；水因为 `cull_disabled` 正常）。尝试过法线翻转、自定义圆盘、UV、分离材质均无法在合批中稳定复现；最终将**广场圆盘与喷泉石构作为独立 MeshInstance3D + 独立描边**（约 6 个额外 draw），问题消失。TECH 记录为观察到的 Compatibility 合批限制，不是最终画面缺陷。

### 3.3 圆润树冠
`TownKit.blob()`：SphereMesh(10×6) → 去索引 → 以方向哈希扰动顶点（同一方向共享抖动，闭合无缝）→ 平面着色；每棵树 6 团 + 1 团底部暗面，风摆 shader 作用于整团。

## 4. 相机 / 动画

- 正交 `Camera3D`，默认 size 40.5，目标 (0,3.6,0)，yaw 34°，pitch 29°；缩放 9–54；拖拽阻尼 8.5/s。
- 预设：全景 / 钟楼（size 29, pitch 10）/ 喷泉（size 12, pitch 44）/ 溪桥（size 14, pitch 32）；`main.set_custom_view` 供媒体工具使用。
- 树冠风摆：`hand_sway` 以世界位置错相，叶团幅度 0.075。
- 泡泡烟：3 个烟囱 × 7 个球，相位循环上升 3.3m、随相位放大/收尾；奶油球 + 墨色反向外壳（MultiMesh 2 层）。
- 飞鸟：5 只，Node3D + 双翼 pivot，绕岛盘旋 + 8rad/s 拍翼，scale 0.58。
- 喷泉：6 道静态水弧 ribbon + 40 粒 CPU 粒子 + 4 圈扩散涟漪（TorusMesh，透明 StandardMaterial）。
- 指针：4 面 × 分/时 = 8 根，10:10 起始；分针 2 分钟/圈，时针 24 分钟/圈（演示速度）。
- 水车：单合并 Mesh，绕 X 轴 0.85 rad/s。

## 5. 性能

测试命令（真实 GPU、SubViewport 目标分辨率、VSync 关、自动环绕 5s、HUD 关闭）：

```bash
godot --path . -s tools/bench_town.gd -- 1280 720 1
godot --path . -s tools/bench_town.gd -- 1920 1080 1
godot --path . -s tools/bench_town.gd -- 1920 1080 2
```

| 结果 | 值 |
| --- | --- |
| 1280×720 MSAA 2× | 平均 **62.8** FPS，1% low 43.3 |
| 1920×1080 MSAA 2× | 平均 **45.9** FPS，1% low 28.9 |
| 1920×1080 MSAA 4× | 平均 **34.0** FPS，1% low 21.7 |

- 默认项目 MSAA 2×；截图使用 4×（HUD 截图切到 2× 以显示真实 1080p 2× 的约 40 FPS）。
- 性能优化：mottle 从 4 octave fbm 改为单层 vnoise；静态合批；描边单独合并；树叶/花等无描边组；阴影 2048；MSAA 2×。
- 性能监视约 342 draws / 209k prims per frame @1080p（含阴影 pass、独立圆盘/喷泉、后处理）。

## 6. 验证

```bash
# 1. 无 GPU smoke（场景/相机/HUD/生命对象）
godot --headless --path . -s tools/smoke_town.gd
#    -> SMOKE meshes=72 outlines=5 / SMOKE_TOWN_OK

# 2. 真实 GPU 启动，检查 console
godot --path . --quit-after 120
#    -> TOWN_BUILD_OK draws=60 tris=88284；无 ERROR/SCRIPT ERROR/SHADER ERROR

# 3. 1920×1080 截图矩阵
godot --path . -s tools/screenshot_town.gd
#    -> 9 张 docs/shots/*.png (1920x1080)

# 4. 10s 视频（300 帧 @30fps）
godot --path . --fixed-fps 30 -s tools/video_town.gd
#    -> /tmp/paper_isle_frames/frame_000..299.png
```

## 7. 已知限制

- 这是一个**视觉/技术 demo**：没有玩法、碰撞、音频、存档或完整 UI 重系统；只有轨道相机 + 视角预设 + HUD 开关。
- 中文 HUD 依赖系统字体回退（macOS 正常）；未分发字体文件，极简 Linux 无 CJK 字体时可能缺字。
- 1080p MSAA 4× 的 1% low 低于 30（21.7），默认建议 2×（45.9）；720p 2× 62.8 满足 Intel 30fps+。
- 广场/喷泉独立网格是为规避 Compatibility 合批平面圆盘问题的工作区；不影响最终画面。
- 参考视频只用于视觉语言；未使用其下载包或任何素材。详见 `CREDITS.md`。
