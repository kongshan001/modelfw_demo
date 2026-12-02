# TECH · 贴地交互雾 / Interactive Ground Fog

> 任务：T-20261201-012（首版）+ **T-20261201-015（雾气整改，方向 A：清晨高调雾港）** + **T-20261202-001（动量驱动交互，物理感升级）** · 引擎：Godot 4.6 stable / GDScript / **GL Compatibility** / 1280×720
> 参考：B 站 BV1HJW36aEYT《40 秒看懂 Unity 贴地交互雾实现原理》（RepinSky）。只研究抽象机制；未复制代码/素材/场景。原理与时间码见 [`原理拆解.md`](原理拆解.md)。
> 场景、车辆、机器人、地面、天空、着色器均原创、程序化；无外部模型/贴图/运行库。
> T-015 整改依据：[`art-review/雾气整改brief.md`](art-review/雾气整改brief.md)；复评/证据：[`art-review/evidence-after.md`](art-review/evidence-after.md)。

## 1. 结论与能力边界

- 复刻核心：**2.5D 平流雾** —— 俯视 2D 密度/流速仿真（双 RT 乒乓、半拉格朗日回溯、风/推力/旋涡力场、回弹基准噪声 + 尾流记忆）+ 3D 视线步进（高度带 × Beer–Lambert）。
- 交互（T-001）：玩家车 + 4 台巡航机器人以**偶极势流动量源**把雾推开/绕流；两侧按 Strouhal 频率交替脱落反号涡，形成卷动尾流；密度由平流/扩散/回填恢复，车体只保留固体排除边界（不再直接擦除）。鼠标左键拖拽注入搅动动量。
- GL Compatibility 约束：**不使用屏幕深度/屏幕纹理**；雾体是解析 y 薄板，半分辨率 HDR-2D RT + 全分辨率合成。
- 明确不做：真 3D 体积雾/上升烟柱（参考视频也说明做不到）、严格对象级深度遮挡、实时阴影。
- 视觉（T-015 后）：全场高调乳白雾幕（02 场地 L\* 56–68，`<L*30` 0%），俯视开敞区 L\* 60.6、乳白覆盖 92.7%，远段雾色 `#8A9796`（vs `#8A9A97` ΔE1.8）；低机位纵剖面跨度 15.1（≤40）。
- 默认质量（中）在 Intel HD Graphics 6000 / 1280×720 / 无垂直同步下实测 **43.4 FPS，P95 29.8ms**（共享负载 load≈4；T-015 为 50.4 / 28.9ms）；高档 41.3 FPS（720×405/32 步，出片档），低档 62.8 FPS（见 §7）。

## 2. 架构

```text
root Window (1280×720)
├─ WorldViewport (SubViewport 1280×720, UPDATE_ALWAYS, own_world_3d)
│   └─ World
│       ├─ Depot（原创低模堆场 + 地面 shader + 天空 + 灯光）
│       ├─ FogTruck（玩家）/ FogBot×4（巡航机器人）
│       └─ CameraRig（3/4 默认 / 第三人称 / 贴地低机位 / 垂直俯视）
├─ FogSim  (两个 256×256 HDR-2D SubViewport A/B 乒乓, RG=流速 B=密度 A=尾流卷吸年龄)
├─ FogVolumeViewport (SubViewport 640×360 / 高档 720×405, use_hdr_2d=true)
│   └─ ColorRect + fog_volume.gdshader（视线薄板 raymarch → RGB=散射, A=T）
├─ CompositeLayer (CanvasLayer 0)
│   └─ ColorRect + ground_fog_composite.gdshader（scene×T + scatter, 调色/dither）
└─ HUD (CanvasLayer 10, 全分辨率中文参数台)
```

| 文件 | 作用 |
| --- | --- |
| `scripts/main.gd` | 视口/合成/HUD 接线、参数、输入、相机、演示/截图 API |
| `scripts/fog_sim.gd` | 乒乓调度、mover/旋涡打包、Strouhal 涡街调度、恢复/重置、headless 分支 |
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

