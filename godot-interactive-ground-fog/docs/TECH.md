# TECH · 贴地交互雾 / Interactive Ground Fog

> 任务：T-20261201-012（首版）+ **T-20261201-015（雾气整改，方向 A：清晨高调雾港）** · 引擎：Godot 4.6 stable / GDScript / **GL Compatibility** / 1280×720
> 参考：B 站 BV1HJW36aEYT《40 秒看懂 Unity 贴地交互雾实现原理》（RepinSky）。只研究抽象机制；未复制代码/素材/场景。原理与时间码见 [`原理拆解.md`](原理拆解.md)。
> 场景、车辆、机器人、地面、天空、着色器均原创、程序化；无外部模型/贴图/运行库。
> T-015 整改依据：[`art-review/雾气整改brief.md`](art-review/雾气整改brief.md)；复评/证据：[`art-review/evidence-after.md`](art-review/evidence-after.md)。

## 1. 结论与能力边界

- 复刻核心：**2.5D 平流雾** —— 俯视 2D 密度/流速仿真（双 RT 乒乓、半拉格朗日回溯、风/推力/旋涡力场、回弹基准噪声 + 尾流记忆）+ 3D 视线步进（高度带 × Beer–Lambert）。
- 交互：玩家车 + 4 台巡航机器人经过时拨雾、留软暗槽尾流；鼠标左键拖拽注入搅动力；扰动按“恢复速度”回弹；尾流记忆让暗槽在车离开后保留数秒。
- GL Compatibility 约束：**不使用屏幕深度/屏幕纹理**；雾体是解析 y 薄板，半分辨率 HDR-2D RT + 全分辨率合成。
- 明确不做：真 3D 体积雾/上升烟柱（参考视频也说明做不到）、严格对象级深度遮挡、实时阴影。
- 视觉（T-015 后）：全场高调乳白雾幕（02 场地 L\* 56–68，`<L*30` 0%），俯视开敞区 L\* 60.6、乳白覆盖 92.7%，远段雾色 `#8A9796`（vs `#8A9A97` ΔE1.8）；低机位纵剖面跨度 15.1（≤40）。
- 默认质量（中）在 Intel HD Graphics 6000 / 1280×720 / 无垂直同步下实测 **50.4 FPS，P95 28.9ms**（verify 全量负载 44.7 / 30.5ms）；高档 41–43 FPS（720×405/32 步，出片档），低档 63–68 FPS（见 §7）。

## 2. 架构

```text
root Window (1280×720)
├─ WorldViewport (SubViewport 1280×720, UPDATE_ALWAYS, own_world_3d)
│   └─ World
│       ├─ Depot（原创低模堆场 + 地面 shader + 天空 + 灯光）
│       ├─ FogTruck（玩家）/ FogBot×4（巡航机器人）
│       └─ CameraRig（3/4 默认 / 第三人称 / 贴地低机位 / 垂直俯视）
├─ FogSim  (两个 256×256 HDR-2D SubViewport A/B 乒乓, RG=流速 B=密度 A=尾流记忆)
├─ FogVolumeViewport (SubViewport 640×360 / 高档 720×405, use_hdr_2d=true)
│   └─ ColorRect + fog_volume.gdshader（视线薄板 raymarch → RGB=散射, A=T）
├─ CompositeLayer (CanvasLayer 0)
│   └─ ColorRect + ground_fog_composite.gdshader（scene×T + scatter, 调色/dither）
└─ HUD (CanvasLayer 10, 全分辨率中文参数台)
```

