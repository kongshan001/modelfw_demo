# TECH · Water Reflection Lab（水面三层 / 倒影四步）

- 引擎：Godot 4.6.stable · GL Compatibility · 2D（参考视频本身也是 2D 像素画，不需要 3D 例外）
- 目标：1280×720 窗口；世界内部 640×360、2× 最近邻；倒影 RT 320×180（半分辨率）；Intel HD Graphics 6000 30fps+
- 任务：T-20261204-003（game-engineer）
- 来源拆解：[`参考拆解.md`](参考拆解.md) · 对照：[`复刻来源与效果对照.md`](复刻来源与效果对照.md)
- 迭代记录：[`迭代记录.md`](迭代记录.md) · 验收日志：[`QA.md`](QA.md)

## 1. 结论先行

1. 水面是**一个 shader 内的三层**：底色/深度/双层漂移 + 22×11 风格网格波 + 高光/泡沫/岸边白边。三层各自有 bool uniform 与参数，可独立开关。
2. 倒影是**独立反射世界 + 320×180 RT 相机**：每个贴水物件以脚底为轴生成镜像 Sprite；风车另绘“底板”倒影图；水面 shader 采样 RT，依次做扰动、遮罩、染色/菲涅尔/距离淡出。四步均可独立开关，也有 1→4 的逐步对比。
3. 交互统一写入 **160×90 涟漪扰动场**：鼠标点击、雨滴、鱼、角色脚步、落叶都写同一张高度场；水面 shader 取梯度扰动倒影 UV 并生成高光。
4. 实测 1280×720 / vsync off / 8s 采样：**170.6 FPS，P95 8.99ms，P99 11.10ms，dc 110（UI）/49（隐藏 UI）**；雨 133.1 FPS；倒影关 168.8 FPS。RT 320×180。
5. 复用了 GT-R01（倒角距离/深度归一/sRGB）、GT-R04（动态网格雨/涟漪池）、GT-R06（半分辨率倒影 RT/相机同步/关倒影停 RT）、GT-R07（脚底轴镜像/像素吸附）、GT-T01（交付流程）；新做的是 2D 逐物件镜像 RT、扰动场驱动倒影、网格波 shader、程序化原创场景与整套逐步调试。

## 2. 工程结构

```text
godot-water-reflection-lab/
├─ project.godot                  GL Compatibility、1280×720、nearest、canvas_items
├─ scenes/main.tscn               只有根 Control；其余在 main.gd 构建
├─ scripts/
│  ├─ main.gd                     视口/相机/世界/反射/生命/UI/输入/参数/重置
│  ├─ water_field.gd             320×180 水体数据：覆盖率/深度/流速/方向（纯 CPU）
│  ├─ distortion_field.gd        160×90 涟漪高度场（CPU 环池 → L8 纹理）
│  ├─ reflection_rig.gd          镜像 Sprite + 320×180 RT + 相机同步
│  ├─ pixel_scene.gd             原创程序化像素美术（地面/风车/小屋/树/角色/鱼/叶/荷叶/夜景）
│  ├─ rain_layer.gd              屏幕空间雨丝（单 surface ArrayMesh）
│  └─ hud.gd                     原生 1280×720 参数台（SystemFont 中文）
├─ shaders/
│  ├─ water_surface.gdshader     三层水面 + 倒影四步 + 4 种调试视图
│  └─ rain.gdshader              雨丝顶点色
├─ tools/
│  ├─ smoke_water_reflection.gd  headless 195 项
│  ├─ probe_water_reflection.gd  真实 GPU 性能 → docs/perf.json
│  ├─ screenshot_water_reflection.gd  15 张 1280×720
│  ├─ capture_water_reflection.gd     10s 300 帧
│  └─ build_media.sh             ffmpeg → MP4/GIF
├─ docs/                         参考拆解/TECH/迭代/对照/QA/perf/shots
└─ media/                        MP4 + GIF
```

渲染层级（世界视口内）：

