# 随机扰动 · 实现与验收证据（T-20261202-003）

> 线程：T-20261201-012 → T-20261202-002 → **T-20261202-003**
> 引擎：Godot 4.6 / GL Compatibility / 1280×720 / Intel HD Graphics 6000
> 参考多帧包络见 [`参考多帧分析.md`](参考多帧分析.md)；参考帧 0 入库。

## 0. 结论

- **完成**：`GROUND_FOG_PERTURB_PROBE_OK`、`GROUND_FOG_LAYER_PROBE_OK`、`GROUND_FOG_PHYSICS_PROBE_OK`、`GROUND_FOG_INTERACTION_PROBE_OK`、`GROUND_FOG_SMOKE_OK`（285 checks / 7 shaders）；headless/GPU 600 帧 0 ERROR。
- 静止 10s 渲染（同机位、同管线与参考对比）：带通相对标准差 **1.16–1.58%**，是关扰动（0.165–0.173%）的 **7.0–9.1 倍**；帧差 0.0175–0.0221 /s；相关时间 **0.67–0.73 s**；自相关局部峰 **0.10–0.32**（无周期峰）。
- T-002 列举指标在扰动开启下仍在门禁内：车下保留 **0.431 / 0.321 / 0.243 / 0.198**（静止/2/5/8 m/s）；三层 **0.537 / 0.328 / 0.134**（近地:上层 4.02:1）；4 区带 **核心 0.243 / 压缩 1.254 / 尾流 0.467 / 回填 0.958 / 环境 1.000**。
- 性能：中 **42.2 FPS / P95 32.86ms**、高 **40.7 / 32.30ms**（第二轮 38.9 / 32.47、高 39.7 / 33.17），均满足 720p ≥30 FPS / P95 ≤33.3ms；共享负载波动见 §7。

## 1. 机制（与参考包络的对应）

### 1.1 三层随机强迫

| 层 | 机制 | 参数/量级 |
| --- | --- | --- |
| 2D 近地仿真 | 时变域扭曲 curl 噪声（2 层 fbm2，多不可约频率） | `perturb_force`：curl × `u_perturb×1.30`；`flow=(0.22,-0.16)*freq`，warp `(0.08,-0.06)` |
| 2D 近地仿真 | 空间相干阵风：大尺度方向场 + 慢包络 + hash 定时脉冲 | `gdir×(u_gust×genv×1.90)`；脉冲率 0.35 Hz；包络 `smoothstep(0.32,0.86,fbm2)` |
| 2D 近地仿真 | 随机密度调制（基准场，零均值） | `base×(1 + 0.22·dsrc)`，dsrc 去均值后 ±0.8 |
| 2D 近地仿真 | 密度微闪（两个低频 vnoise） | ±3.0% / ±1.5% |
| 2D 近地仿真 | 环境随机涡团 | 默认 0.55 /s、寿命 3.5s（0.7–1.3×）、半径 1.4–3.6m、强度 0.9–2.6、上限 4；随机位置/符号 |
| 2D 近地仿真 | 车后尾流湍流 | `wake_turb` 带内叠加高频 curl ×1.50 + 密度细碎起伏 ±14% |
| 中/上层仿真 | 逐层独立相位/尺度/幅度 | `perturb_vel` 中层 1.10×、上层 0.80×（×`layer_perturb`）；密度调制 0.16/0.13 |
| 体积 pass | 时变细节域漂移 + 密度微闪 | 每像素 sin/cos 相位 + 漂移；近地 `0.32`、上层 `0.20` × `(dn-0.5)` |
| 体积 pass | 大尺度体积密度调制 | ~13m 团块，每像素一次：`1 + 0.30·(vnoise-0.5)·2`，中/上层幅度 ×0.6 |

**耦合**：所有密度扰动都进入同一 2D 密度场，随半拉格朗日平流、连续性修正、扩散回填、基准回弹演化；环境涡团的切向力进入速度场，其直接密度核只保留 15%（用打包负半径标记），避免改变 T-002 车下保留率。体积级大尺度调制与近地密度场同世界坐标，随相机/世界坐标稳定。

**非周期**：时间相位来自多个不可约频率（0.22/0.16、0.08/0.06、1.20/0.95 等）+ hash 定时阵风脉冲；没有固定循环；种子改变后相位整体偏移。