| 文件 | 作用 |
| --- | --- |
| `scripts/main.gd` | 视口/合成/HUD 接线、参数、输入、相机、演示/截图 API |
| `scripts/fog_sim.gd` | 乒乓调度、mover/旋涡打包、恢复/重置、headless 分支 |
| `scripts/world_builder.gd` | 原创堆场：地面、围墙、仓库、灯柱、树、护栏、货箱、远景 |
| `scripts/player_vehicle.gd` | 玩家雾场作业车（低模组合、驾驶、交互强度） |
| `scripts/fog_bot.gd` | 巡航机器人（路点循环、尾流源） |
| `scripts/camera_rig.gd` | 四种机位（跟随/3/4/低/垂直俯视）、指数平滑、截图 snap |
| `scripts/hud.gd` | 参数台、FPS/ms/DC、质量档、视图、暂停/重置 |
| `shaders/fog_sim.gdshader` | 2D 流体/密度仿真（核心） |
| `shaders/fog_volume.gdshader` | 半分辨率贴地体积 raymarch |
| `shaders/ground_fog_composite.gdshader` | 全分辨率合成/调色/调试视图 |
| `shaders/ground.gdshader` | 程序化堆场地面（板缝/停车位/安全线/污渍） |
| `shaders/sky.gdshader` | 清晨灰绿天空 + 柔和云带 |
| `shaders/contact_shadow.gdshader` | 车底软接触影（替代实时阴影） |

## 3. 2.5D 仿真

### 3.1 存储与乒乓

- 纹理：`256×256` **HDR-2D（RGBA16F）**，`R,G = 流速`（编码 `v/2.5*0.5+0.5`），`B = 密度`，`A = 尾流记忆`（0–1）。
- **为什么必须 HDR-2D**：非 HDR 的 2D SubViewport 是 RGB10_A2，A 仅 2 bit 且抖动；把尾流记忆放 A 后实测 0.667 永不衰减（黑洞/尾流不恢复）。`use_hdr_2d=true` 后 A 可平滑衰减（与雾体 RT 同一个 GL 坑，见 §9）。
- 两张 SubViewport `FogSimA/B`；每帧只把目标视口设为 `UPDATE_ONCE`，读取另一张上一帧的结果。主合成始终使用“上一帧已完成”的目标纹理（1 帧延迟，无同帧读写）。
- 初帧 `u_seed` 直接写入基准噪声、`wake=0`，避免长收敛；重置时再 seed 4 帧。

### 3.2 方程（与代码一致）

```glsl
// 反向追溯（密度 + 尾流记忆一起输运）
uv2  = uv - vel * dt / world_size
dens = texture(prev, uv2).b
wake = texture(prev, uv2).a

// 力场：风 + 旋涡噪声 + 密度梯度涡量
force = wind * wind_strength
force += (fbm(sq+2.3,8.1) - 0.5, fbm(sq-6.7,1.9) - 0.5) * swirl_gain
force += perpendicular(grad(density)) * vorticity_gain

// 车辆：径向推开 + 沿速度拖曳 + 目标清薄 + 尾流沟 + 边缘堆积
w_clear = max(strength, 0.8)          // 静止车辆仍占据体积
force  += dir * push * f * strength + mover_vel * drag * f
clear  += f * w_clear * 2.2
trail   = 1 - smoothstep(0, radius*0.82, dist(trail_uv))
trail_s = clamp(|mover_vel| / 2, 0, 1)
clear  += trail * w_clear * 2.4 * trail_s
wake_src = max(wake_src, trail * trail_s * w_clear * 1.1)
rim    += smoothstep(0.16,0.42,f) * (1-smoothstep(0.42,0.80,f)) * strength

// 旋涡：切向力 + 轻度清薄/尾流记忆；鼠标：径向 + 沿拖拽速度
force += tangent(d) * vortex.strength * f
clear += f * clamp(vortex.strength*0.15, 0, 1.2)
wake_src = max(wake_src, f * clamp(vortex.strength*0.30, 0, 1))

// 积分、目标清薄、边缘、回弹、尾流记忆
vel = (vel + force*dt) * 0.982
clear_n = 1 - exp(-clear * 0.9)
keep    = 1 - 0.72 * clear_n          // 车下保留 ~43–50%
dens = mix(dens, base*keep, clamp(dt*8, 0, 1))
dens += rim * 0.0008                  // 与 0.24/s 回弹平衡，避免亮环
dens = mix(dens, base, clamp(recovery*dt, 0, 1))
wake = max(wake * exp(-0.18*dt), wake_src)
dens = min(dens, base * (1 - 0.70*wake))   // 尾流软暗槽，目标下限而非每帧乘性
```