```text
Ground (z=-100, 烘焙 1280×720)
  └─ Water (z=-50, 1×1 白纹理拉伸到世界 + water_surface.gdshader)
       └─ 读出 ReflectionRig RT (320×180)
Props/角色/鱼/叶/荷 (z = 脚底 y 或 6~90)
Rain (CanvasLayer，世界视口顶部)
NightTint (CanvasModulate)
WorldViewport 640×360 → TextureRect 2× nearest → 1280×720
HUD CanvasLayer 原生 1280×720（不经过世界 RT）
```

## 3. 水体数据层（WaterField）

- 320×180 栅格，每格 4 世界像素；RGBA8：**R=覆盖率、G=深度、B=流速/26、A=(方向角+π)/2π**。
- 形状：池塘 = 椭圆 + 角向扰动（3/7/11 次谐波），溪流 = 正弦中心线 + 62→21px 收窄，SDF 取并集。
- 深度：对硬水格做 2-Pass 8 邻域倒角距离（直向 1、斜向 1.414），`depth = 1 − exp(−dist_px / 52)`；另算“离水距离”供沙滩/湿沙/小路绘制。
- 流速：池塘 1.6 px/s；溪流 4→26 px/s（越靠近出水口越快）；方向 = 溪流切线，池塘给极小扰动。
- 颜色/深度图都用 PackedByteArray 一次性生成；build ≈0.4–0.9s（受机器负载影响）。
- 查询：`is_water / depth_at / speed_at / flow_angle_at / land_dist_at / shoreline_y`。`shoreline_y` 全列扫描，是道具脚底轴与角色路径的唯一来源。

## 4. 水面三层（water_surface.gdshader）

### 4.1 公共

- 水面是覆盖整个世界的 1×1 Sprite2D（`scale=1280×720`），vertex 里 `v_world = (MODEL_MATRIX*vec4(VERTEX,0,1)).xy`。
- `fuv = v_world / 1280×720` 采样 field 与 160×90 扰动场。
- 水 mask：`smoothstep(0.46, 0.54, field.r + (hash(floor(world))−0.5)*0.10)`，形成 1px 抖动岸线。
- 时间只从 GDScript 注入 `u_time`（暂停/重置可复现）。

### 4.2 第 1 层：底色 + 深度 + 双层漂移

| uniform | 默认 | 说明 |
| --- | --- | --- |
| `u_layer_base` | true | 开关 |
| `u_shallow/u_mid/u_deep` | `#75d9cf / #29b3b5 / #17738f` | source_color |
| `u_night_mid` | `#175c78` | 夜间中间色 |
| `u_wave_speed` | 1.0（0.2–2.0） | 统一时间倍率 |

- `water = mix(shallow, mid, smoothstep(0, .36, depth)); water = mix(water, deep, smoothstep(.30,.92,depth))`。
- 深色层 = `water * 0.88`（−12%），由两层不同速度的 FBM + 正弦混合，沿流向平移；两层的 dark 权重 0.55 / 0.28。
- alpha = mix(0.80, 0.94, depth)（浅水透出沙底）。

### 4.3 第 2 层：22×11 网格波 + 小涟漪

| uniform | 默认 | 说明 |
| --- | --- | --- |
| `u_layer_waves` | true | 开关 |
| `u_ripple_scale` | 1.0（0.5–2.0） | 基准格 26×13 × scale；0.846 ≈ 原片 22×11 |
| `u_wave_density` | 0.48 | 有波的格子比例（原片约六成；画面更干净取 0.48） |

- 每个格子一个相位：`phase = fract(t/4 + hash(cell))`，`env = sin(phase·π)` → 4s 生灭。
- 短波：`yline` 用正弦；起止长度 26–60% 格宽；1–2px 厚；颜色 = mid 与近白 45% 混合。
- 每格另有 22% 概率的小环（半径随相位扩张），对应“小波纹各自生灭”。
- 扰动场：`ring_hi = smoothstep(.62,.86,dh)`，`spec = pow(dot(n_dist,H),34)` → 只留细高光。

