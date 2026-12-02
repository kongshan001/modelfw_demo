# 贴地交互雾 · Interactive Ground Fog

Godot 4.6 / GL Compatibility 的 **2.5D 平流雾** 技术复刻（T-012 首版，T-015 按美术复评整改为**清晨高调雾港**，T-001 升级为**动量驱动交互**，T-002 增加**三层雾 + 速度驱散**，T-003 增加**随机扰动 + 参考多帧分析**）：俯视 2D 密度/流速仿真（双 RT 乒乓、半拉格朗日回溯、风/梯度涡量/curl 湍流、**时变随机强迫 + 环境涡团**）驱动贴地高度雾；车辆/机器人以偶极势流动量源把雾排开、绕流，并按 Strouhal 频率脱落交替符号涡；**近地/中层/上层三层独立密度/噪声/流速/随机相位，交互按层衰减**；车下保留率随速度从 43% 降到 20%，边缘出现高于环境的压缩环，尾流更长更稀薄；尾流带叠加高频湍流，静止雾也有非周期的缓慢呼吸。密度由平流 + 扩散回填 + 基准回弹恢复，车体只保留固体排除边界（不再直接清薄）。全部场景/车辆/机器人/材质/着色器为程序化原创。

> 参考多帧量化：[`docs/random-perturbation/参考多帧分析.md`](docs/random-perturbation/参考多帧分析.md) · 扰动实现/证据：[`docs/random-perturbation/perturb-evidence.md`](docs/random-perturbation/perturb-evidence.md)

> 参考：B 站 BV1HJW36aEYT《40 秒看懂 Unity 贴地交互雾实现原理》（RepinSky），仅研究抽象机制；未复制视频代码/场景/素材。
> 原理与时间码： [`docs/原理拆解.md`](docs/原理拆解.md) · 技术细节： [`docs/TECH.md`](docs/TECH.md) · 迭代： [`docs/迭代记录.md`](docs/迭代记录.md) · 整改证据： [`docs/art-review/evidence-after.md`](docs/art-review/evidence-after.md)

## 效果展示

> **T-20261202-006 终审（2026-12-02）**：当前扰动版成片 **3.1/10，P0 未过**（雾/地明度未分离、25% 缩略图不可读、成片含调试视图）。以下媒体保留为**技术演示**；视觉重构 brief：[`docs/art-review/扰动版终审与重构brief.md`](docs/art-review/扰动版终审与重构brief.md)。

![3/4 高角度：随机扰动下的高调雾幕与缓慢呼吸](docs/screenshots_perturb_after/01_open_34.png)
![俯视 5 m/s：长尾流 + 交替涡街 + 随机密度团块](docs/screenshots_perturb_after/05_wake5_topdown.png)
![扰动场调试：随机强迫方向/强度 + 密度暗背景](docs/screenshots_perturb_after/10_perturb_field.png)

10 秒随机扰动演示（3/4 静止呼吸 → 俯视 5 m/s 尾流湍流 → 低机位 5 m/s → 俯视 7 m/s + 扰动场调试；最后一段为调试视图，不是成片）：

![10s 随机扰动演示](docs/ground_fog_perturb_10s.gif)

MP4：[`docs/ground_fog_perturb_10s.mp4`](docs/ground_fog_perturb_10s.mp4)（1280×720 / 30fps / 10s）
扰动 before/after 同机位（before 11 张 / after 13 张，含静止两帧差 / 三速 / 3/4 / 低机位 / 密度场 / 扰动场 / 时差 / 回填 / 面板）：[`docs/screenshots_perturb_before/`](docs/screenshots_perturb_before/) · [`docs/screenshots_perturb_after/`](docs/screenshots_perturb_after/)
T-002 分层媒体：[`docs/ground_fog_layers_10s.gif`](docs/ground_fog_layers_10s.gif) · [`.mp4`](docs/ground_fog_layers_10s.mp4)；T-001 物理媒体：[`docs/ground_fog_physics_10s.gif`](docs/ground_fog_physics_10s.gif) · [`.mp4`](docs/ground_fog_physics_10s.mp4)；T-015 美术整改媒体：[`docs/ground_fog_10s.gif`](docs/ground_fog_10s.gif) · [`docs/screenshots_before/`](docs/screenshots_before/)