- 基准噪声：3 层 + 4 层 value-noise FBM 混合，`0.34 + 0.52*smoothstep(0.22,0.80,n)`，macro/micro 0.78/0.22，随 `wind` 缓慢平移。
- 尾流记忆：只由**移动**尾流/旋涡写入（静止车辆不写），A 通道随流输运、0.18/s 衰减；把“密度乘性清薄”改为目标下限，避免 60Hz 下累积成黑洞。
- 旋涡 `age/life`：CPU 每帧递减，强度 `(1-age/life)^1.5`，半径随寿命增长 35%；最多 8 个（寿命 2.6s）。
- 实测读写链路（T-015 后）：GPU probe `baseline 0.514 → cleared 0.244（保留 47%）→ 2.5s 1.05× / 6.5s 1.13×`；鼠标搅动 0.671→0.528→0.640。见 `tools/probe_interaction.gd`。

### 3.3 mover 打包

CPU 每帧把玩家 + 4 台机器人打包为 `PackedVector4Array`（uv、半径、强度）与速度数组；交互半径默认 **2.8m**，机器人取 55%。玩家速度越快 `interact_strength` 越高（0.35–1.25）；清薄使用“静止下限 0.8”，因此停车时车下仍保留 40–55% 的雾。

## 4. 体积渲染

### 4.1 半分辨率雾体 RT（关键优化）

- 中档 `640×360`、高档 `720×405`（出片）、低档 `480×270`，全部 `use_hdr_2d=true`；`render_mode unshaded, blend_disabled`。
- **为什么必须 HDR-2D**：GL Compatibility 下非 HDR 的 2D SubViewport 使用 RGB10_A2，alpha 只有 2 bit 且带抖动；把透射率存在 alpha 会导致可见网点。实测 constant 0.7 → 读回 0.667/0.333 交替；HDR 后 0.7 → 0.698。T-015 又把仿真乒乓 RT 也改为 HDR-2D（尾流记忆 A 通道，否则 0.667 不衰减）。
- 输入：相机基向量（forward/right/up）、tan(fov/2)、aspect、仿真纹理、雾参数、4 盏静态灯 + 车头灯（动态第 5 盏）。
- **sRGB 直出**：本机 canvas pass 实测 `screen = scene_sRGB × T + scatter_sRGB`；雾色/灯色 uniform 写的是显示色，不是线性值（写线性会得到 `#41504E` 的暗雾）。

### 4.2 视线与积分

```text
rd = normalize(forward + right*ndc.x*tanHalf*aspect + up*ndc.y*tanHalf)
求射线与 y∈[0.035, maxHeight=5.2] 薄板的 t0/t1
steps = 12 / 24 / 32（低/中/高）
稳定 4×4 Bayer 偏移 ±0.35 步（只打散积分量化，不随时间闪）
灯 glow 在薄板中点整条射线只算一次（原每步 × 每灯 exp）
每步:
  h        = (y-y0)/(y1-y0)
  profile  = (1 - smoothstep(0,1,h)) * (1 - smoothstep(0.94,1,h)) * mix(1,0.88,smoothstep(0,0.08,h))
  density  = density_tex(xz + warp) * profile * detailNoise(xz,y)
  fog_col  = mix(lowColor, highColor, h) + colorLift + sunColor*phase*sunStrength + lampAdd
  stepT    = exp(-density * densityParam * extinction * stepLen)
  scatter += T * fog_col * (1 - stepT)
  T       *= stepT
输出 RGBA = (scatter, T)
```

