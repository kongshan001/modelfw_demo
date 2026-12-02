# 贴地交互雾 · Interactive Ground Fog

Godot 4.6 / GL Compatibility 的 **2.5D 平流雾** 技术复刻（T-012 首版，T-015 按美术复评整改为**清晨高调雾港**，T-001 升级为**动量驱动交互**）：俯视 2D 密度/流速仿真（双 RT 乒乓、半拉格朗日回溯、风/梯度涡量/curl 湍流）驱动一层贴地高度雾；车辆/机器人以偶极势流动量源把雾排开、绕流，并按 Strouhal 频率脱落交替符号涡，形成卷动尾流；密度由平流 + 扩散回填 + 基准回弹恢复，车体只保留固体排除边界（不再直接清薄）。全部场景/车辆/机器人/材质/着色器为程序化原创。

> 参考：B 站 BV1HJW36aEYT《40 秒看懂 Unity 贴地交互雾实现原理》（RepinSky），仅研究抽象机制；未复制视频代码/场景/素材。
> 原理与时间码： [`docs/原理拆解.md`](docs/原理拆解.md) · 技术细节： [`docs/TECH.md`](docs/TECH.md) · 迭代： [`docs/迭代记录.md`](docs/迭代记录.md) · 整改证据： [`docs/art-review/evidence-after.md`](docs/art-review/evidence-after.md)

## 效果展示

![俯视：车后尾流与交替涡街](docs/screenshots_physics_after/05_wake_topdown.png)
![3/4 高角度：动量绕流后的软尾流](docs/screenshots_physics_after/04_wake_34.png)
![涡量调试视图：反号涡链（≥4 个结构）](docs/screenshots_physics_after/07c_vorticity.png)

10 秒物理演示（3/4 低速 2.1 m/s → 俯视全速 7 m/s → 涡量调试 → 低机位滑行 → 停车回填）：

![10s 物理演示](docs/ground_fog_physics_10s.gif)

MP4：[`docs/ground_fog_physics_10s.mp4`](docs/ground_fog_physics_10s.mp4)（1280×720 / 30fps / 10s）
物理 before/after 同机位（各 8 张，3/4 / 俯视 / 低机位 / 尾流 / 回填 / 密度场）：[`docs/screenshots_physics_before/`](docs/screenshots_physics_before/) · [`docs/screenshots_physics_after/`](docs/screenshots_physics_after/)
T-015 美术整改媒体保留：[`docs/ground_fog_10s.gif`](docs/ground_fog_10s.gif) · [`docs/screenshots_before/`](docs/screenshots_before/)（T-015 之前的旧对照）

## 视觉指标（T-015，1280×720 实测；历史数据——`docs/screenshots/` 已在 T-001 按同机位重出）

| 指标 | 整改前（T-014） | 整改后 |
| --- | ---: | ---: |
| 02 场地 L* p05/p50/p95 | 14.4 / 41.8 / 71.7 | **56.3 / 62.6 / 68.0** |
| 02 场地 `<L*30` / `>L*70` | 38.7% / 7.7% | **0.0% / 1.1%** |
| 10 俯视开敞区 L* / 乳白覆盖 | 20.5–25.5 / 0.0% | **60.6 / 92.7%** |
| 08 纵剖面跨度 / 16px 最大步进 | 66.1 / −13.6 | **15.1 / +4.6** |
| 远段雾色 vs `#8A9A97` | `#94A3AB` ΔE7.3 | **`#8A9796` ΔE1.8 / H175.1°** |
| 车下保留密度 / 尾流 ΔL* | 2% / −11…−21 | **47% / −3.9** |

T-001 物理交互（2/5/8 m/s 三档；真实 GPU 探针，双仿真同步参考场）：