### 1.2 逐层独立

- 中层扰动速度 1.10×、上层 0.80×；层密度调制 0.16/0.13，独立种子偏移（+11.0 / +37.0）。
- 体积层纹理每 3 步采样一次（沿用 T-002），层间权重/幅度不同；扰动场调试视图可看三层差异。

## 2. 参数台（21 → 28 滑杆）

| 参数 | 范围 | 默认 | 说明 |
| --- | --- | ---: | --- |
| 扰动强度 `perturb` | 0–2.0 | **1.0** | 0 时关闭所有新增随机项（基准场/涡团/体积细节） |
| 扰动尺度 `perturb_scale` | 0.4–2.5 | **1.0** | 空间尺度倍率 |
| 扰动频率 `perturb_freq` | 0–2.0 | **1.0** | 时间频率倍率 |
| 阵风强度 `gust` | 0–2.0 | **1.0** | 空间相干阵风 |
| 涡团注入 `inject_rate` | 0–1.5 /s | **0.55** | 环境随机涡团注入率 |
| 涡团寿命 `inject_life` | 1–8 s | **3.5** | 随机涡团寿命（乘 0.7–1.3 随机） |
| 分层扰动 `layer_perturb` | 0–1.5 | **1.0** | 中/上层扰动权重 |
| 随机种子 | 按钮「换种子」 | **20261202** | 重新播种环境涡团 + shader 相位 |
| 扰动暂停 | 按钮「扰动暂停/继续」 | 运行 | 冻结扰动时钟与注入（不影响已有雾场平流） |

- HUD 28 个滑杆放入纵向 `ScrollContainer`（646px 面板）；右上角保留 FPS/ms/DC，并新增「涡 N / 扰动 M」。
- 视图扩到 10 档：新增 **8 扰动场**（强迫方向/强度 + 密度暗背景）与 **9 时差**（近地密度 EMA + 时间差分，红=增厚、蓝=变薄）。

## 3. 硬门禁输出（真实运行）

### 3.1 随机扰动探针

```text
PERTURB_STATIC on std=0.02391 pixel_std=0.05808 diff=0.01553 ac=0.443 ac_local=0.000 flow=0.0519 spawned=6
PERTURB_STATIC off std=0.02730 pixel_std=0.03165 diff=0.00938 ac=0.699 ac_local=0.000 flow=0.0864
PERTURB_WAKE ratio=2.33 wake_len=23.0 keep=0.296
PERTURB_RETENTION static=0.404 speed8=0.198
GROUND_FOG_PERTURB_PROBE_OK pixel_std=0.0581 (off 0.0316) diff=0.0155 ac_local=0.00 flow=0.052 wake=2.33 retained=0.40/0.20
```

- `pixel_std`：256² 内区逐像素 10s 时序相对 std；开扰动 5.81%，关 3.17%（1.83×）。
- `diff`：逐像素帧差（15fps 归一化）；开 1.55%，关 0.94%（1.66×）。
- `ac_local`：1–4s 内自相关**局部峰**最大值；开 0.00（无周期峰）。
- `flow`：环境 12 点平均速度 0.052 m/s（>0.02 门禁）。
- `wake`：5 m/s 尾流带高频空间能量（按局部均值归一化）/ 环境带 = **2.33**（关扰动 1.31；门禁 ≥1.60）。
- `retained`：静止 / 8 m/s 车下保留率 **0.404 / 0.198**（门禁 0.35–0.45 / 0.10–0.20）。

### 3.2 T-002 回归（三档保留、三层、4 区带）

```text
LAYER_RETENTION static=0.431 speed2=0.321 speed5=0.243 speed8=0.198
LAYER_WAKE speed=2.0 wake_len=2.0 vortices=2 keep=0.321
LAYER_WAKE speed=5.0 wake_len=32.0 vortices=4 keep=0.243
LAYER_WAKE speed=8.0 wake_len=52.0 vortices=6 keep=0.198
LAYER_RATIO near=0.537 mid=0.328 top=0.134 near_top=4.02 mid_top=2.45
LAYER_ADJUST top_default=0.132 top_high=0.192 gain=1.45x
LAYER_ATTEN near_keep=0.287 mid_keep=0.588 top_keep=0.914
LAYER_PROFILE core=0.243 compress=1.254 wake=0.467 refill=0.958 ambient=1.000
GROUND_FOG_LAYER_PROBE_OK retention=0.43/0.32/0.20 wake=2/32/52 vortices=2/4/6 near_top=4.02 zones=4
```