- 高度带：`1 - smoothstep(0,1,h)` + 顶部 6% 柔化；5.2m 高度覆盖 4.45–4.75m 仓库屋顶，减少俯视/低机位的“雾顶暗带”。
- 细节：1 层（中/低）/ 2 层（高）value noise，空间 ×0.45、warp 0.012 振幅（±0.006 UV）；大团 10–20m、细丝 3–5m。
- 光源：静态灯在雾里的加色压到 1/5，只保留车头灯作为唯一弱暖池；太阳相位 0.02。
- 合成：`scene*T + scatter`，vignette 0.06 / grade 0.02 / 1.5/255 dither；全分辨率 pass 只采样两张纹理。
- 视图模式：0 成片 / 1 俯视密度+流速场（带等密线与 2m 网格）/ 2 仅场景 / 3 仅雾体。

### 4.3 相机进出雾

- **默认 3/4 高角度**（+9,19,+12，约 52° / 24m）；第三人称跟随（距离 10.5，高度 6.0）；贴地低机位（高度 1.06，距离 5.6）；垂直俯视（高度 27，fov 50，北朝上）。
- 相机位于薄板内部时 raymarch 从 `t=0` 开始，自然进入白化；离开薄板后恢复。位置/注视点指数平滑。

## 5. 交互与恢复

| 机制 | 实现 | 证据 |
| --- | --- | --- |
| 车辆拨雾 | 每帧打包 5 个 mover；径向推力 + 拖曳 + 目标清薄（保留 43–50%）+ 尾流沟 + 边缘堆积 | 截图 04/08；GPU probe 0.514→0.244（保留 47%） |
| 持续尾流 | 车后 0.17s 生成旋涡（切向力 + 轻度清薄，life 2.6s）；A 通道尾流记忆 0.18/s 衰减 | 04 vs 05 同机位 ΔL* −3.9；fog-only 散射差 ΔL* −4…−6 |
| 边缘柔化 | `1-smoothstep(0,radius,dist)` + 细节噪声 UV 扰动 + 稳定 Bayer | 截图 04 软边；08 纵剖面 16px 步进 ≤4.6 |
| 鼠标搅动 | 左键拖拽：地面拾取 → 推力/速度力 + 局部清薄；松开后强度指数衰减 | GPU probe 0.671→0.528，4s 后 0.640 |
| 恢复 | `mix(density, base, recovery*dt)`；默认 0.24/s；尾流记忆慢衰减 | GPU probe 2.5s 1.05×、6.5s 1.13× |
| 重置 | `seed_steps=4` + wake=0 + 清空旋涡/鼠标 | headless smoke |

## 6. 参数与 UI

| 控件 | 范围 | 默认 | 说明 |
| --- | --- | --- | --- |
| 雾高度 | 0.4–6.0 m | **5.2** | 薄板厚度（覆盖仓库屋顶） |
| 密度 | 0.10–2.0 | **1.15** | 光学厚度 |
| 消光 | 0.40–1.80 | **0.75** | 垂直/近场光学厚度 |
| 噪声尺度 | 0.5–3.5 | **0.9** | 大团尺度 |
| 细节量 | 0–0.60 | **0.30** | 体积细节强度 |
| 交互半径 | 0.6–6.0 m | **2.8** | mover/鼠标 |
| 恢复速度 | 0.05–1.5 /s | **0.24** | 回弹速率 |
| 风强度 | 0–1.2 | **0.35** | 力场与漂移（≈0.22 m/s） |
| 雾色 | ColorPicker | **#849292**（渲染后 #8A9796） | sRGB 直出；低=选中色，高=同色 |
| 质量档 | 低/中/高 | 中 | 12/24/32 步；480×270 / 640×360 / 720×405；仿真 30/60/60Hz |
| 视图 | 成片/密度场/场景/雾体 | 成片 | F1 或按钮循环 |

- HUD 右上实时 FPS / 帧时间 / draw calls / 仿真分辨率/频率/步数；默认相机为 3/4 高角度。
- 快捷键：WASD/方向键驾驶、左键拖拽推雾、C 相机、空格暂停、R 重置、H 面板、1/2/3 质量、F1 视图。

## 7. 性能（【事实】，T-015 后 2026-12-01 实测）