### 4.4 第 3 层：高光 / 泡沫 / 岸边白边

| uniform | 默认 | 说明 |
| --- | --- | --- |
| `u_layer_foam` | true | 开关 |
| `u_foam` | `#dcf7f0` | 岸边与泡沫 |
| `u_spark` | `#f2ffff` | 闪片 |

- 岸边亮线：`1 − smoothstep(0, .035, depth)`，alpha 0.92。
- 泡沫：`shore = 1 − smoothstep(0, .11, depth)` × 噪声，断口不连续。
- 闪片：9×5 世界像素网格，2.4% 概率，时间闪烁，岸边权重更高。

## 5. 倒影四步（ReflectionRig + shader）

### 5.1 第 1 步：镜像 RT

- `SubViewport` 320×180、`transparent_bg`、`UPDATE_ALWAYS`；内部 `Camera2D` 位置 = 主相机，`zoom = 主 zoom × 0.5`，因此与主视口覆盖同一世界范围，归一化 UV 对齐。
- 每个贴水物件一个镜像 Sprite：`flip_v=true`，`position=(x, 2·foot_y − src.y)`，`texture/flip_h/rotation` 每帧从源同步；帆叶 `rotation = −src.rotation`。角色/风车因此**动画自动同步**（原片“动作跟着同步”）。
- 高物不做整张翻：风车另有一张 67×55 的“从下往上看”底板图（石座外环 + 木环 + 暖窗 + 向下渐隐），只加入反射世界，叠在镜像塔身靠水线处，对应原片“灯塔单独出图”。
- 关掉第 1 步时 RT 设 `UPDATE_DISABLED`，不付渲染成本（GT-R06 的做法）。
- 为什么不用一条全局水线：池塘北岸不同 x 的岸高从 ~348 到 ~458，全局水平线会让远处物件倒影脱离脚底；逐物件脚底轴是原片“脚底=轴”的直接实现（GT-R07 的思路，改为实时 RT）。

### 5.2 第 2 步：扰动 UV

- `wob = 2.4·(0.6·sin(y·0.045+t·1.8) + 0.4·sin(y·0.11−t·2.4))`（原片 0.6+0.4 sin / 2.4px）。
- 叠加扰动场梯度：`off = vec2(wob + grad.x·26, grad.y·12) · u_distort_strength`；再 `floor(off/2+0.5)·2` 吸附到 2 内部像素（=1 个 320×180 RT texel）。
- `u_distort_strength` 0–2；设为 0 时只剩静态镜像。

### 5.3 第 3 步：岸线/深度遮罩

- 水 mask 本身由覆盖率 dither 决定；倒影额外：`shore_cut = smoothstep(0, .014, depth)`（贴岸不溢出）、`dist_fade = 1 − smoothstep(.34,.98,depth)·0.72`（越深越淡）。
- 关掉时倒影覆盖所有水域，便于看清完整镜像。

### 5.4 第 4 步：染色 / 菲涅尔 / 距离淡出

- `rc = mix(refl, u_tint, 0.12) · 0.96`（原片混水色 12%）；深水再混 `u_refl_deep` 22%。
- `alpha = refl.a · u_refl_opacity(0.72) · clamp(0.72 + 1.05·fres, 0, 1) · masks`；`fres = pow(1−dot(n_dist, V), 2)`（2.5D 伪菲涅尔）。
- `u_refl_opacity` 0–1（默认 0.72，原片 72% 不透明）。
- 合成：`col = mix(col, rc, alpha); alpha = max(alpha, ra)`；水面 alpha 最终乘水 mask。

### 5.5 逐步对比 / 调试