- **测量口径调整**：环境场现在时变，单帧比值有噪声；`probe_layers.gd` 在保持原目标范围不变的前提下，改为 mover 位置/速度保持 0.5s、8 次采样的均值。旧版静态场下单帧值见 T-002（0.393/0.344/0.269/0.181）；本轮均值 0.431/0.321/0.243/0.198，全部落在门禁内。
- 2 m/s 尾流长度从 11m 降到 2m（5/8 m/s 仍为 32/52m，单调门禁通过）。这是环境随机扰动填充浅尾流的代价，见 §8。

### 3.3 物理/交互回归

```text
PHYSICS speed=2.0 wake_len=3.0 vortex_count=2 curl_blobs=0 max_curl=0.00 recover50=9.00 recover10=9.00
PHYSICS speed=5.0 wake_len=32.0 vortex_count=4 curl_blobs=4 max_curl=3.74 recover50=8.93 recover10=15.60
PHYSICS speed=8.0 wake_len=52.0 vortex_count=6 curl_blobs=9 max_curl=4.63 recover50=7.93 recover10=15.07
PHYSICS_TURN left=4.78 right=8.66 asym=0.29
GROUND_FOG_PHYSICS_PROBE_OK speeds=3 wake=3.0/32.0/52.0 vortices=4 curl_blobs=4 max_curl=3.74 recovery=9.00/15.60/15.07 asym=0.29

INTERACTION baseline=0.378 ambient=0.493 cleared=0.238 ratio_clear=0.48 (temporal 0.63) recover2.5=0.315 (0.83x) recover6.5=0.407 (1.08x)
STIR pre=0.662 stirred=0.530 recovered=0.534
GROUND_FOG_INTERACTION_PROBE_OK cleared=0.238 keep=0.48 recover2.5=0.83 recover6.5=1.08 stir=0.530
```

### 3.4 渲染域静止 10s（同口径参考对比）

| 区 | 状态 | 相对带通 std | 帧差 /s | 相关时间 | 自相关局部峰 | PSD 峰 |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 左区 | 关扰动 | 0.165% | 0.0063 | 1.27 s | 0.43 | 0.20 Hz |
| 左区 | **开扰动** | **1.16%** | **0.0175** | **0.67 s** | **0.32** | **0.40 Hz** |
| 右区 | 关扰动 | 0.173% | 0.0064 | 0.87 s | 0.26 | 0.20 Hz |
| 右区 | **开扰动** | **1.58%** | **0.0221** | **0.73 s** | **0.10** | **0.30 Hz** |

- 同机位 0.5 s 两帧差（静态俯视，HUD 关）：**before 0.00409 → after 0.00721（+76%）**；p95 0.00784 → 0.01569。
- 参考草地 4.1–9.4%（中位 8.1%）。新版绝对值 1.2–1.6% 较低，原因是 T-015 高调乳白雾的光学厚度压缩（密度 std 5.8%，与参考亮度 std 同量级）。见 [`参考多帧分析.md`](参考多帧分析.md) §2.2。

## 4. 视觉证据

- before：`docs/screenshots_perturb_before/` **11 张**（旧 T-002 构建，同脚本同机位）。
- after：`docs/screenshots_perturb_after/` **13 张**（新构建，含 `10_perturb_field`、`11_time_diff`）。
- 同机位对数：01–09、12、13 共 **11 对**；02/03 是静止俯视相隔 0.5s 的两帧。
- 10s 演示：`docs/ground_fog_perturb_10s.mp4`（1.1MB）/ `.gif`（4.3MB ≤8MB）：
  0–2.5s 3/4 静止呼吸 → 2.5–5s 俯视 5 m/s 尾流湍流 → 5–7.5s 低机位 5 m/s → 7.5–10s 俯视 7 m/s + 扰动场调试。
- 调试视图：`10_perturb_field`（强迫方向/强度 + 密度背景）、`11_time_diff`（红=增厚、蓝=变薄，EMA 背景）；`09_flow_density` 仍用于密度/速度场。