- 纹理：`256×256` **HDR-2D（RGBA16F）**，`R,G = 流速`（编码 `v/4.0*0.5+0.5`，VMAX=4 m/s），`B = 密度`，`A = 尾流卷吸年龄`（0–1）。
- **为什么必须 HDR-2D**：非 HDR 的 2D SubViewport 是 RGB10_A2，A 仅 2 bit 且抖动；把尾流记忆放 A 后实测 0.667 永不衰减（黑洞/尾流不恢复）。`use_hdr_2d=true` 后 A 可平滑衰减（与雾体 RT 同一个 GL 坑，见 §9）。
- 两张 SubViewport `FogSimA/B`；每帧只把目标视口设为 `UPDATE_ONCE`，读取另一张上一帧的结果。主合成始终使用“上一帧已完成”的目标纹理（1 帧延迟，无同帧读写）。
- 初帧 `u_seed` 直接写入基准噪声、`wake=0`，避免长收敛；重置时再 seed 4 帧。

### 3.2 方程（基础输运；车体交互部分已被 §3.4 取代）

> T-20261202-001 起：车体/机器人不再用“目标清薄 + 尾流记忆下限”改密度，改为
> **动量注入 + 交替涡街 + 密度平流/扩散回填 + 固体排除边界**。下面的代码块保留为
> 基础场方程（风、环境涡量、半拉格朗日输运、旋涡生命周期、基准回弹）；交互项以 §3.4 为准。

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
- 尾流卷吸年龄：只由**移动**尾流/涡街写入（静止车辆不写），A 通道随流输运、0.18/s 衰减；只参与 ≤42% 的轻微亏损，不再写 70% 目标下限。
- 旋涡 `age/life`：CPU 每帧递减，强度 `(1-age/life)^1.5`，半径随寿命增长 35%；最多 16 个（寿命 4.0s，带符号）。
- 实测读写链路（T-001 后）：GPU probe `baseline 0.377 / ambient 0.595 → cleared 0.237（保留环境密度的 40%）→ 2.5s 0.89× / 6.5s 1.19×`；鼠标搅动 0.595→0.498→0.511。见 `tools/probe_interaction.gd`。

### 3.3 mover 打包

CPU 每帧把玩家 + 4 台机器人打包为 `PackedVector4Array`（uv、半径、强度）与速度数组；交互半径默认 **2.8m**，机器人取 55%。玩家速度越快 `interact_strength` 越高（0.35–1.25）。T-20261202-001 起 mover 数据同时驱动 §3.4 的动量源与涡街调度（每台 mover 独立相位，不重复计入）。

### 3.4 物理交互模型（T-20261202-001）

#### 3.4.1 问题诊断与替换关系

T-015 的交互是 `keep = 1 − 0.72·(1 − e^(−0.9·clear))` 的目标清薄 + A 通道尾流下限：它**直接写密度**，再用 `0.24/s` 回弹填回。视觉上表现为“雾被均匀擦掉一条、再慢慢长回来”，没有动量、压力、绕流、涡量，所以缺乏现实物理感。

T-20261202-001 把车体交互拆成四件事，**清薄只保留为固体排除边界**：

| 机制 | 旧（T-015） | 新（T-001） |
| --- | --- | --- |
| 车体 | 目标清薄（保留 43–50%）+ 尾流沟清薄 | **固体排除**：车身占据体积，密度只封顶（`min`）不下挖；静止时仍保留 43% 以上 |
| 速度场 | 径向推力 + 拖曳 + 旋涡切向力 | **偶极势流目标 + 松弛注入**（前方滞止、两侧加速绕流、后方由涡街闭合） |
| 尾流 | A 通道乘性下限（目标 30%） | **交替符号涡街 + curl 噪声**；密度由平流/卷吸决定，A 仅保留轻微卷吸亏损（≤42%） |
| 恢复 | 目标值回弹 | **平流 + 扩散回填 + 基准回弹**，指数平滑，无突变 |

降级/兼容：`u_push`（静止局部排开）、`u_clear`（固体排除强度）、`u_relax`（基准回弹）保留；`mover_keep_fraction()` 仍是固体排除封顶公式，headless smoke 继续用它做口径校验。

#### 3.4.2 动量注入（偶极子源）

对每台 mover `i`（位置 `x_i`、半径 `R_i`、强度 `w_i`、速度 `v_i`）：

