# TECH · 像素鱼 · 流体与脊柱波

- 引擎：Godot 4.6 stable · GL Compatibility · 2D
- 目标：1280×720（内部世界 640×360，最近邻整数 2×）；Intel HD 6000 30fps+
- 任务：T-20261204-002（续跑 T-20261203-008）；参考 BV1gTkkzoEE7（只研究抽象机制）
- 运行：`godot --path godot-pixel-fish-fluid`
- 无第三方运行时依赖；glTF/字体外无外部资产

## 1. 架构

```text
Main (Node2D)
├─ SubViewport 640×360 (UPDATE_ALWAYS, NEAREST, disable_3d)
│   └─ World (Node2D)
│       ├─ Water (ColorRect 640×360 + shaders/water.gdshader, fluid_tex)
│       ├─ Aquarium (Node2D: 沙底/石头/水草/气泡/水面亮带)
│       └─ FishField (Node2D: 单个 _draw 画全部鱼/食物/取食亮点)
├─ Display (CanvasLayer 0 → TextureRect, NEAREST, 整数 2× 居中)
└─ HUD (CanvasLayer 10, 全分辨率 1280×720, Noto Sans SC OFL)
```

- 逻辑/视图分离：`fluid_sim.gd`、`fish_sim.gd`、`pixel_fish.gd` 都是 `RefCounted`，headless smoke 可直接跑；`fish_field.gd`/`aquarium.gd` 只读模拟数据做绘制。
- 时间步：流体固定 1/30s；鱼群按渲染 dt（clamp 0.05）；流体最多追 2 步，超出丢弃欠账，避免低帧级联卡顿。

## 2. 文件

| 文件 | 作用 |
| --- | --- |
| `scripts/fluid_sim.gd` | 64×36 网格流体；平流/涡量/扩散/阻力/环境流/障碍/染料/纹理上传 |
| `scripts/fish_sim.gd` | 鱼群生成、参数、食物、惊吓、取食、事件、确定性种子 |
| `scripts/pixel_fish.gd` | 单鱼 FSM + boids + 7 节脊柱链 + 行波/C 弯 + 360° 剪影 |
| `scripts/fish_field.gd` | 单节点三角形绘制鱼影/鱼身/尾鳍/背鳍/眼/食物/取食亮点 |
| `scripts/aquarium.gd` | 程序化沙底、石头（同时是流体障碍）、水草、气泡、水面 |
| `scripts/main.gd` | 场景装配、固定步长、输入、参数接线、自动演示、重置 |
| `scripts/hud.gd` | 参数台/互动模式/调试视图/性能开关 |
| `shaders/water.gdshader` | 水色/光柱/焦散/染料 + 速度/涡量/染料调试视图 + 64×36 网格 |
| `tools/smoke_pixel_fish.gd` | 40 项 headless smoke（末行 `PIXEL_FISH_SMOKE_OK`） |
| `tools/probe_pixel_fish.gd` | 真实 GPU 8s 采样，输出 `docs/perf_pixel_fish_<n>.json`（历史负载样本加后缀 `_load7/_load8`） |
| `tools/capture_pixel_fish.gd` | 9 张 1280×720 截图（正常/水流/喂食/惊吓/三调试/20 鱼/无 HUD） |
| `tools/bench_pixel_fish.gd` | 流体分阶段 CPU 基准（headless） |

## 3. 流体（64×36，CELL=10px，世界 640×360）

- 速度单位 px/s，`VMAX=90`；`CURL_MAX=6`；步长 1/30s。
- 半拉格朗日平流：每格回溯 `p - u*dt/CELL`，双线性采样 u/v/dye；热点循环内联，无逐格函数调用。
- 环境流：预计算空间场 `ambient_u/v`（两组 sin/cos），每步用 `pulse = 0.8+0.2*sin(t*0.2)` 与 `k = min(1, dt*0.35)` 向目标松弛（融合进平流循环，省一次全网格遍历）。
- 涡量约束：读取上一步 curl，`strength = vorticity * 55`，沿 `∇|ω|` 方向施加 `u += ny*ω*strength*dt`、`v -= nx*ω*strength*dt`，每步 clamp 到 ±1.4×VMAX。
- 扩散：4 邻域均值，`amount = viscosity*min(1,dt*8)*0.35`；染料 `0.18`。
- 阻力：速度 ×`exp(-drag*dt)`，染料 ×`exp(-0.20*dt)`；边界速度归零/衰减；石头格为 blocked（速度/染料清零、不参与平流）。
- 染料：鼠标搅拌每次 +0.08、点击 +0.10–0.16、惊吓 +0.16；食物/涡旋附带少量染料；视觉上用 A 通道染色。
- 纹理编码：`RGBA8`，R/G = u/v（0.5±u/180），B = curl（0.5±curl/12），A = dye；30Hz 上传。
- 障碍：6 个圆形石头（位置/半径与 `Aquarium` 共用）。
- 调试：`debug_mode` 1 速度（×2.2 增益，蓝→青→黄→白）、2 涡量（0=深色，正=橙红，负=蓝，×2.4）、3 染料（×3 增益）+ 网格。