## 5. 性能（1280×720，垂直同步关，Intel HD Graphics 6000）

| 配置 | 平均 FPS | P95 帧时间 | DC |
| --- | ---: | ---: | ---: |
| 中（640×360 / 24 步 / 仿真 60Hz） | **42.2 / 38.9** | **32.86 / 32.47 ms** | 237 / 258 |
| 高（**688×387** / 24 步 / 细节 2） | **40.7 / 39.7** | **32.30 / 33.17 ms** | 254 / 247 |
| 低（480×270 / 12 步 / 30Hz） | 60.3 / 57.9 | 23.05 / 23.49 ms | 252 / 260 |

- 两轮均满足 720p ≥30 FPS / P95 ≤33.3ms；共享 macOS 负载下 P95 有 ±1–2ms 波动（见 T-002 同样的 33.2↔31.2）。
- 为守住 P95：高质量的雾体 RT 从 T-002 的 720×405 降到 **688×387**，步数 28→**24**；细节层数仍为 2。中/低档不变。
- DC 从 T-002 的 ~230 增至 237–258（7 个新滑杆 + 种子/暂停按钮 + 滚动容器 + 新调试分支）。

## 6. 复现

```bash
cd godot-interactive-ground-fog

# 随机扰动探针（10s 时序/无周期/尾流/T-002 抽查）
godot --path . --resolution 1280x720 -s tools/probe_perturb.gd

# T-002 回归（0.5s 均值口径）
godot --path . --resolution 1280x720 -s tools/probe_layers.gd
godot --path . --resolution 1280x720 -s tools/probe_physics.gd
godot --path . --resolution 1280x720 -s tools/probe_interaction.gd

# 截图 + 媒体
FOG_SHOT_DIR=res://docs/screenshots_perturb_after godot --path . --resolution 1280x720 -s tools/screenshot_perturb.gd
./tools/build_media_perturb.sh

# 全量
./tools/verify.sh
```

## 7. 复用 / 新做

- **tech_refs**：`GT-R05`（两段式 Viewport / GL 深度限制）、`GT-R02`（value-noise/hash、调试视图思路）、`GT-T01`（验收门禁/README 媒体/任务交付流程）。代码/着色器为本次新写，未复制参考实现。
- **asset_ids=无**：全部程序化原创；参考帧 0 入库。
- **新做**：时变域扭曲 curl 强迫、空间相干阵风与 hash 脉冲、环境随机涡团（负半径编码/直接密度核 15%）、近地/中上层独立扰动、尾流高频湍流 + 密度细碎起伏、体积级大尺度密度调制 + 时变细节、扰动调试/时差视图、种子/暂停、0.5s 均值回归口径、`probe_perturb` 与 before/after 媒体。

## 8. 已知风险 / 未达成

1. **成片亮度方差仍低于参考**：参考 4–9%，新版 1.2–1.6%（渲染域）；高调乳白雾的光学厚度压缩是主因。密度场 std 5.8% 与参考亮度 std 同量级，但本项目的“高调观感”优先；进一步加大体积扰动会让雾出现明显明暗斑块，牺牲 T-015 的乳白幕。
2. **2 m/s 尾流长度 11 → 2m**：随机环境场填充浅尾流；5/8 m/s 仍 32/52m 且单调。T-002 列举的车下保留/三层/4 区带未回归。
3. **T-002 探针口径调整**：单帧比值在时变环境下噪声大，改为 0.5s 8 次均值（目标范围不变）；旧版数值仍以 T-002 单帧记录为准，二者均列出。
4. **体积大尺度调制是 2.5D 近似**：每像素在薄板中点采样一次，低机位下可能看起来像一层缓慢起伏的幕，而不是真正的 3D 团块。
5. **高质量档 RT/步数下调**：688×387 / 24 步（原 720×405 / 28）；换更快 GPU 可恢复。
6. **参考下载**：本次只取到 720p（1080P 需登录）；B 站直连 yt-dlp 被 TLS 拦截，使用 playurl API + curl 续传。
7. 未手动 commit/push；交 git_publisher 按 `commit_paths` 提交（项目 + `docs/task-plans/game-demos.md`）。
