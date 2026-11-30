# 纸屿钟楼 · Paper Isle Town

原创 **3D 低模手绘漂浮小镇** · Godot 4.6 / GL Compatibility · 等轴轨道相机

> 视觉语言参考 B 站《分享两个AI做的小玩意儿_手绘小镇+体素风格俯视视角》（BV1vEy2zQE6E / b23.tv/S1tand4，UP 布兰德儿老蒋）的左侧小镇。
> **没有下载或复制**参考工程的下载包、视频素材、AI 资产、场景/角色/UI/品牌；本项目几何、材质、着色器、钟面贴图、UI 与标志全部程序化原创。

## 效果展示

![九宫格：全景 / 钟楼 / 房屋 / 喷泉 / 溪桥 / 细节 / 反向环绕 / 岛与瀑布 / HUD](docs/shots/00_contact_sheet.png)

![钟楼与泡泡炊烟](docs/shots/01_clocktower.png)

![喷泉广场](docs/shots/03_fountain.png)

10 秒演示（1280×720 / 30fps）：

![演示 GIF](docs/media/paper_isle_town_10s.gif)

[完整视频 MP4](docs/media/paper_isle_town_10s.mp4)

全部 1920×1080 截图在 [`docs/shots/`](docs/shots)：全景、钟楼、房屋、喷泉、溪流石桥、钟面细节、反向环绕、岛体瀑布、中文 HUD。

## 运行

```bash
# 仓库根目录
godot --path godot-handdrawn-town

# 或
cd godot-handdrawn-town && godot .
```

- 引擎：**Godot 4.6 stable**，GL Compatibility。
- 默认窗口 **1280×720**，可拉伸到 1920×1080；HUD 使用 `canvas_items` 缩放。
- 实测 GPU：**Intel HD Graphics 6000**（1536MB），macOS OpenGL 4.1 Compatibility。

## 操作

| 操作 | 功能 |
| --- | --- |
| 鼠标左键拖拽 | 环绕 / 俯仰（正交轨道） |
| 滚轮 | 缩放（9–54，正交 size） |
| 鼠标右键 / 中键拖拽 | 平移视点 |
| `空格` | 自动环绕开 / 关 |
| `1` `2` `3` `4` | 全景 / 钟楼 / 喷泉 / 溪桥 预设 |
| `R` | 复位相机 |
| `H` | 隐藏 / 显示 HUD |
| 底部按钮 | 4 个视角预设 + 自动环绕 |

## 场景与视觉

- **漂浮纸岛**：手写径向网格，草皮顶面、土壤唇线、四层崖壁、垂草、崖壁岩块、底部碎岩；前方溪流从岛缘落成瀑布。
- **钟楼**：石基、木构塔身、窄窗、四向钟室、四坡尖顶、顶饰旗帜；**四面钟盘**（程序化 256² 手绘表盘贴图）+ 8 根 3D 指针，初始 10:10，慢速走针。8 栋彩色屋顶房屋：奶油/蜜桃/鼠尾草墙，红/橙/青/蓝/紫/芥末/玫瑰/石板屋顶，木构架、山墙圆窗、花箱、烟囱、背面窗、店铺雨棚和货摊。
- **广场喷泉**：圆形石铺广场、深色石缘、长椅、灯柱、市集摊、花圃；喷泉石盆/立柱/上盘、六道水弧、粒子水花、扩散涟漪。
- **溪流 / 石桥 / 水车**：蜿蜒溪带、沙滩、湿土、踏脚石、岸边碎石；带石栏与台阶的小石桥；转动的木水车；岛缘瀑布与泡沫。
- **生活感**：树冠风摆（顶点动画）、泡泡炊烟（多实例球 + 墨壳描边）、5 只盘旋飞鸟、三角旗、花园菜畦、花朵与草簇。
- **手绘材质**：反向外壳墨线（世界位置抖动 + 缩放保持屏幕线宽）、三阶受光 toon、世界空间纸纹/水彩斑、暗面交叉排线、手绘水纹、全屏纸感后处理（暖纸洗色 + 纤维颗粒 + 奶油暗角）。
- **原创保证**：0 外部模型/贴图/字体文件；钟面贴图与 UI 标志在运行时程序化绘制。

## 性能（真实 GPU，Intel HD 6000，VSync 关，自动环绕 5s）

| 分辨率 | MSAA | 平均 FPS | 1% low | 备注 |
| --- | --- | --- | --- | --- |
| 1280×720 | 2× | **62.8** | 43.3 | 项目默认 |
| 1920×1080 | 2× | **45.9** | 28.9 | 1080p 可运行 |
| 1920×1080 | 4× | **34.0** | 21.7 | 截图使用 4× |

- 场景源三角面 **88,284**；合批静态 Mesh 约 **60** 个 draw（加描边/阴影/独立广场喷泉/后处理，性能监视约 342 draws、209k prims/frame @1080p）。
- 合批：同材质低模零件合并为 ArrayMesh；独立网格仅广场圆盘、喷泉石构等极少数。详见 `TECH.md`。

## 媒体与验证

- 1920×1080 截图 9 张：`docs/shots/00_overview.png` … `08_hud.png`（HUD 截图用 2× MSAA 以显示真实 1080p 2× 下约 40 FPS）。
- 10s MP4：`docs/media/paper_isle_town_10s.mp4`；GIF：`docs/media/paper_isle_town_10s.gif`。
- Smoke：`godot --headless --path . -s tools/smoke_town.gd` → `SMOKE_TOWN_OK`。
- 真实 GPU 启动日志：`TOWN_BUILD_OK draws=60 tris=88284`，无 `ERROR / SCRIPT ERROR / SHADER ERROR`。
- 性能命令：`godot --path . -s tools/bench_town.gd -- 1280 720 1`。

## 文件结构

```
godot-handdrawn-town/
├── scenes/main.tscn
├── scripts/           # main / orbit_camera / hud / town_builder / buildings / props / life / kit / batch
├── shaders/           # toon、outline、water、paper_overlay + 公共噪声/风摆 include
├── tools/             # smoke / bench / 1920 截图 / 10s 视频
├── docs/shots/        # 9 张 1920×1080 + 九宫格
├── docs/media/        # 10s MP4 + GIF
├── docs/迭代记录.md    # 每轮问题、参数、修复
├── TECH.md            # 架构、着色器、合批、性能、验证
└── CREDITS.md         # 参考范围、原创声明、许可
```

## 原创与许可

- 参考视频仅用于确认“手绘浮岛 / 钟楼 / 彩色屋顶 / 喷泉 / 溪流 / 泡泡烟 / 三角旗”的**视觉语言**。
- 未使用视频帧、下载包、AI 生成资产或作者品牌；所有几何/材质/贴图/UI 为本项目原创程序化内容。
- Godot Engine 4.6（MIT）。中文 HUD 使用系统字体回退，未分发任何字体文件。
- 如需商用或二次发布，请保留本项目的原创说明并注明来源；不要搬运参考作者的品牌或素材。