- UI 的“逐步对比”0–4：0=最终；1=只到镜像；2=+扰动；3=+遮罩；4=+染色。选择后同步更新四个步骤 checkbox。
- 单独 checkbox 可任意组合；任一变化把模式切回“自定义”。
- 调试视图：1=水掩码（灰度）、2=深度（深蓝→浅青）、3=扰动法线（RGB）、4=倒影 RT 原图面板（320×180 镜像世界）。
- shader 内不使用 `return`（Godot 4.6 shader 编译器禁止在 fragment 使用 return），调试用 if/else 分支。

## 6. 扰动场与交互

- 160×90 L8 高度场；CPU 只重建活跃环的包围盒，环池 ≤26；每帧 `Image.create_from_data` + `texture.update`。
- 环：`radius = 3 + age·speed`，`width=7`，`v = amp·(1−age/life)^1.6·sin((phase+1)π)`，累加 clamp。
- 点击（水面上）→ 大环（amp 1.0/0.55）；雨 → 0.34；鱼 → 0.28；角色脚步 → 0.30；叶 → 0.16–0.22；另有 2.6s 环境小环。
- 水面 shader 用 4 次采样求梯度，既扰动倒影 UV，也生成环峰高光。
- 相机：左键涟漪；右键/中键拖拽；WASD/方向键平移；滚轮 1×/2× 且以鼠标为锚；Tab 隐藏 UI；R 重置；F 雨；N 昼夜；1–4 倒影步骤，5–7 水面层，0 最终。

## 7. 程序化像素美术

- 地面 1280×720：`PackedByteArray` 直写；草色块（混合椭圆）+ 4px 噪声 + 沙滩/湿沙（离水距离 4px/2px 两级）+ 小路 + 远景树墙（带墨线轮廓）+ 灌木/花丛 + 浅水暖沙。
- 道具：风车（0.62× 塔身 + 0.62× 帆叶 + 0.70× 底板）、小屋、橡树/柳树/松/桦（未用松/桦也可复用）、石头、芦苇、荷叶、鱼、落叶、角色 4 帧。
- 角色帧/鱼帧/落叶/荷叶/glow 都是运行时生成 Image → ImageTexture；**注意 Sprite2D.texture 必须赋 Texture2D，不能赋 Image**（本项目的真实 bug，见迭代记录）。
- 夜景：CanvasModulate (0.56,0.67,0.88) + 水面 `u_night=1` + 两处加色 glow；无完整光照模型。
- 字体：`SystemFont`（PingFang SC / Hiragino Sans GB / Noto Sans CJK …）+ 系统回退；不打包字体文件。

## 8. 复用 / 新做（tech_refs）

| tech_ref | 复用了什么 | 没有照搬什么 |
| --- | --- | --- |
| **GT-R01** 2D 多水体 | 2-Pass 8 邻域倒角距离、`1−exp(−d/52)` 深度、sRGB `source_color`、岸边白边/泡沫分层思路 | 没有搬 80×45 分类 BFS/多水体类别（本 demo 单池塘 + 溪流，不需要）；没有搬焦散/透沙 ratio |
| **GT-R04** 2D 雨/积水 | 动态 ArrayMesh 雨丝、固定池涟漪生命周期、屏幕空间雨 | 没有搬积水高度场/水位/离线图集（本 demo 的水域是固定 mask） |
| **GT-R06** 像素海面镜像 | 半分辨率倒影 RT、镜像相机同步、关闭倒影时 RT UPDATE_DISABLED、倒影采样吸附 | 没有搬 3D Gerstner/海面网格/木筏浮力（参考是 2D） |
| **GT-R07** 2D 法线受光/倒影 | 脚底轴镜像、像素吸附、倒影染色/冷暖/深度 | 没有搬法线贴图/高度场/图集打包（本 demo 用实时 RT，角色动画自动同步；不做 2D 法线贴图） |
| **GT-T01** 工作流 | headless smoke、真实 GPU probe、截图/媒体、README/Git 规范 | — |

**新做**：

