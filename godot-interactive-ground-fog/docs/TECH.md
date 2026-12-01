# TECH · 贴地交互雾 / Interactive Ground Fog

> 任务：T-20261201-012 · 引擎：Godot 4.6 stable / GDScript / **GL Compatibility** / 1280×720
> 参考：B 站 BV1HJW36aEYT《40 秒看懂 Unity 贴地交互雾实现原理》（RepinSky）。只研究抽象机制；未复制代码/素材/场景。原理与时间码见 [`原理拆解.md`](原理拆解.md)。
> 场景、车辆、机器人、地面、天空、着色器均原创、程序化；无外部模型/贴图/运行库。

## 1. 结论与能力边界

- 复刻核心：**2.5D 平流雾** —— 俯视 2D 密度/流速仿真（双 RT 乒乓、半拉格朗日回溯、风/推力/旋涡力场、回弹基准噪声）+ 3D 视线步进（高度带 × Beer–Lambert）。
- 交互：玩家车 + 4 台巡航机器人经过时拨雾、留尾流；鼠标左键拖拽注入搅动力；扰动按“恢复速度”回弹；迹线由旋涡生命周期控制。
- GL Compatibility 约束：**不使用屏幕深度/屏幕纹理**；雾体是解析 y 薄板，半分辨率 RT + 全分辨率合成。
- 明确不做：真 3D 体积雾/上升烟柱（参考视频也说明做不到）、严格对象级深度遮挡、实时阴影。
- 默认质量（中）在 Intel HD Graphics 6000 / 1280×720 / 无垂直同步下两次实测 **38.7–46.1 FPS，P95 25.2–31.4ms**；高质量档为可选出片档（同机共享负载下 26.1–29.1 FPS，见 §7）。

## 2. 架构

```text
root Window (1280×720)
├─ WorldViewport (SubViewport 1280×720, UPDATE_ALWAYS, own_world_3d)
│   └─ World
│       ├─ Depot（原创低模堆场 + 地面 shader + 天空 + 灯光）
│       ├─ FogTruck（玩家）/ FogBot×4（巡航机器人）
│       └─ CameraRig（第三人称 / 高角度 3/4 / 贴地低机位）
├─ FogSim  (两个 256×256 SubViewport A/B 乒乓, RG=流速 B=密度)
├─ FogVolumeViewport (SubViewport 640×360, use_hdr_2d=true)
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
| `shaders/sky.gdshader` | 黄昏天空 + 低太阳 + 薄云 |
| `shaders/contact_shadow.gdshader` | 车底软接触影（替代实时阴影） |

## 3. 2.5D 仿真

### 3.1 存储与乒乓

- 纹理：`256×256 RGBA8`，`R,G = 流速`（编码 `v/2.5*0.5+0.5`），`B = 密度`，`A = 1`。
- 两张 SubViewport `FogSimA/B`；每帧只把目标视口设为 `UPDATE_ONCE`，读取另一张上一帧的结果。主合成始终使用“上一帧已完成”的目标纹理（1 帧延迟，无同帧读写）。
- 初帧 `u_seed` 直接写入基准噪声，避免长收敛；重置时再 seed 4 帧。

### 3.2 方程（与代码一致）

```glsl
// 反向追溯
uv2  = uv - vel * dt / world_size
dens = texture(prev, uv2).b

// 力场：风 + 旋涡噪声 + 密度梯度涡量
force = wind * wind_strength
force += (fbm(sq+2.3,8.1) - 0.5, fbm(sq-6.7,1.9) - 0.5) * swirl_gain
force += perpendicular(grad(density)) * vorticity_gain

// 车辆：径向推开 + 沿速度拖曳 + 清薄 + 尾流沟 + 边缘堆积
f     = 1 - smoothstep(0, radius, dist)
force += dir * push * f * strength + mover_vel * drag * f
clear += f * strength * 1.15
clear += (1 - smoothstep(0, radius*0.82, dist(trail_uv))) * strength * 0.75
rim   += smoothstep(0.16,0.42,f) * (1-smoothstep(0.42,0.80,f)) * strength