| 指标 | 实测 |
| --- | ---: |
| 尾流长度（2/5/8 m/s） | **11 / 31 / 50 m** |
| 街涡数 / curl 团（5 m/s） | **4 / 4**（涡量视图可见 ≥3） |
| 最大涡量（2/5/8 m/s） | **1.45 / 3.57 / 4.52 /s** |
| 转向不对称（5 m/s, 0.8 rad/s） | **0.29** |
| 同机位尾流 ΔL*（05 俯视） | **−4.2**（before −2.8；参考 −3.6…−9.5） |
| 车下保留 / 2.5s / 6.5s | **40% / 0.89× / 1.19×** |
| 尾流 50% / 90% 回填（2/5/8） | **5.5/8.1/6.4s · 10.8/18.5/12.7s** |
| 中档性能 | **43.4 FPS / P95 29.8ms / 168 dc** |

完整 P0 矩阵与原始数据见 [`docs/art-review/evidence-after.md`](docs/art-review/evidence-after.md)；物理探针方法与原始输出见 [`docs/physics/physics-evidence.md`](docs/physics/physics-evidence.md)。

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
| `F1` | 成片 / 密度场 / 仅场景 / 仅雾体 / 速度场 / 涡量场 / 物理叠加（7 档） |

参数台可实时调：雾高度、密度、消光、噪声尺度、细节量、交互半径、恢复速度、风强度、动量强度、涡街强度、涡街频率（St）、湍流、回填速度、雾色、质量档、视图；右上角显示 FPS / 帧时间 / draw calls / 仿真状态与活跃涡数。

## 运行

```bash
# 直接运行（1280×720，默认 3/4 机位）
godot --path godot-interactive-ground-fog --resolution 1280x720

# 无头验收（127 checks，末行 GROUND_FOG_SMOKE_OK）
godot --headless --path godot-interactive-ground-fog -s tools/smoke_ground_fog.gd

# 真实 GPU 交互读回（车下保留环境密度 40%；2.5s 0.89× / 6.5s 1.19×）
godot --path godot-interactive-ground-fog --resolution 1280x720 -s tools/probe_interaction.gd

# 物理探针（2/5/8 m/s 尾流长度/涡量/寿命/回填；末行 GROUND_FOG_PHYSICS_PROBE_OK）
godot --path godot-interactive-ground-fog --resolution 1280x720 -s tools/probe_physics.gd

# 性能（1280×720，中/高/低/仅场景/密度场）
godot --path godot-interactive-ground-fog --resolution 1280x720 -s tools/probe_ground_fog.gd

# 截图 / 10s 视频（物理 before/after 同机位 + 物理演示）
FOG_SHOT_DIR=res://docs/screenshots_physics_after godot --path godot-interactive-ground-fog --resolution 1280x720 -s tools/screenshot_physics.gd
godot --path godot-interactive-ground-fog --resolution 1280x720 -s tools/screenshot_ground_fog.gd
./godot-interactive-ground-fog/tools/build_media_physics.sh   # 物理演示 30fps → MP4 + GIF
./godot-interactive-ground-fog/tools/build_media.sh           # T-015 旧媒体
./godot-interactive-ground-fog/tools/verify.sh                # 全量门禁
```

要求 Godot **4.6.x**（GL Compatibility）。项目无第三方运行库、无外部贴图/模型；HUD 用系统字体。

## 渲染管线（一句话）

`WorldViewport(3D)` + `FogSim A/B(256² HDR-2D 乒乓：RG=流速 ±4 m/s, B=密度, A=尾流卷吸年龄)` → `FogVolumeViewport(640×360；高档 720×405；HDR-2D raymarch，输出散射+T)` → `全分辨率合成(scene×T + scatter)` → `HUD`。

