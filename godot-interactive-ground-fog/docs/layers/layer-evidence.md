# 分层与速度驱散量化证据 · T-20261202-002

> 目标：雾体分近地/中层/上层三层；运动车辆驱散更强且随速度下降；密度剖面可辨核心/压缩/尾流/回填 4 区带（TECH §3.5）。
> 机器：Intel HD Graphics 6000 · OpenGL 4.1 Compatibility · 1280×720 · 垂直同步关 · Godot 4.6 stable。
> 2026-12-02 实测；共享 macOS 机器（loadavg≈4），数据随其它 worker 负载波动。

## 1. 结论

- **速度驱散成立**：车下保留率 **静止 0.393 / 2 m/s 0.344 / 5 m/s 0.269 / 8 m/s 0.181**（目标 35–45 / 25–35 / 10–20%）。
- **尾流/涡旋随速度单调**：2/5/8 m/s 尾流 **11 / 32 / 52 m**，活跃涡 **2 / 4 / 6**，均严格递增。
- **三层密度比 ≥2:1**：环境近地:上层 **4.07:1**，中层:上层 2.44:1；上层密度参数从 0.28→0.40 时上层均值 **1.43×**（可调）。
- **交互按层衰减**：5 m/s 车下相对保留率 近地 **0.270** < 中层 **0.591** < 上层 **0.864**。
- **4 个可测区带**：核心 **0.269** / 压缩 **1.175** / 尾流 **0.538** / 回填 **0.967** / 环境 **1.000**；回填区仍保留尾流年龄 0.047。
- **没有回归**：静态车保留环境密度 39%，2.5s 0.89× / 6.5s 1.19×；smoke 220 checks / 7 shaders；headless/GPU 600 帧 0 ERROR；`GROUND_FOG_VERIFY_OK`。
- **性能守住门禁**：中 **48.4 FPS / P95 30.3ms**（verify 39.1 / 31.4ms），高 **42.8 / 33.2ms**（verify 33.2 / 31.2ms），低 58.8 / 29.4ms。

## 2. 探针（`tools/probe_layers.gd`）

方法：两套独立 `FogSim`（有 mover / 无 mover 参考场）从同一 `t=0` 与 seed 同步推进；mover 半径 2.8m、强度 1.0，沿 +x 直线 5s。
- 车下保留率 = 车中心 `(test/ref)` 的 5×5 平均（静止工况 3s；移动工况 5s）。
- 尾流长度 = 车尾后方亏损 >10% 的连续距离（跨流向 ±2m 条带平均）。
- 三层密度：读回 layer RT（B=中层，A=上层）与主 RT（B=近地），在 12 个远离车辆路径的环境点平均；逐层交互保留率 = 车中心三层各自 `(test/ref)`。
- 区带：5 m/s 工况，核心取车下中心；压缩取车身两侧 0.96–1.85R 扫描峰值；尾流取 0.35×尾流长；回填取 1.05×尾流长；环境取侧向 15m。
- 上层可调性：`layer_top_density` 0.28→0.40 后重播种 30 帧，比较环境上层均值。

## 3. 原始输出（真实）

```text
LAYER_ZONE_DETAIL core=0.269 compress=1.175 wake=0.538 refill=0.967 ambient=1.000 refill_age=0.047
LAYER_RETENTION static=0.393 speed2=0.344 speed5=0.269 speed8=0.181
LAYER_WAKE speed=2.0 wake_len=11.0 vortices=2 keep=0.344
LAYER_WAKE speed=5.0 wake_len=32.0 vortices=4 keep=0.269
LAYER_WAKE speed=8.0 wake_len=52.0 vortices=6 keep=0.181
LAYER_RATIO near=0.547 mid=0.328 top=0.134 near_top=4.07 mid_top=2.44
LAYER_ADJUST top_default=0.134 top_high=0.192 gain=1.43x
LAYER_ATTEN near_keep=0.270 mid_keep=0.591 top_keep=0.864
LAYER_PROFILE core=0.269 compress=1.175 wake=0.538 refill=0.967 ambient=1.000
LAYER_WAKE_MONOTONIC=true VORTEX_MONOTONIC=true
GROUND_FOG_LAYER_PROBE_OK retention=0.39/0.34/0.18 wake=11/32/52 vortices=2/4/6 near_top=4.07 zones=4
```