```text
q      = x − x_i
U      = 0.55·v_i + 0.25·w_wind·wind          // 雾的相对来流（滑移 0.55）
û      = normalize(U)（静止时取风向）
r²     = |q|² + 0.30·R²                        // 软化核，避免 r→0 奇点
u_dip  = |U|·R²·(û·r² − 2(q·û)·q) / r⁴         // 2D 圆柱势流扰动（偶极子）
u*     = clamp(U + u_dip, ±0.85·VMAX)
F_m   += k_m·f_i(q)·(u* − u)                    // 速度松弛，不是瞬时改密度
f_i    = 1 − smoothstep(0.85R, 1.5R, |q|)
k_m    = momentum·w_i·(1.1/s 静止；3.2/s 移动)
```

- 前方（`q ∥ −û`）：`u* ≈ 0`，形成滞止并按势流分流；两侧：`|u*| ≈ 2|U|`，雾被加速绕开；后方势流闭合，真实尾流由涡街补足。
- 静止物体 `U=0` 时目标速度为零，只做局部速度阻尼 + `u_push·0.20` 的弱径向排开，不会凭空“吹”雾。
- 额外小项 `0.02·u_drag·v_i` 代表车体对空气的拖曳带出；与偶极子分工明确，不重复计算。

#### 3.4.3 涡街与湍流

Strouhal 调度（CPU，每台 mover 独立相位，`D ≈ 1.5R`）：

```text
f_shed = clamp(St·|v_i|/D, 0.05, 2.0)          St 默认 0.35（0.10–0.80 可调）
每个 shedding 周期在两侧 ±1.0R、后方 −0.55R 各注入一个反号涡（涡核在固体排除半径之外）：
Γ_side = ±street_gain·clamp(0.16·|v_i|·D, 0.4, 6.0)·w_i·(1 ∓ 0.60·yaw)
yaw    = clamp(转向角速度·0.60, −1, 1)          // 转向时内外侧强度不对称
寿命 4.0s，初始半径 0.62R，随寿命 ×(1+0.35(1−fade))，随主流漂移 v_drift = 0.35·v_i + 0.30·w_wind
```

shader 侧注入切向力 + 离心（**主密度响应由平流完成**；另有亚网格低压核封顶）：

```text
F_v += Γ·(q⊥/|q|)·(1 − smoothstep(0, R_v, |q|))
F_v += 0.10·|Γ|·(q/|q|)·f                       // 涡核离心排开
// 亚网格低压核：密度封顶 base·(1−0.60·vortex_core)；涡外环 +0.0015/步堆积
```

尾流卷吸源：车后 0.12s 的圆核 `wake_src = trail·(mspd/7)·w`，另加沿 −v 方向、长度 `1.6·U`（2.5–16m）、宽 0.55–1.15R 的尾流带；A 通道 0.18/s 衰减。

小尺度湍流用 curl 噪声（2 层 value noise，前向差分）：

```text
ψ  = fbm2(0.55·noise_scale·x + 0.08·wind·t)
F_t = 0.60·turbulence·(∂ψ/∂z, −∂ψ/∂x)           // ε=0.35，无散度、只打旋
```

#### 3.4.4 密度响应

```text
d*    = advect(d, u)                            // 半拉格朗日，与流速一起回溯
div   = ∇·u（中心差分，m/s per m）
d     = d*·clamp(1 − continuity·div·Δt, 0.92, 1.08)   // 连续性修正（辐散变薄/辐合增厚）
d     = mix(d, avg4(d), clamp(refill·Δt, 0, 0.35))    // 扩散回填：侧向/底部补给
d     = mix(d, base, clamp(recovery·Δt, 0, 1))        // 基准噪声回弹（指数平滑）
d     = min(d, base·keep_body)                        // 固体排除边界（只封顶）
d     = min(d, base·(1 − 0.42·wake))                  // 尾流卷吸亏损（轻微，最低 58%）
d     = min(d, base·(1 − 0.60·vortex_core))           // 低压涡核（随 |Γ|，最低 40%）
d     = d + 0.0015·vortex_shell                         // 涡外环轻微堆积
d     = d + rim·0.0008·pile                           // 车头/侧缘堆积（0.0008 与回弹平衡）
```