### 3.1 性能优化记录

初版（residual）逐格调用 `_bilinear`、环境流逐格 sin/cos、扩散逐格 `_idx`、每步两次 curl、drag/boundary 两遍全网格。headless 实测 **37.57ms/步**：advect 18.85、diffuse 9.41、vorticity 2.83、curl 1.76、ambient 2.19、upload 2.50、fish20 0.97。

优化后（同机 headless，loadavg ~8）：**10.29ms/步**：advect 4.59、diffuse 2.29、vorticity 1.09、curl 0.63、upload 1.43、fish20 0.64。主要改动：平流内联双线性、环境流预计算并入平流、扩散按行索引、drag+boundary 合并、curl 每步一次、纹理上传整数化。30Hz 下平均 CPU ≈5.1ms/帧（不含渲染），配合 2 步追帧上限。

## 4. 鱼（7 节脊柱 + 三态 + boids）

- 身体：7 节点、段长 5.4px、半宽 `[4.2,5.2,4.8,4.0,3.1,2.2,1.4]`，尾鳍分叉 8px。
- 状态：`hover`（<0.35×基准速）/`glide`/`dart`（食物 ×2.1）/`flee`（惊吓 ×2.5）；基准游速参数 12–60 px/s（默认 30）。
- 转向：`vel = lerp(vel, desired, 1-exp(-k*dt))`，k=1.8（惊吓 2.8）；最大角速度 2.4 rad/s；朝向跟随 `move_vel`。
- 流场：`move_vel = vel + 0.30 * fluid.sample_velocity(pos)`；头朝合成速度，即「头朝速度场」。
- 行波：`lateral = sin(phase - i*k) * amp * pow(s,1.35)`；`k = TAU*SEG_LEN/wavelength`；`amp = 摆幅*(0.30+0.70*speed_ratio)`；尾频 4.6→11Hz；尾重、头端为 0。
- C 弯：`bend = clamp(turn_rate*0.32, -1, 1)`；`curve = bend*7.5*(2.2*(s-0.45)^2-0.20)*smoothstep(0,0.3,s)`，头部严格 0（鱼头稳住）。
- 剪影 360°：背鳍恒朝屏幕上方；`width_scale = lerp(0.66, 1.0, smoothstep(0, 0.44, |cos(heading)|))`；行波与 C 弯乘 `facing = sign(cos(heading))` 做镜像；无翻肚皮。
- boids：分离 18px（权重 2.6）/对齐 64px（0.06）/聚合 96px（0.012）；水平巡游偏好 0.45；石头避障半径 +15px（权重 7）；池壁 margin 24px。
- 食物：最近 250px 内 seek（权重 3.2），距离 <7px 吃掉并生成 0.55s 亮点；食物缓慢下沉、16s 过期。
- 惊吓：1.5s，半径 210px 内径向逃离（权重 9）。
- 确定性：`FishSim.reset(seed)` 固定 RNG；smoke 用 424242 验证两条模拟 150 帧后位置差 <0.001px。

## 5. 渲染