1. 2D **逐物件脚底轴镜像 + 专用 320×180 RT 相机**：解决不同岸高物件的脚底贴合；高物“底板”倒影图叠加。
2. **CPU 扰动场驱动倒影 UV**：点击/雨/鱼/角色/叶统一写一张 160×90 高度场。
3. **22×11 风格网格波 shader**：每格独立 4s 生命周期 + 小环；`u_ripple_scale` 可回到原片 22×11。
4. **三层/四步统一调试**：bool uniform + 逐步模式 + 4 种调试视图 + RT 面板。
5. 原创程序化像素场景/角色/鱼/叶/风车/小屋/夜景；无外部素材。

## 9. 性能（docs/perf.json）

| 场景（1280×720 显示，世界 640×360，RT 320×180） | avg FPS | P95 ms | P99 ms | dc | primitives |
| --- | ---: | ---: | ---: | ---: | ---: |
| 默认（三层 + 四步 + UI） | **170.6** | **8.99** | 11.10 | 110 | 2,420 |
| 关倒影 | 168.8 | 9.93 | 13.23 | 97 | 2,390 |
| 雨 | 133.1 | 11.64 | 25.09 | 111 | 2,840 |
| 隐藏 UI | 187.0 | 8.52 | 9.96 | 49 | 98 |

- 设备：Intel HD Graphics 6000 / macOS / OpenGL 4.1 INTEL-18.8.16 / GL Compatibility。
- 采样：vsync off、`Engine.max_fps=0`、60 帧预热、默认 8s、变体 4s；记录 loadavg（`5.24 5.79 7.15`，高负载）。
- 硬门槛 30 FPS / P95 33.3ms：**通过**（远超）。
- 截图里的 FPS 数字（1/9/16）来自截图读回，不是性能结论；正式性能以 probe 为准。

## 10. 已知限制 / 风险

1. 倒影是独立 viewport，采样可能比主画面晚 1 帧；当前相机移动慢，肉眼不可见，未量化。
2. 镜像 Sprite 需要手动注册（`reflection.register`）；新增贴水高物要同时提供“底板”图，否则会露出整张翻的顶面。
3. 水体形状/岸线是程序化写入（`WaterField`）；换场景布局需改形状函数或换 mask 图。
4. 菲涅尔是 2.5D 近似（固定倾角 + 扰动法线），不是真实视角；深水/掠射权重是经验值。
5. 网格波基准 26×13 ≠ 原片 22×11；`u_ripple_scale=0.846` 可对齐，但默认为了 640×360 可读性取 26×13。
6. 夜景是整体 tint + 两处 glow，不是逐灯照明；没有昼夜过渡曲线。
7. 无音频；无折射/真实法线贴图；无水下体积。
8. 首次启动程序化生成约 1.4–3.2s（受机器负载影响），可用缓存/预生成 PNG 优化（未做）。

## 11. 复现命令

```bash
# 依赖：Godot 4.6.stable（/usr/local/bin/godot）
godot --path godot-water-reflection-lab --editor --quit          # 可选：导入/注册 class_name
godot --headless --path godot-water-reflection-lab --quit-after 600
godot --headless --path godot-water-reflection-lab -s tools/smoke_water_reflection.gd
godot --path godot-water-reflection-lab --resolution 1280x720 -s tools/probe_water_reflection.gd
godot --path godot-water-reflection-lab --resolution 1280x720 -s tools/screenshot_water_reflection.gd
bash godot-water-reflection-lab/tools/build_media.sh             # 10s MP4 + GIF
```

## 12. 许可 / 来源

- 代码、像素画、场景、UI：本项目原创（game-engineer worker 编写/生成）。
- Godot 4.6 MIT；无第三方运行时库；无外部贴图/模型/音频；不打包字体（SystemFont）。
- 参考视频只用于技术/视觉语言研究；未复制素材/场景/UI/品牌；参考帧只在 `/tmp`，不入库。
- 复用 `game-tech/GT-R01/R04/R06/R07/T01` 的思路与参数；在 `CREDITS.md` 与本节标注。