## 量化指标（1280×720 真实 GPU）

T-002 物理/分层（历史基线；T-003 开启随机扰动后的回归值见下方）：

| 指标 | 实测 |
| --- | ---: |
| 车下保留（静止 / 2 / 5 / 8 m/s） | **39% / 34% / 27% / 18%**（目标 35–45 / 25–35 / 10–20%） |
| 尾流长度（2/5/8 m/s） | **11 / 32 / 52 m**（单调） |
| 活跃涡数（2/5/8 m/s） | **2 / 4 / 6**（严格递增） |
| 三层密度比（近地:中层:上层） | **1.00 : 0.70 : 0.28**（近地:上层 **4.07:1**） |
| 逐层交互保留（5 m/s 车下） | 近地 **0.27** < 中层 **0.59** < 上层 **0.86** |
| 密度区带（5 m/s） | 核心 **0.269** / 压缩 **1.175** / 尾流 **0.538** / 回填 **0.967** / 环境 **1.000** |
| 上层密度可调（0.28→0.40） | 上层均值 **1.43×** |
| 静态车保留 / 2.5s / 6.5s | **39% / 0.89× / 1.19×** |
| 运动尾流 50% / 90% 回填（2/5/8） | **8.7/9.7/7.6s · 8.7/21.2/15.2s** |
| 中档性能（两轮） | **42.2 / 38.9 FPS · P95 32.86 / 32.47ms** |
| 高档性能（两轮，688×387/24 步） | **40.7 / 39.7 FPS · P95 32.30 / 33.17ms** |

T-003 随机扰动（新增）：

| 指标 | 实测 |
| --- | ---: |
| 静止 10s 渲染带通 std（关 → 开，左右区） | **0.165/0.173% → 1.16/1.58%**（7.0–9.1×） |
| 静止 0.5s 两帧差（before → after） | **0.00409 → 0.00721**（+76%，p95 0.00784→0.01569） |
| 相关时间 / 自相关局部峰（开） | **0.67–0.73s / 0.10–0.32**（无周期峰） |
| 扰动探针 pixel_std / diff（开 vs 关） | **5.81% / 1.55% vs 3.17% / 0.94%** |
| 环境平均速度 / 尾流高频比 | **0.052 m/s / 2.33**（关 1.31） |
| T-003 车下保留（0.5s 均值） | **0.431 / 0.321 / 0.243 / 0.198**（静止/2/5/8 m/s） |
| T-003 三层密度 / 逐层保留 | **0.537/0.328/0.134**（4.02:1）/ **0.287/0.588/0.914** |
| T-003 区带（5 m/s） | 核心 **0.243** / 压缩 **1.254** / 尾流 **0.467** / 回填 **0.958** / 环境 **1.000** |
| 参考草地包络（15fps 带通） | std **4.1–9.4%**；相关 0.27–1.0s；空间 120–180px@1280 |

T-015 视觉指标（历史；`docs/screenshots/` 已按 T-002 同机位重出）：

| 指标 | 整改前（T-014） | 整改后 |
| --- | ---: | ---: |
| 02 场地 L* p05/p50/p95 | 14.4 / 41.8 / 71.7 | **56.3 / 62.6 / 68.0** |
| 02 场地 `<L*30` / `>L*70` | 38.7% / 7.7% | **0.0% / 1.1%** |
| 10 俯视开敞区 L* / 乳白覆盖 | 20.5–25.5 / 0.0% | **60.6 / 92.7%** |
| 08 纵剖面跨度 / 16px 最大步进 | 66.1 / −13.6 | **15.1 / +4.6** |
| 远段雾色 vs `#8A9A97` | `#94A3AB` ΔE7.3 | **`#8A9796` ΔE1.8 / H175.1°** |