- **没有“每帧清薄”**：车下的低密度由固体排除封顶产生，随后被速度场输运到后方；扩散/回填与基准回弹把它平滑填回。
- 回填不是瞬间：`refill` 0.45/s 的扩散 + `recovery` 0.30/s 的指数回弹（尾流内 ×0.70 抑制），实测回填曲线单调（见 `docs/physics/`）。
- 尾流 A 通道只作为“卷吸年龄”参与 `≤30%` 的轻微亏损，不再写 70% 目标下限。

#### 3.4.5 离散、稳定性与性能

- 网格 256²（Δx≈0.281m），HDR-2D RGBA16F；RG=流速（编码 ±VMAX，VMAX=4.0 m/s），B=密度，A=尾流年龄。
- 半拉格朗日回溯无 CFL 硬限制；仍约束步长 `Δt≤0.05s`、速度 clamp ±4 m/s、力每步有界、密度 clamp [0,1]，阻尼 0.982/步；60Hz（中/高）/30Hz（低）。
- 涡池 16（每台 mover 独立相位，超限淘汰最旧），shader 循环带 early break；curl 噪声只在 `turbulence>0` 时计算；低质量档 `turbulence` 置 0、涡池降为 10，不动核心动量/密度响应。
- 新增参数（参数台）：动量强度（0–3，默认 1.0）、涡街强度（0–2，默认 1.0）、涡街频率 St（0.10–0.80，默认 0.35）、湍流（0–1.5，默认 0.45）、回填速度（0–1.5 /s，默认 0.45）；保留原有 8 个参数与滑杆。

#### 3.4.6 速度相关与验收口径

- `f_shed ∝ U/D`、`Γ ∝ U·D`、尾流带长度 1.6·U → 尾流长度/涡量随速度单调递增；`tools/probe_physics.gd` 用 2/5/8 m/s 三档量测尾流长度、涡旋数量、最大涡量、寿命与恢复时间（实测 11/31/50m、4 涡、curl 1.45/3.57/4.52 /s，见 §8）。
- 多 mover：每台独立相位 + 统一涡池上限，叠加自然；不共享清薄权重，因此没有重复计入。
- 观感目标：远看仍是 T-015 的高调乳白雾幕；近看车后有卷动/打旋/推挤与柔边，无黑色空洞、条带或网点。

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
| 车辆绕流/排开 | 5 个 mover；偶极势流动量源（前方滞止、两侧加速）+ 固体排除封顶 + 速度相关尾流带（1.6·U，2.5–16m） | 04/05 同机位：尾流 ΔL* −4.2（before −2.8），车下保留环境密度 40% |
| 交替涡街 | CPU 每台 mover 独立相位：f=St·U/D（St=0.35）；两侧 ±1.0R/后方 −0.55R 注入反号涡，Γ∝U·D，寿命 4.0s，随流漂移；转向 ±60% 强度差 | `probe_physics`：5 m/s 4 个涡 / 4 个 curl 团；转向 asym 0.29 |
| 密度响应 | 半拉格朗日平流 + 连续性修正 + 扩散回填 + 基准回弹 + 尾流卷吸（≤42%）+ 涡核低压（≤60%）；无每帧清薄 | 07 密度场：涡核/外环清晰；正常视图为软卷动 |
| 边缘柔化 | `1-smoothstep(0,radius,dist)` + 细节噪声 UV 扰动 + 稳定 Bayer | 截图 04 软边；08 纵剖面 16px 步进 ≤4.6 |
| 鼠标搅动 | 左键拖拽：地面拾取 → 推力/速度力 + 局部混合（0.12）；松开后强度指数衰减 | GPU probe 0.595→0.498，回填 0.511 |
| 恢复 | `mix(density, base, recovery*dt)`（0.30/s）+ `refill` 扩散（0.45/s）+ 尾流内 ×0.70；A 0.18/s 衰减 | 静态车：2.5s 0.89×、6.5s 1.19×；运动尾流 50% 5.5–8.1s、90% 10.8–18.5s |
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
| 恢复速度 | 0.05–1.5 /s | **0.30** | 基准噪声回弹速率 |
| 风强度 | 0–1.2 | **0.35** | 力场与漂移（≈0.22 m/s） |
| 动量强度 | 0–3.0 | **1.0** | 偶极动量源松弛增益 |
| 涡街强度 | 0–2.0 | **1.0** | 反号涡 Γ 倍率 |
| 涡街频率 | 0.10–0.80 | **0.35** | Strouhal 数 St（f=St·U/D） |
| 湍流 | 0–1.5 | **0.45** | curl 噪声增益（低质量档置 0） |
| 回填速度 | 0–1.5 /s | **0.45** | 密度扩散/侧向回填 |
| 雾色 | ColorPicker | **#849292**（渲染后 #8A9796） | sRGB 直出；低=选中色，高=同色 |
| 质量档 | 低/中/高 | 中 | 12/24/32 步；480×270 / 640×360 / 720×405；仿真 30/60/60Hz |
| 视图 | 成片/密度场/场景/雾体/速度场/涡量场/物理叠加 | 成片 | F1 或按钮循环（7 档） |