- 内部 640×360，最近邻 2×；`window/stretch/mode=canvas_items`；HUD 不经过低分辨率视口（复用 GT-R05 的「世界/合成分离」思想，2D 简化：SubViewport + TextureRect）。
- 鱼：单 `FishField` 节点 `_draw`，全部三角形（`draw_primitive` ≤4 点，四边形拆两个三角形），避免弯曲 n-gon 三角化失败；先全部阴影再全部鱼；屏幕像素对齐。
- 调色板：4 套原创色（橙/青/绿/紫），背深腹浅、暗色描边、眼/嘴 1–2px。
- 水 Shader：`canvas_item`，采样 64×36 流体纹理；深度渐变 + 斜光柱 + 双八度 trig 焦散 + 流速扰动 + 涡亮纹 + 染料染色；Bayer4 抖动 + 36 级量化；暗角。
- 鱼影：偏移 (2.6,5.4) 的半透明剪影，alpha 随水深 0.10→0.23（浅水投影）。
- 装饰：沙底 dither、卵石、6 石头（与流体障碍同源）、8 水草（摆动）、18 气泡、水面亮带。

## 6. Unity → Godot 映射（详见 `原理拆解.md`）

| 参考 | Godot 实现 | 差异 |
| --- | --- | --- |
| 1 mesh + 顶点 Shader 行波 | 7 节脊柱链 + 每帧三角形 | CPU 绘制；20 鱼约 0.6ms 逻辑 + 绘制 |
| Burst/Glide/Hover + 指数水阻 | 同三态，lerp 加速 + 速度/惊吓倍率 | 无固定 0.5s Burst 计时 |
| 5 射线岸距场 | boids + 圆石障碍 + 池壁 | 无岸线 SDF |
| 背鳍锁上 + 0.54x + 脊柱镜像 | 背鳍屏幕上方 + 0.66x + facing 镜像 | 收窄更温和 |
| `swimWave` / `turnCurve` | 同公式，头端 0 包络 | 参数重调 |
| 水 Shader 折射/投影 | 64×36 流体 + 程序化水/焦散 + 偏移鱼影 | 无真实折射 |
| 22 项单测 | 40 项 headless smoke + 3 调试视图 + GPU 探针 | 覆盖流体/脊柱/群游/交互/参数 |

## 7. 复用 / 新做

- 复用（tech_refs）：
  - **GT-R05**：低分辨率内部 RT + 最近邻整数缩放 + 全分辨率 UI 分离。本项目是 2D，省掉两段式合成 Viewport，只用 World SubViewport + 全分辨率 HUD；没有复用其 3D 深度/后期链。
  - **GT-T01**：任务/验收/媒体/文档流程；headless smoke + 真实 GPU + 截图/视频 + 结果附 skills。
  - `godot-3d-pixel-water-fish` 的像素观感/性能证据方法（非代码依赖）；其 `docs/TECH.md` 的 640×360 + 最近邻 + GL Compatibility 经验。
  - 共享字体资产 `noto-sans-sc-hud`（OFL-1.1），复制到 `assets/fonts/` 并保留 OFL。
- 评估未复用：**GT-R02**（Voronoi 焦散）——本项目水面是流体驱动的程序化焦散，不是池底 Voronoi F2−F1，故未采用其 shader。
- 新做：64×36 CPU 流体、鱼群/脊柱/三态、boids、食物/惊吓、水 Shader、HUD、全部工具与文档。
- 无 3D 资产/GLB 复用；`asset_ids` 仅字体。

## 8. 性能（真实 GPU · Intel HD 6000 · GL Compatibility · vsync off）

> 本机为共享构建机：同一时段有其他 worker 的 ffmpeg/Godot 真实 GPU 任务，loadavg 在 4–14 之间波动。性能数据必须连同 loadavg 一起读；playbook 的「负载机器测 FPS」反模式在此适用。

### 8.1 12 鱼 · 通过样本（loadavg 4.43/7.89/9.94）

`docs/perf_pixel_fish_12_run1.json`（2026-12-04 00:47；另一 worker 任务活动）：

| 指标 | 值 |
| --- | ---: |
| 平均 FPS / 帧时间 | **68.01** / 14.70 ms |
| P95 | **24.58 ms**（40.69 FPS） |
| P99 | 31.48 ms（31.76 FPS） |
| 最差帧 | 33.03 ms |
| 1% best | 6.996 ms |
| Draw calls | 167 |
| 鱼数 / 网格 | 12 / 64×36 |
| 流体步进 | 9.25 ms（当时口径） |

- 采样：预热 90 帧 + 480 帧；`Engine.max_fps=0`；1280×720；项目 vsync 关闭。
- 结论：12 鱼满足 Intel 30fps+（avg 68.0 / P95 40.7fps / P99 31.8fps）。