- 仿真：半拉格朗日反向追溯 + 风/密度梯度涡量/curl 湍流 + 偶极势流动量源 + Strouhal 交替涡街 + 基准 FBM 回弹；密度经连续性/扩散/回填恢复，A 通道（0.18/s 衰减）只做轻微卷吸亏损。
- 体积：在 `y∈[0, 5.2m]` 薄板内沿视线步进，`density × heightProfile × detailNoise`，Beer–Lambert `exp(-σΔs)`；灯 glow 整条射线只算一次；稳定 4×4 Bayer 抗条带。
- 交互：玩家 + 4 台机器人打包为 `u_movers[8]`；偶极动量源 + 固体排除封顶（车下保留 ~40%）+ 速度相关尾流带；涡街由 CPU 每 mover 独立相位调度；鼠标拖拽为径向/速度力 + 小量混合。
- 关键 GL 坑：非 HDR 的 2D SubViewport 是 RGB10_A2（alpha 仅 2 bit + 抖动）；**雾体 RT 与仿真乒乓 RT 都必须 `use_hdr_2d = true`**。另外本机 canvas pass 为 sRGB 直出，雾色 uniform 写显示色。详见 TECH §4.1/§9。

## 性能（Intel HD Graphics 6000 / 1280×720 / 垂直同步关）

| 质量档 | 平均 FPS | P95 | 说明 |
| --- | ---: | ---: | --- |
| 中（默认） | **43.4**（verify 41.8） | **29.8 ms**（verify 30.6） | 640×360 / 24 步 / 60Hz 仿真；168 dc |
| 高 | **41.3**（verify 38.0） | **31.9 ms**（verify 32.9） | 720×405 / 32 步 / 细节 2；出片档 |
| 低 | **62.8**（verify 60.3） | **22.9 ms**（verify 24.5） | 480×270 / 12 步 / 30Hz / 湍流 0 |
| 仅场景 | 69.7（verify 64.7） | 20.8 ms（21.6） | 雾体 pass 关闭 |
| 密度场 | 70.3（verify 65.5） | 21.8 ms（20.2） | 俯视密度/速度调试 |

测试为共享 macOS 机器（同时有其它任务 worker），loadavg≈4；最新完整数字、RT/步数/DC 与 verify 全量负载见 [`docs/TECH.md`](docs/TECH.md) §7。中档 ≥30 FPS 且 P95 ≤33.3ms。

## 已知限制

- 无严格对象级深度遮挡：GL Compatibility 不使用屏幕深度，雾是按解析 y 薄板合成；高光学厚度下远处/物体被统一洗淡（与参考同语言），低机位仍有轻微横向明暗层（跨度 15.1、无 `<L*30`）。
- 2.5D 无法做向上翻腾的烟柱（参考视频也明确说明）。
- 涡街在正常成片里是软卷动（256² + 640×360 体积积分平滑小尺度），密度场/涡量场调试视图清晰；同机位尾流 ΔL* −4.2（before −2.8），处于参考 −3.6…−9.5 区间。运动尾流 90% 回填 10.8–18.5s（50% 5.5–8.1s），静态车探针 2.5s 0.89×/6.5s 1.19×。
- 本机 GL Compatibility 直接光贡献≈0（ambient-only）；高调化靠环境光/反照率。换渲染器/机器需复测。
- 参考视频为 Unity URP 且无源码，管线由烧录字幕/画面推断，不做逐像素复刻。
- 动量/涡街基于 256² 网格与 4 m/s 速度编码；车辆速度上限提高时需同步调 VMAX 或滑移。

## 文档与证据

- 原理/时间码/映射：[`docs/原理拆解.md`](docs/原理拆解.md)
- 技术/性能/坑：[`docs/TECH.md`](docs/TECH.md)（§3.4 物理交互模型）
- 迭代记录：[`docs/迭代记录.md`](docs/迭代记录.md)（§11 T-001）
- 物理量化/探针：[`docs/physics/physics-evidence.md`](docs/physics/physics-evidence.md)
- 整改证据/P0 表：[`docs/art-review/evidence-after.md`](docs/art-review/evidence-after.md) · [原始 JSON](docs/art-review/evidence-after.json)
- 原始验收输出：[`docs/verification.txt`](docs/verification.txt)
- 许可/来源：[`CREDITS.md`](CREDITS.md)

## 许可

代码、场景、车辆、机器人、着色器与程序化材质为原创；Godot 4.6 为 MIT。参考视频及其游戏内容仅用于研究，本项目不包含/不再分发其任何素材。详见 [`CREDITS.md`](CREDITS.md)。