T-001 物理交互（历史）：尾流 11/31/50m、街涡 4、max curl 3.57 /s、转向 asym 0.29、尾流 ΔL* −4.2、静态车 40% / 0.89× / 1.19×、中档 43.4 FPS / P95 29.8ms。

完整 P0 矩阵见 [`docs/art-review/evidence-after.md`](docs/art-review/evidence-after.md)；物理探针见 [`docs/physics/physics-evidence.md`](docs/physics/physics-evidence.md)；分层探针见 [`docs/layers/layer-evidence.md`](docs/layers/layer-evidence.md)。

## 玩法 / 操作

| 操作 | 作用 |
| --- | --- |
| `WASD` / 方向键 | 驾驶雾场作业车 |
| 鼠标左键拖拽 | 在地面上推/搅雾，留下短暂轨迹 |
| `C` | 切换 3/4 高角度（默认）/ 第三人称 / 贴地低机位 / 垂直俯视 |
| `空格` | 暂停/继续雾场仿真 |
| `R` | 重置雾场（回到基准噪声） |
| `H` | 隐藏/显示参数面板 |
| `1` / `2` / `3` | 低 / 中 / 高质量档 |
| `F1` | 成片 / 密度场 / 仅场景 / 仅雾体 / 速度场 / 涡量场 / 物理叠加 / 分层 / **扰动场 / 时差**（10 档） |

参数台可实时调（28 个滑杆）：雾高度、密度、消光、噪声尺度、细节量、交互半径、恢复速度、风强度、动量强度、涡街强度、涡街频率（St）、湍流、回填速度、速度驱散、压缩带、中层高度、顶层高度、中层密度、上层密度、分层交互、分层噪声、**扰动强度、扰动尺度、扰动频率、阵风强度、涡团注入、涡团寿命、分层扰动**、雾色、质量档、视图；另有「换种子」「扰动暂停」按钮。右上角显示 FPS / 帧时间 / draw calls / 仿真状态与活跃涡/扰动数。

## 运行

```bash
# 直接运行（1280×720，默认 3/4 机位）
godot --path godot-interactive-ground-fog --resolution 1280x720

# 无头验收（285 checks，末行 GROUND_FOG_SMOKE_OK）
godot --headless --path godot-interactive-ground-fog -s tools/smoke_ground_fog.gd

# 真实 GPU 交互读回（车下保留环境密度 39%；2.5s 0.89× / 6.5s 1.19×）
godot --path godot-interactive-ground-fog --resolution 1280x720 -s tools/probe_interaction.gd

# 物理探针（2/5/8 m/s 尾流/涡旋/回填；末行 GROUND_FOG_PHYSICS_PROBE_OK）
godot --path godot-interactive-ground-fog --resolution 1280x720 -s tools/probe_physics.gd

# 分层/驱散探针（三档保留率/三层密度比/4 区带；末行 GROUND_FOG_LAYER_PROBE_OK）
godot --path godot-interactive-ground-fog --resolution 1280x720 -s tools/probe_layers.gd

# 随机扰动探针（10s 时序/无周期/尾流/保留抽查；末行 GROUND_FOG_PERTURB_PROBE_OK）
godot --path godot-interactive-ground-fog --resolution 1280x720 -s tools/probe_perturb.gd

# 性能（1280×720，中/高/低/仅场景/密度场）
godot --path godot-interactive-ground-fog --resolution 1280x720 -s tools/probe_ground_fog.gd

# 截图 / 10s 视频（扰动 before/after 同机位 + 扰动演示）
FOG_SHOT_DIR=res://docs/screenshots_perturb_after godot --path godot-interactive-ground-fog --resolution 1280x720 -s tools/screenshot_perturb.gd
FOG_SHOT_DIR=res://docs/screenshots_layers_after godot --path godot-interactive-ground-fog --resolution 1280x720 -s tools/screenshot_layers.gd
godot --path godot-interactive-ground-fog --resolution 1280x720 -s tools/screenshot_ground_fog.gd
./godot-interactive-ground-fog/tools/build_media_perturb.sh   # 随机扰动演示 30fps → MP4 + GIF
./godot-interactive-ground-fog/tools/build_media_layers.sh    # 三速+分层演示 30fps → MP4 + GIF
./godot-interactive-ground-fog/tools/build_media_physics.sh   # T-001 物理演示
./godot-interactive-ground-fog/tools/build_media.sh           # T-015 旧媒体
./godot-interactive-ground-fog/tools/verify.sh                # 全量门禁
```