### 8.2 负载复跑（不作为放行依据）

| 样本 | 文件 | loadavg | avg | P95 | P99 | step_ms | DC |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| 12 鱼 · 负载复跑 | `docs/perf_pixel_fish_12_load7.json` | 6.89/7.83/8.98 | 36.75 FPS | 37.41 ms | 53.3 ms | 18.07 | 167 |
| 20 鱼 · 负载复跑 | `docs/perf_pixel_fish_20_load8.json` | 7.79/8.05/9.08 | 17.92 FPS | 78.59 ms | 96.8 ms | 26.98 | 183 |

- 两次负载复跑的 fluid step 分别从 9.25ms 膨胀到 18.07 / 26.98ms，帧时间抖动远超 2D 渲染量级；同机另一 Godot 采集进程/Claude worker 在跑。
- **20 鱼：NOT ASSESSED**（安静环境未取得有效样本，不做「通过/不通过」结论）。
- 结构分析：20 鱼相对 12 鱼只增加 16 DC（167→183）、鱼逻辑 +0.6ms/帧（0.97→1.55ms 量级）；fluid step 与鱼数无关。headless CPU 预算见 §8.3，理论上 20 鱼仍应满足 30fps+；待安静机复测。

### 8.3 CPU 预算（headless · 不依赖 GPU）

- 流体 10.29ms/步 × 30Hz = 3.09ms/帧平均（单核）。
- 20 鱼逻辑 0.64ms/帧 × 60Hz = 0.64ms/帧。
- 合计约 **3.7ms/帧** 的模拟 CPU，占 60fps 16.67ms 预算的 22%；渲染为 2D 三角形 + 单 Shader 水面（movie writer 实测 CPU render 1.71ms/帧）。
- 因此 30fps（33.3ms）有充足余量；12 鱼通过样本与之相符。

### 8.4 基准

见 §3.1：优化后 10.29ms/步（优化前 37.57ms）。

## 9. 验收命令与已知限制

```bash
godot --headless --path godot-pixel-fish-fluid --quit-after 600
godot --headless --path godot-pixel-fish-fluid -s tools/smoke_pixel_fish.gd
godot --path godot-pixel-fish-fluid -s tools/probe_pixel_fish.gd
PIXEL_FISH_PROBE_FISH=20 godot --path godot-pixel-fish-fluid -s tools/probe_pixel_fish.gd
godot --path godot-pixel-fish-fluid -s tools/capture_pixel_fish.gd
PIXEL_FISH_AUTOPLAY=1 godot --path godot-pixel-fish-fluid --write-movie /tmp/pixel_fish.avi --fixed-fps 30 --quit-after 300
```

已知限制 / 风险：

1. **CPU 流体 30Hz**：64×36 每步约 10ms（headless，本机）；低帧时最多追 2 步，其余丢弃。若机器负载高，HUD 的 F2 性能数字会波动。
2. **20 鱼性能未在安静环境复测**：共享机构建，见 §8.2（NOT ASSESSED）；CPU 预算分析见 §8.3。
3. **无音频/无手柄/无触屏**：输入为鼠标 + 键盘；移动端未验证。
4. **鱼仍可短暂竖直**：剪影在竖直时收窄到 0.66×，比参考 0.54× 更宽，但仍不如水平姿态可读；水平巡游偏好 0.45。
5. **无岸线 SDF**：障碍是 6 个圆形石头 + 池壁 margin，不是参考的 5 射线岸距场。
6. **Draw calls 167–183**：主要来自鱼三角形与 HUD 文本；2D GL 下可接受，但没有做图集/合批优化。
7. **参考素材未入库**：只保留 `/tmp` 抽帧。
8. **调试视图**：速度/涡量/染料三张热力图 + 网格；没有参考的逐帧状态/轨道叠层。

## 10. 许可 / 来源

- 参考视频：B 站 BV1gTkkzoEE7（小武同学贼下饭），仅机制研究；未复制源码/素材/场景/UI/品牌。
- 字体：Noto Sans SC OFL-1.1（`assets/fonts/OFL.txt`）。
- 引擎：Godot 4.6 MIT。
- 代码/程序化美术：原创。详见 `CREDITS.md` 与 `docs/复刻来源与效果对照.md`。