- HUD 右上实时 FPS / 帧时间 / draw calls / 仿真分辨率/频率/步数/活跃涡数；默认相机为 3/4 高角度。
- 快捷键：WASD/方向键驾驶、左键拖拽推雾、C 相机、空格暂停、R 重置、H 面板、1/2/3 质量、F1 视图。

## 7. 性能（【事实】，T-001 后 2026-12-02 实测）

机器：Intel HD Graphics 6000 · OpenGL 4.1 Compatibility · 1280×720 窗口 · 垂直同步关 · Godot 4.6 stable。
共享 macOS 机器（同时有其它任务 worker 运行，loadavg≈4）；每档 240/160/120 帧采样，含 HUD 与自动演示。

| 配置 | 平均 FPS（独立 / verify） | P95 帧时间（独立 / verify） | draw calls | primitives |
| --- | ---: | ---: | ---: | ---: |
| 中（默认，24 步，640×360，仿真 60Hz） | **43.4 / 41.8** | **29.8 / 30.6 ms** | 168 / 191 | 7,706 / 8,326 |
| 高（32 步，720×405，细节 2） | **41.3 / 38.0** | **31.9 / 32.9 ms** | 185 / 188 | 7,660 / 7,584 |
| 低（12 步，480×270，仿真 30Hz，湍流 0） | **62.8 / 60.3** | **22.9 / 24.5 ms** | 190 / 192 | 8,328 / 8,478 |
| 仅场景（view mode 2） | 69.7 / 64.7 | 20.8 / 21.6 ms | 188 / 174 | 8,594 / 8,098 |
| 密度场（view mode 1） | 70.3 / 65.5 | 21.8 / 20.2 ms | 165 / 183 | 7,676 / 8,138 |

> T-001 的仿真新增：动量偶极子（8 mover）、curl 噪声、16 涡街循环、密度邻域扩散/连续性；中档从 T-015 的 50.4 FPS 降到 43.4 FPS（独立）/ 41.8 FPS（verify 全量），共享负载波动大，仍 ≥30 FPS / P95 ≤33.3ms。
> 低档把 `turbulence` 置 0、涡池降到 10，只降尾流细节，不砍动量/密度响应；高档仍 41 FPS。
> DC 计数含 HUD 控件批次（新增 5 个滑杆约 +20 dc）；3D 本体约 80–90 dc。截图/录屏工具另起 SubViewport，不计入运行时性能。

## 8. 验收与证据