要求 Godot **4.6.x**（GL Compatibility）。项目无第三方运行库、无外部贴图/模型；HUD 用系统字体。

## 渲染管线（一句话）

`WorldViewport(3D)` + `FogSim A/B(256² HDR-2D 乒乓：RG=流速 ±4 m/s, B=近地密度, A=尾流卷吸年龄)` + `FogLayerSim A/B(256²：B=中层密度, A=上层密度；R/G=时差调试)` → `FogVolumeViewport(640×360；高档 **688×387**；HDR-2D raymarch，三层高度混合 + 体积级随机密度调制，输出散射+T)` → `全分辨率合成(scene×T + scatter)` → `HUD`。

- 仿真：半拉格朗日反向追溯 + 风/密度梯度涡量/curl 湍流 + **时变随机 curl/阵风/环境涡团** + 偶极势流动量源 + Strouhal 交替涡街 + 基准 FBM 回弹；密度经连续性/扩散/回填恢复，A 通道（0.18/s 衰减）做速度相关卷吸亏损（≤55%）。
- 分层：中/上层读取主仿真上一帧速度场（0.82×/0.55× 输运）各自演化；体积按高度权重混合（软过渡 ±0.45m + 噪声扰动），近地:上层默认 4.07:1；层纹理每 3 步采样一次。
- 体积：在 `y∈[0, 5.2m]` 薄板内沿视线步进，`layerDensity × heightProfile × detailNoise × volMod`，Beer–Lambert `exp(-σΔs)`；灯 glow 整条射线只算一次；稳定 4×4 Bayer 抗条带；体积级随机密度调制每像素一次。
- 交互：玩家 + 4 台机器人打包为 `u_movers[8]`；偶极动量源 + 固体排除封顶（静止保留 ~39%）+ **动态压力（2/5/8 m/s → 34/27/18%）** + 边缘压缩环 + 速度相关尾流带；涡街由 CPU 每 mover 独立相位调度；鼠标拖拽为径向/速度力 + 小量混合。
- 关键 GL 坑：非 HDR 的 2D SubViewport 是 RGB10_A2（alpha 仅 2 bit + 抖动）；**雾体 RT、主仿真乒乓 RT、层仿真乒乓 RT 都必须 `use_hdr_2d = true`**。另外本机 canvas pass 为 sRGB 直出，雾色 uniform 写显示色。详见 TECH §4.1/§9。

## 性能（Intel HD Graphics 6000 / 1280×720 / 垂直同步关）

| 质量档 | 平均 FPS（两轮） | P95（两轮） | 说明 |
| --- | ---: | ---: | --- |
| 中（默认） | **42.2 / 38.9** | **32.86 / 32.47 ms** | 640×360 / 24 步 / 60Hz 仿真；237/258 dc |
| 高 | **40.7 / 39.7** | **32.30 / 33.17 ms** | **688×387 / 24 步 / 细节 2**；出片档 |
| 低 | 60.3 / 57.9 | 23.05 / 23.49 ms | 480×270 / 12 步 / 30Hz / 湍流 0 |
| 仅场景 | 67.0 / 62.4 | 21.35 / 21.56 ms | 雾体 pass 关闭 |
| 密度场 | 66.2 / 60.9 | 19.81 / 21.63 ms | 俯视密度/速度调试 |