机器：Intel HD Graphics 6000 · OpenGL 4.1 Compatibility · 1280×720 窗口 · 垂直同步关 · Godot 4.6 stable。
共享 macOS 机器（同时有其它任务 worker 运行）；每档 240/160/120 帧采样，含 HUD 与自动演示。

| 配置 | 平均 FPS（独立 / verify 全量） | P95 帧时间（独立 / verify） | draw calls | primitives |
| --- | ---: | ---: | ---: | ---: |
| 中（默认，24 步，640×360，仿真 60Hz） | **50.4 / 44.7** | **28.9 / 30.5 ms** | 179 / 145 | 8,404 / 6,930 |
| 高（32 步，720×405，细节 2） | **43.3 / 41.3** | **30.6 / — ms** | 156 | 6,420 |
| 低（12 步，480×270，仿真 30Hz） | **68.0 / 62.6** | **19.2 / 22.0 ms** | 147 / 162 | 6,452 / 7,148 |
| 仅场景（view mode 2） | 73.5 / 70.2 | 17.9 / 21.1 ms | 166 / 161 | 7,360 / 7,416 |
| 密度场（view mode 1） | 73.6 / 69.5 | 18.8 / 22.2 ms | 152 / 137 | 7,202 / 6,496 |

> 独立复跑 loadavg 3.87/3.57/3.69；verify 全量负载更高（44.7 FPS / P95 30.5ms）。两次都满足 ≥30 FPS / P95 ≤33.3ms。
> **中档 24 步反而比 T-012 的 18 步更快**：灯 glow 从每步×每灯 exp 提到整条射线 1 次，细节噪声 3 次/步降到 ≤2 次/步，且高消光提前 break。
> 高档 720×405/32 步实测 41–43 FPS，不再跌破 30；低档 63–68 FPS。
> DC 计数含 HUD 控件批次；3D 本体约 80–90 dc。截图/录屏工具另起 SubViewport，不计入运行时性能。

## 8. 验收与证据

| 项 | 结果 | 文件 |
| --- | --- | --- |
| headless smoke | **PASS** 127 checks / 6 shaders（含两个 HDR-2D RT 检查） | `tools/smoke_ground_fog.gd` 末行 `GROUND_FOG_SMOKE_OK` |
| 首步管线探针 | PASS（乒乓、vec4 数组、交互/回弹读回） | `tools/probe_sim_pipeline.gd` |
| GPU 交互探针 | PASS：baseline 0.514→cleared 0.244（保留 47%）→ 2.5s 1.05× / 6.5s 1.13×；鼠标 0.671→0.528→0.640 | `tools/probe_interaction.gd` |
| headless 600 帧 | 0 SCRIPT ERROR / 0 ERROR | `docs/verification.txt` |
| 真实 GPU 600 帧 | 0 SCRIPT ERROR / 0 ERROR | 同上 |
| 截图 | 11 张 1280×720（同机位 before 在 `screenshots_before/`） | `docs/screenshots/` |
| 媒体 | 10s MP4（1.4MB）+ 10s GIF（7.6MB ≤8MB） | `docs/ground_fog_10s.mp4/.gif` |
| 性能 | 中档 50.4 FPS / P95 28.9ms（verify 44.7 / 30.5ms） | `tools/probe_ground_fog.gd` |
| P0 量化 | 见 [`art-review/evidence-after.md`](art-review/evidence-after.md)：P0-1…P0-4 全绿 | `measure_fog_look.py` |

复现：`./tools/verify.sh`；单独命令见 README。

## 9. 已知限制 / 风险