// 旋涡：CPU 按 age/life 衰减后传入切向力
force += tangent(d) * vortex.strength * f
// 鼠标：径向 + 沿拖拽速度
// 积分与回弹
vel = (vel + force*dt) * 0.982
dens *= 1 - clamp(clear*1.0, 0, 0.92)
dens += rim * 0.014
dens = mix(dens, baseline_fbm(uv + wind_drift), clamp(recovery*dt, 0, 1))
```

- 基准噪声：3 层 + 4 层 value-noise FBM 混合，`0.17 + 0.70*smoothstep(0.22,0.80,n)`，随 `wind` 缓慢平移。
- 旋涡 `age/life`：CPU 每帧递减，强度 `(1-age/life)^1.5`，半径随寿命增长 35%；最多 8 个。
- 实测读写链路：GPU probe `0.501 → 0.093（车下）→ 0.483（移除后）`，见 `tools/probe_sim_pipeline.gd`。

### 3.3 mover 打包

CPU 每帧把玩家 + 4 台机器人打包为 `PackedVector4Array`（uv、半径、强度）与速度数组；交互半径默认 4.2m，机器人取 55%。玩家速度越快 `interact_strength` 越高（0.35–1.25）。

## 4. 体积渲染

### 4.1 半分辨率雾体 RT（关键优化）

- 默认 `640×360`，`use_hdr_2d=true`；`render_mode unshaded, blend_disabled`。
- **为什么必须 HDR-2D**：GL Compatibility 下非 HDR 的 2D SubViewport 使用 RGB10_A2，alpha 只有 2 bit 且带抖动；把透射率存在 alpha 会导致可见网点。实测 constant 0.7 → 读回 0.667/0.333 交替；HDR 后 0.7 → 0.698。修复见 `docs/迭代记录.md`。
- 输入：相机基向量（forward/right/up）、tan(fov/2)、aspect、仿真纹理、雾参数、4 盏静态灯 + 车头灯（动态第 5 盏）。

### 4.2 视线与积分

```text
rd = normalize(forward + right*ndc.x*tanHalf*aspect + up*ndc.y*tanHalf)
求射线与 y∈[0.035, maxHeight] 薄板的 t0/t1
steps = 10 / 18 / 26（低/中/高）
每步:
  h        = (y-y0)/(y1-y0)
  profile  = (1 - smoothstep(0,1,h)) * mix(1,0.82,smoothstep(0,0.08,h))
  density  = density_tex(xz) * profile * detailNoise(xz,y)
  fog_col  = mix(lowColor, highColor, h) + colorLift
           + sunColor * pow(dot(rd,sunDir),7) * sunStrength
           + Σ lampColor * exp(-dist² * falloff) * lampStrength
  stepT    = exp(-density * densityParam * extinction * stepLen)
  scatter += T * fog_col * (1 - stepT)
  T       *= stepT