测试为共享 macOS 机器（同时有其它任务 worker）；两轮中/高均满足 720p ≥30 FPS 且 P95 ≤33.3ms（高最接近一次 33.17ms）。最新完整数字、RT/步数/DC 见 [`docs/TECH.md`](docs/TECH.md) §7。

## 已知限制

- 无严格对象级深度遮挡：GL Compatibility 不使用屏幕深度，雾是按解析 y 薄板合成；高光学厚度下远处/物体被统一洗淡（与参考同语言），低机位仍有轻微横向明暗层（跨度 15.1、无 `<L*30`）。
- 2.5D 无法做向上翻腾的烟柱（参考视频也明确说明）；三层是高度带混合，不是真 3D 分层。
- 成片里的三层差异偏软：主要靠噪声尺度/漂移/密度比（近地:上层 4.07:1）+ ±4%/2.5% tonal；「分层」调试视图（F1 第 8 档）才清晰。加大层密度差/硬层界会牺牲高调观感。
- 随机扰动的成片亮度方差低于参考：渲染 10s 带通 std 1.2–1.6% vs 参考 4–9%；高调乳白雾的光学厚度压缩是主因（密度场 std 5.8%）。继续加大体积扰动会出现明暗斑块，牺牲 T-015 观感。
- 2 m/s 尾流从 11m 降到 2m（随机环境场填充浅尾流）；5/8 m/s 仍 32/52m 且单调。T-002 列举的车下保留/三层/4 区带未回归。
- T-002 探针改为 0.5s 8 次均值（时变环境）；体积级大尺度调制是 2.5D 近似（薄板中点采样），低机位下更像缓慢起伏的幕。
- 涡街/压缩环在正常成片里是软卷动（256² + 640×360 体积积分平滑小尺度），密度场/涡量场调试视图清晰。运动尾流 90% 回填 15.2–21.2s（50% 7.6–9.7s），静态车探针仍 2.5s 0.89×/6.5s 1.19×；这是更强尾流保持的代价。
- 高档从 32 步降到 28 步，以在加入层纹理采样后守住 P95；换更快 GPU 可恢复。
- 本机 GL Compatibility 直接光贡献≈0（ambient-only）；高调化靠环境光/反照率。换渲染器/机器需复测。
- 参考视频为 Unity URP 且无源码，管线由烧录字幕/画面推断，不做逐像素复刻。
- 动量/涡街基于 256² 网格与 4 m/s 速度编码；车辆速度上限提高时需同步调 VMAX 或滑移。

## 文档与证据

- 原理/时间码/映射：[`docs/原理拆解.md`](docs/原理拆解.md)
- 技术/性能/坑：[`docs/TECH.md`](docs/TECH.md)（§3.4 物理交互模型 / §3.5 三层雾与速度驱散 / §3.6 随机扰动）
- 参考多帧量化：[`docs/random-perturbation/参考多帧分析.md`](docs/random-perturbation/参考多帧分析.md) · 扰动实现/证据：[`docs/random-perturbation/perturb-evidence.md`](docs/random-perturbation/perturb-evidence.md)
- 迭代记录：[`docs/迭代记录.md`](docs/迭代记录.md)（§11 T-001 / §12 T-002 / §13 T-003）
- 物理量化/探针：[`docs/physics/physics-evidence.md`](docs/physics/physics-evidence.md)
- 分层量化/探针：[`docs/layers/layer-evidence.md`](docs/layers/layer-evidence.md)
- 整改证据/P0 表：[`docs/art-review/evidence-after.md`](docs/art-review/evidence-after.md) · [原始 JSON](docs/art-review/evidence-after.json)
- 原始验收输出：[`docs/verification.txt`](docs/verification.txt)
- 许可/来源：[`CREDITS.md`](CREDITS.md)

## 许可

代码、场景、车辆、机器人、着色器与程序化材质为原创；Godot 4.6 为 MIT。参考视频及其游戏内容仅用于研究，本项目不包含/不再分发其任何素材。详见 [`CREDITS.md`](CREDITS.md)。