| 项 | 结果 | 文件 |
| --- | --- | --- |
| headless smoke | **PASS** 162 checks / 6 shaders（含两个 HDR-2D RT、涡街/尾流参考模型） | `tools/smoke_ground_fog.gd` 末行 `GROUND_FOG_SMOKE_OK` |
| 首步管线探针 | PASS（乒乓、vec4 数组、交互/回弹读回） | `tools/probe_sim_pipeline.gd` |
| GPU 交互探针 | PASS：baseline 0.377 / ambient 0.595→cleared 0.237（保留环境密度 40%）→ 2.5s 0.89× / 6.5s 1.19×；鼠标 0.595→0.498→0.511 | `tools/probe_interaction.gd` |
| GPU 物理探针 | PASS：2/5/8 m/s 尾流 11/31/50m、涡 2/4/4、curl 团 1/4/6、max curl 1.45/3.57/4.52 /s；50% 恢复 5.5/8.1/6.4s，90% 10.8/18.5/12.7s；转向 asym 0.29 | `tools/probe_physics.gd`、[`physics/physics-evidence.md`](physics/physics-evidence.md) |
| headless 600 帧 | 0 SCRIPT ERROR / 0 ERROR | `docs/verification.txt` |
| 真实 GPU 600 帧 | 0 SCRIPT ERROR / 0 ERROR | 同上 |
| 截图 | 11 张沿用 T-015 机位（T-001 内容重出）+ 物理 before/after 各 8 张（3/4/俯视/低机位/尾流/回填/密度场） | `docs/screenshots/`、`docs/screenshots_physics_before/`、`docs/screenshots_physics_after/` |
| 调试视图 | 密度 / 速度 / 涡量 / 物理叠加（view mode 1/4/5/6） | `docs/screenshots_physics_after/07*` |
| 媒体 | T-015 10s MP4/GIF + T-001 物理演示 10s MP4（1.3MB）/ GIF（5.0MB ≤8MB） | `docs/ground_fog_10s.*`、`docs/ground_fog_physics_10s.*` |
| 性能 | 中档 43.4 FPS / P95 29.8ms（verify 41.8 / 30.6ms；高 41.3 / 31.9；低 62.8 / 22.9） | `tools/probe_ground_fog.gd` |
| P0 量化 | 见 [`art-review/evidence-after.md`](art-review/evidence-after.md)：P0-1…P0-4 全绿；T-001 尾流 ΔL* −4.2 | `measure_fog_look.py` |

复现：`./tools/verify.sh`；单独命令见 README。

## 9. 已知限制 / 风险

1. **无对象级深度遮挡**：GL Compatibility 下不做屏幕深度采样；雾体是解析薄板，通过对象像素的后方雾也会被积分。高光学厚度下远处/物体被统一洗淡（与参考同语言）；低机位仍有轻微横向明暗层（08 纵剖面跨度 15.1、16px 步进 ≤4.6）。
2. **2.5D 的结构性限制**：不能做向上翻腾的烟柱/悬空雾团（参考视频同样说明）。
3. **尾流与涡街观感**：04/05 同机位尾流 ΔL* **−4.2**（before −2.8），在参考 −3.6…−9.5 区间；涡核/外环在密度场/涡量场调试视图清晰，但在 640×360 体积积分 + 高调雾里是**软卷动**，不是高对比漩涡。若要更强的成片对比需加深涡核封顶，会牺牲 T-015 的高调乳白观感；本轮未继续加码。车下保留环境密度 40%、静态回弹 2.5s 0.89×/6.5s 1.19× 是硬指标。
4. **仿真分辨率**：256²（≈0.28 m/texel）+ HDR-2D；16 涡池、寿命 4.0s、A 通道 0.18/s 衰减。运动尾流的 90% 回填时间 10.8–18.5s（50% 5.5–8.1s），比静态车（2.5s/6.5s 探针）慢，符合“尾流保留数秒”的目标但偏长；可调 `recovery`/`refill` 缩短。
5. **动量驱动的新脆弱点**：VMAX 从 2.5 提到 4.0 m/s 才能容纳 7 m/s 车的滑移流；若把车辆速度上限继续提高，需要同步提高 VMAX 或调整滑移，否则流场会削顶。涡街在 256² 上能分辨 1.4–2.2m 的核；更小尺度的涡会被网格/体积积分平滑。
6. **直接光失效（本机）**：GL Compatibility / Intel HD 6000 下 DirectionalLight3D/OmniLight3D 对表面照明≈0（新工程最小复现 energy 0 vs 8 像素值相同）；场景一直是 ambient-only，高调化靠环境光/反照率/曝光。换机/换渲染器需复测。
7. **canvas sRGB 直出**：本机 `screen = scene_sRGB×T + scatter_sRGB`；雾色 uniform 写显示色。移植到 Forward+/Mobile 时必须重新校准颜色（写线性值会偏暗）。
8. **环境深度雾**：`Environment` 的指数雾开启（density 0.0045，浅雾色）用于远景空气透视；它不是可交互雾，二者叠加以中远景为主。
9. **HDR 2D 的兼容性**：雾体 RT 与仿真乒乓 RT 都必须 `use_hdr_2d=true`（2-bit alpha 坑）；移植到其它渲染器/版本需复测。
10. **参考可对照性**：视频为 Unity URP、未提供源码/参数；参考低机位不存在，低机位只按 brief 的“无黑场/无硬切线/跨度”验收；不做像素级匹配。
11. **自动演示路线**：固定圆弧/脚本驾驶绕过车辆物理，便于可复现出片；手动 WASD 仍是即时速度模型，不含碰撞（软边界限制在开阔场坪内）。