1. **无对象级深度遮挡**：GL Compatibility 下不做屏幕深度采样；雾体是解析薄板，通过对象像素的后方雾也会被积分。高光学厚度下远处/物体被统一洗淡（与参考同语言）；低机位仍有轻微横向明暗层（08 纵剖面跨度 15.1、16px 步进 ≤4.6）。
2. **2.5D 的结构性限制**：不能做向上翻腾的烟柱/悬空雾团（参考视频同样说明）。
3. **尾流下沿**：04 vs 05 同机位 ΔL* −3.9，处于参考 −3.6…−9.5 的下沿；继续加深会因地面透过率补偿而接近黑洞，未继续加码。GPU probe 的车下保留 47% / 回弹 1.05×/1.13× 是硬证据。
4. **仿真分辨率**：256²（≈0.28 m/texel）+ HDR-2D；尾流记忆 A 通道 0.18/s 衰减。
5. **直接光失效（本机）**：GL Compatibility / Intel HD 6000 下 DirectionalLight3D/OmniLight3D 对表面照明≈0（新工程最小复现 energy 0 vs 8 像素值相同）；场景一直是 ambient-only，高调化靠环境光/反照率/曝光。换机/换渲染器需复测。
6. **canvas sRGB 直出**：本机 `screen = scene_sRGB×T + scatter_sRGB`；雾色 uniform 写显示色。移植到 Forward+/Mobile 时必须重新校准颜色（写线性值会偏暗）。
7. **环境深度雾**：`Environment` 的指数雾开启（density 0.0045，浅雾色）用于远景空气透视；它不是可交互雾，二者叠加以中远景为主。
8. **HDR 2D 的兼容性**：雾体 RT 与仿真乒乓 RT 都必须 `use_hdr_2d=true`（2-bit alpha 坑）；移植到其它渲染器/版本需复测。
9. **参考可对照性**：视频为 Unity URP、未提供源码/参数；参考低机位不存在，低机位只按 brief 的“无黑场/无硬切线/跨度”验收；不做像素级匹配。
10. **自动演示路线**：固定圆弧/脚本驾驶绕过车辆物理，便于可复现出片；手动 WASD 仍是即时速度模型，不含碰撞（软边界限制在开阔场坪内）。

## 10. 复用记录（tech_refs / 资产）

- **GT-R05**（3D 低分辨率 RT / 两段式 Viewport / GL 深度坑）：复用了“World → 半分辨率效果 RT → 全分辨率合成”的两段式结构，以及在 GL Compatibility 下不依赖 `hint_depth_texture` 的结论。代码为本次新写；未复制具体 shader。
- **GT-R02**（Voronoi/噪声/程序化材质）：复用了 value-noise/hash 的写法风格与“先做中间量调试视图”的验收思路；未使用 Voronoi 本体的场景。
- **T-015 新增可复用结论**：
  - GL Compatibility 的 **2D SubViewport 默认 RGB10_A2（2-bit alpha）**，仿真乒乓 RT 把尾流记忆放 A 也必须 `use_hdr_2d=true`；
  - 本机 canvas pass 为 **sRGB 直出**（`screen = scene_sRGB×T + scatter_sRGB`），雾色 uniform 应写显示色；
  - 本机 GL Compatibility **直接光贡献≈0**（ambient-only），高调化需环境光/反照率补偿；
  - 高光学厚度下“每步乘性清薄”平衡值必然≈0，交互清薄应写目标值 + 趋近速率；尾流持久化用 A 通道记忆 + 目标下限，而非每帧乘性。
- **资产库**：**未使用** `game-assets` 中任何 GLB/字体/贴图；无 asset_ids。系统字体仅通过 `SystemFont` 引用，不打包分发。
- 新做：2.5D 俯视流体仿真 + 乒乓 SubViewport 调度、mover/vortex 打包、半分辨率 HDR-2D 雾体、GL 薄板 raymarch、尾流记忆、动态车头灯雾光、清晨高调雾港/车辆/机器人/地面/天空；T-015 的清薄/尾流/颜色/性能整改。
- 参考视频：只做机制研究，未入库任何帧/音频/素材。

## 11. 许可

- 代码、着色器、程序化几何/贴图：本项目原创（2026-12-01）。
- Godot 4.6：MIT。无第三方运行库。
- 参考视频与游戏画面：仅研究用途，不复制、不分发；详见 [`CREDITS.md`](../CREDITS.md)。