输出 RGBA = (scatter, T)
```

- 高度带：`1 - smoothstep(0,1,h)`，贴地最强；地面通过整体密度/消光控制仍可见。
- 细节：3 层 value noise，采样 xz 被噪声轻微扰动（±0.02 UV）打散 256² 的低频块；竖向频率 1.15 让雾呈现丝状层。
- 光源：4 盏静态暖灯 + 玩家车头灯在雾中形成暖色光池；太阳相位项提供逆光散射。
- 合成：`scene*T + scatter`，再对比/暗角/1.5/255 dither；全分辨率 pass 只采样两张纹理，成本很低。
- 视图模式：0 成片 / 1 俯视密度+流速场（带等密线与 2m 网格）/ 2 仅场景 / 3 仅雾体。

### 4.3 相机进出雾

- 第三人称跟随（距离 10.5，高度 6.0）；高角度 3/4（+9,15.5,+12.5）；贴地低机位（高度 1.06，距离 5.6）；垂直俯视（高度 24，北朝上）。
- 相机位于薄板内部时 raymarch 从 `t=0` 开始，自然进入白化；离开薄板后恢复。位置/注视点指数平滑。

## 5. 交互与恢复

| 机制 | 实现 | 证据 |
| --- | --- | --- |
| 车辆拨雾 | 每帧打包 5 个 mover；径向推力 + 拖曳 + 清薄 + 尾流沟 + 边缘堆积 | 截图 04/08，GPU probe 0.220→0.004 |
| 持续尾流 | 车后 0.17s 生成旋涡（切向力、life 2.6s、强度随速度） | 密度场截图 07 的橙色速度尾迹 |
| 边缘柔化 | `1-smoothstep(0,radius,dist)` + 细节噪声 UV 扰动 | 截图 04 的软边通道 |
| 鼠标搅动 | 左键拖拽：地面拾取 → 推力/速度力 + 局部清薄；松开后强度指数衰减 | GPU probe 0.248→0.009，4s 后 0.218 |
| 恢复 | `mix(density, baseline, recovery*dt)`；默认 0.20/s | 截图 04→05；GPU probe 回弹 fraction 1.35 |
| 重置 | `seed_steps=4` + 清空旋涡/鼠标 | headless smoke |

## 6. 参数与 UI

| 控件 | 范围 | 默认 | 说明 |
| --- | --- | --- | --- |
| 雾高度 | 0.4–6.0 m | 2.8 | 薄板厚度 |
| 密度 | 0.10–2.0 | 0.95 | 光学厚度 |
| 噪声尺度 | 0.5–3.5 | 1.6 | 基准/细节频率 |
| 交互半径 | 0.6–6.0 m | 4.2 | mover/鼠标 |
| 恢复速度 | 0.05–1.5 /s | 0.20 | 回弹速率 |
| 风强度 | 0–1.2 | 0.35 | 力场与漂移 |
| 雾色 | ColorPicker | #9EB8C7 附近 | 低/高色派生 |
| 质量档 | 低/中/高 | 中 | RT/步数/细节/仿真频率 |
| 视图 | 成片/密度场/场景/雾体 | 成片 | F1 或按钮循环 |

- HUD 右上实时 FPS / 帧时间 / draw calls / 仿真分辨率/频率/步数；左下 1.2s 内的帧时间均值。
- 快捷键：WASD/方向键驾驶、左键拖拽推雾、C 相机、空格暂停、R 重置、H 面板、1/2/3 质量、F1 视图。

## 7. 性能（【事实】，2026-12-01 实测）

机器：Intel HD Graphics 6000 · OpenGL 4.1 Compatibility · 1280×720 窗口 · 垂直同步关 · Godot 4.6 stable。
共享 macOS 机器（同时有其它任务 worker 运行）；两次独立复跑，每档 240 帧采样，含 HUD 与自动演示。

| 配置 | 平均 FPS（两次采样） | P95 帧时间（两次） | draw calls | primitives |
| --- | ---: | ---: | ---: | ---: |
| 中（默认，18 步，640×360，仿真 60Hz） | **46.1 / 38.7** | **25.2 / 31.4 ms** | 191 / 154 | 7,860 / 6,750 |
| 高（26 步，640×360，细节 3） | 29.1 / 26.1 | 40.9 / 43.7 ms | 141 / 151 | 5,966 / 6,632 |
| 低（10 步，480×270，仿真 30Hz） | 69.4 / 60.3 | 20.8 / 22.2 ms | 156 / 136 | 6,866 / 6,462 |
| 仅场景（view mode 2） | 82.4 / 75.3 | 20.4 / 15.3 ms | 142 / 143 | 6,746 / 6,536 |
| 密度场（view mode 1） | 79.8 / 77.0 | 20.6 / 15.1 ms | 134 / 142 | 6,220 / 6,350 |

> 两次采样分别发生在共享机器 load≈3 与 load≈4.5–5；第一列为较低负载，第二列为 `verify.sh` 全量复跑。
> 平均 FPS 与 P95 均随其它 worker 负载波动；默认中档两次都 ≥30 FPS（最低一次 avg 38.7、P95 31.4ms）。

- 优化路径：全分辨率 raymarch（16 步）只有 34.5 FPS → **半分辨率雾体 RT** 后中档 46.1 FPS（同负载）；高质量档只提升步数/细节，不改 RT 尺寸。
- 低档同时把仿真降到 30Hz、RT 降到 480×270；场景本身只有低模基本体 + 4 盏全向灯 + 无实时阴影。
- 已知风险：**高质量档在共享负载下会跌破 30 FPS**；发布默认中档。P95 比平均更重要：中档 P95 25.2ms（≈39.7 FPS），低档 P95 20.8ms。
- DC 计数含 HUD 控件批次；3D 本体约 80–90 dc。截图/录屏工具另起 SubViewport，不计入运行时性能。

## 8. 验收与证据

| 项 | 结果 | 文件 |
| --- | --- | --- |
| headless smoke | **PASS** 111 checks / 6 shaders | `tools/smoke_ground_fog.gd` 末行 `GROUND_FOG_SMOKE_OK` |
| 首步管线探针 | PASS（乒乓、vec4 数组、交互/回弹读回） | `tools/probe_sim_pipeline.gd` |
| GPU 交互探针 | PASS：baseline 0.220→cleared 0.004→recovered 0.296；鼠标 0.248→0.009→0.218 | `tools/probe_interaction.gd` |
| headless 600 帧 | 0 SCRIPT ERROR / 0 ERROR | `docs/verification.txt` |
| 真实 GPU 600 帧 | 0 SCRIPT ERROR / 0 ERROR | 同上 |
| 截图 | 11 张 1280×720 | `docs/screenshots/` |
| 媒体 | 10s MP4（2.6MB）+ 10s GIF（7.2MB） | `docs/ground_fog_10s.mp4/.gif` |
| 性能 | 中档 46.1 FPS / P95 25.2ms | `tools/probe_ground_fog.gd` |

复现：`./tools/verify.sh`；单独命令见 README。

## 9. 已知限制 / 风险

1. **无对象级深度遮挡**：GL Compatibility 下不做屏幕深度采样；雾体是解析薄板，通过对象像素的后方雾也会被积分。运动物体因局部清雾而不明显；静态高物体在薄板以上不会被盖住，但在薄板内的近似可能与真实遮挡有偏差。
2. **2.5D 的结构性限制**：不能做向上翻腾的烟柱/悬空雾团（参考视频同样说明）。
3. **高质量档性能**：26 步 + 3 层细节在共享负载下约 29 FPS；默认中档 46 FPS。若目标机器更弱，建议低档或降低 `u_steps`/RT。
4. **仿真分辨率**：256²（≈0.28 m/texel）限制极细尾流；合成阶段用细节噪声/UV 扰动打散块感，但不是真高分辨率流体。
5. **参考视频可对照性**：视频为 Unity URP、未提供源码/参数；管线是从烧录字幕与画面推断，无法逐行对照，也不做像素级匹配。
6. **环境深度雾**：`Environment` 的指数雾仍开启（很淡）用于远景空气透视；它不是可交互雾，二者叠加以中远景为主。
7. **自动演示路线**：视频用固定圆弧/脚本驾驶绕过车辆物理，便于可复现出片；手动 WASD 仍是即时速度模型，不含碰撞（软边界限制在开阔场坪内）。
8. **HDR 2D 的兼容性**：`use_hdr_2d=true` 是修复 2-bit alpha 的必要条件；移植到其它渲染器/版本需复测该行为。

## 10. 复用记录（tech_refs / 资产）

- **GT-R05**（3D 低分辨率 RT / 两段式 Viewport / GL 深度坑）：复用了“World → 半分辨率效果 RT → 全分辨率合成”的两段式结构，以及在 GL Compatibility 下不依赖 `hint_depth_texture` 的结论。代码为本次新写；未复制具体 shader。
- **GT-R02**（Voronoi/噪声/程序化材质）：复用了 value-noise/hash 的写法风格与“先做中间量调试视图”的验收思路；未使用 Voronoi 本体的场景。
- **资产库**：**未使用** `game-assets` 中任何 GLB/字体/贴图；无 asset_ids。系统字体仅通过 `SystemFont` 引用，不打包分发。
- 新做：2.5D 俯视流体仿真 + 乒乓 SubViewport 调度、mover/vortex 打包、半分辨率 HDR-2D 雾体、GL 薄板 raymarch、动态车头灯雾光、原创堆场/车辆/机器人/地面/天空。
- 参考视频：只做机制研究，未入库任何帧/音频/素材。

## 11. 许可

- 代码、着色器、程序化几何/贴图：本项目原创（2026-12-01）。
- Godot 4.6：MIT。无第三方运行库。
- 参考视频与游戏画面：仅研究用途，不复制、不分发；详见 [`CREDITS.md`](../CREDITS.md)。