## 10. 复用记录（tech_refs / 资产）

- **GT-R05**（3D 低分辨率 RT / 两段式 Viewport / GL 深度坑）：复用了“World → 半分辨率效果 RT → 全分辨率合成”的两段式结构，以及在 GL Compatibility 下不依赖 `hint_depth_texture` 的结论。代码为本次新写；未复制具体 shader。
- **GT-R02**（Voronoi/噪声/程序化材质）：复用了 value-noise/hash 的写法风格与“先做中间量调试视图”的验收思路；未使用 Voronoi 本体的场景。
- **T-015 新增可复用结论**：
  - GL Compatibility 的 **2D SubViewport 默认 RGB10_A2（2-bit alpha）**，仿真乒乓 RT 把尾流记忆放 A 也必须 `use_hdr_2d=true`；
  - 本机 canvas pass 为 **sRGB 直出**（`screen = scene_sRGB×T + scatter_sRGB`），雾色 uniform 应写显示色；
  - 本机 GL Compatibility **直接光贡献≈0**（ambient-only），高调化需环境光/反照率补偿；
  - 高光学厚度下“每步乘性清薄”平衡值必然≈0，交互清薄应写目标值 + 趋近速率；尾流持久化用 A 通道记忆 + 目标下限，而非每帧乘性。
- **T-001 新增可复用结论**：
  - 2.5D 雾的“物理感”来自**速度场源项 + 涡量**，不是密度写值；把清薄改成固体排除封顶 + 平流/扩散/回填后，尾流自然出现卷动且没有黑洞。
  - 高光学厚度下密度差被 Beer–Lambert 压缩：尾流 ΔL* 主要由**封顶比例**决定；涡街要在成片里可读，需要涡核低压（本实现 60% 封顶）+ 外环堆积，但会与高调观感拉扯。
  - 涡街用 CPU 每 mover 独立相位（f=St·U/D）比 shader 内统一频率更稳；16 涡池 + 4s 寿命可在 5 台 mover 下保持 4–6 个可见结构。
  - 量测运动尾流时，**单点时间基线会被湍流漂移污染**；用两套同步 FogSim（有/无 mover，同 t=0/seed）逐像素差才稳定，且 90% 回填应相对参考密度而非初始亏损。
  - 速度编码 VMAX 必须覆盖 mover 速度的滑移分量（0.55U）；2.5 m/s 编码在 7 m/s 车下会削顶。
- **资产库**：**未使用** `game-assets` 中任何 GLB/字体/贴图；无 asset_ids。系统字体仅通过 `SystemFont` 引用，不打包分发。
- 新做：2.5D 俯视流体仿真 + 乒乓 SubViewport 调度、mover/vortex 打包、半分辨率 HDR-2D 雾体、GL 薄板 raymarch、尾流记忆、动态车头灯雾光、清晨高调雾港/车辆/机器人/地面/天空；T-015 的清薄/尾流/颜色/性能整改；T-001 的偶极动量源、Strouhal 涡街、curl 湍流、密度平流/连续性/扩散回填、4 个调试视图、物理探针与 before/after 媒体。
- 参考视频：只做机制研究，未入库任何帧/音频/素材。

## 11. 许可

- 代码、着色器、程序化几何/贴图：本项目原创（2026-12-01）。
- Godot 4.6：MIT。无第三方运行库。
- 参考视频与游戏画面：仅研究用途，不复制、不分发；详见 [`CREDITS.md`](../CREDITS.md)。