## 4. 区带剖面

| 区带 | 取点 | test/ref | 判据 | 结果 |
| --- | --- | ---: | --- | --- |
| 核心 | 车下中心 | 0.269 | <0.45 | PASS |
| 压缩 | 0.96–1.85R 侧向峰值 | 1.175 | >1.03 | PASS |
| 尾流 | 0.35×尾流长 | 0.538 | <0.92 | PASS |
| 回填 | 1.05×尾流长 | 0.967 | > wake+0.10，<1.05 | PASS |
| 环境 | 侧向 15m | 1.000 | 0.95–1.05 | PASS |

> 回填点密度已恢复到参考的 96.7%，但仍保留 0.047 的尾流年龄（A 通道），因此与“完全环境”可区分。

## 5. 同机位视觉证据

- before：`docs/screenshots_layers_before/`（11 张：开敞 3/4/俯视/低机位、2/5/7 m/s 俯视、5 m/s 3/4/低机位、密度场、回填、面板）
- after：`docs/screenshots_layers_after/`（同脚本同机位 12 张，新增 `10_layers_topdown` 分层调试）
- 关键对比：
  - `04_wake2_topdown` / `05_wake5_topdown` / `06_wake7_topdown`：三档速度尾流长度/稀薄度依次增强。
  - `09_flow_density`：压缩环（车体外缘亮环）+ 核心暗槽 + 交替涡街。
  - `10_layers_topdown`：R=近地、G=中层、B=上层，三层噪声/漂移图案可辨。
  - `03_open_low` / `08_wake5_low`：低机位高调雾幕保留，尾流为软暗槽。
- 10s 演示：`docs/ground_fog_layers_10s.mp4`（0.96MB）/ `.gif`（5.6MB ≤8MB）
  - 0–2s 俯视 2.1 m/s；2–4s 俯视 5.0 m/s；4–6s 俯视 7.0 m/s；6–8s 低机位 5.0 m/s；8–10s 停车回填。

## 6. 回归与性能

```text
GROUND_FOG_SMOKE_OK checks=220 shaders=7
INTERACTION baseline=0.381 ambient=0.602 cleared=0.236 ratio_clear=0.39 recover2.5=0.89x recover6.5=1.19x
GROUND_FOG_INTERACTION_PROBE_OK
PHYSICS 2/5/8 m/s: wake=11/32/52 vortices=2/4/6 max_curl=0/3.68/4.41 recovery50=8.67/9.67/7.60 recovery90=8.67/21.20/15.20
GROUND_FOG_PHYSICS_PROBE_OK
GROUND_FOG_LAYER_PROBE_OK
PROBE 中 fps=48.4 p95=30.3ms · 高 42.8 / 33.2 · 低 58.8 / 29.4
GROUND_FOG_VERIFY_OK
```

> 高档从 32 步降到 28 步，以在新增层纹理采样后守住 P95 ≤33.3ms；中/高均满足 ≥30 FPS。

## 7. 风险 / 备注

- 分层在成片里偏软：三层的差异主要是噪声尺度/漂移/密度（近地:上层 4.07:1）与 ±4%/2.5% 的 tonal 分离；调试视图 7 才清晰。想更强需要更大的层密度差或更硬层界，会牺牲高调观感。
- 运动尾流 90% 回填 15.2–21.2s，比 T-001 更长（尾流下限/寿命/带长增加的代价）；曲线平滑单调，静态车回归不受影响。
- 分层的“交互按层衰减”在 layer RT 中测量；成片是体积积分结果，不能从单像素直接读出某层密度。
- 2.5D 雾仍是解析薄板，无对象级深度遮挡、无上升烟柱；参考视频帧 0 入库。
