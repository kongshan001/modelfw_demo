# 物理交互量化证据 · T-20261202-001

> 目标：把「目标清薄 + 尾流记忆」升级为动量驱动的 2.5D 雾场（TECH §3.4）。
> 机器：Intel HD Graphics 6000 · OpenGL 4.1 Compatibility · 1280×720 · 垂直同步关 · Godot 4.6 stable。
> 2026-12-02 实测；共享 macOS 机器（loadavg≈4），数据随其它 worker 负载波动。

## 1. 结论

- **动量驱动成立**：车/机器人用偶极势流目标注入动量，雾被排开/绕流，密度由平流 + 连续性 + 扩散回填 + 基准回弹恢复；不再每帧清薄。
- **涡街可见**：5 m/s 时同时存在 4 个带符号涡、4 个 |curl|>1.2 /s 的连通结构（俯视涡量视图可直接看到交替涡链）。
- **速度单调**：2/5/8 m/s 的尾流长度 **11 / 31 / 50 m**、最大涡量 **1.45 / 3.57 / 4.52 /s**，均单调递增。
- **转向不对称**：5 m/s + 0.8 rad/s 转弯，左右涡街强度和 4.78 / 8.66， asym **0.29**。
- **恢复平滑**：尾流 50% 回填 **5.5 / 8.1 / 6.4 s**；90% 回填 **10.8 / 18.5 / 12.7 s**。静态车（T-015 门禁）2.5s **0.89×**、6.5s **1.19×**。
- **观感保留**：远看仍是高调乳白雾幕；同机位尾流 ΔL* 从 **−2.8（before）** 到 **−4.2（after）**，处于参考 −3.6…−9.5 区间；车下保留环境密度 **40%**，不是黑洞。

## 2. 探针（`tools/probe_physics.gd`）

方法：两套独立 `FogSim`（有 mover / 无 mover 参考场）从同一 `t=0` 与 seed 同步推进；mover 半径 2.8m、强度 1.0，沿 +x 直线 5s；逐像素差即尾流亏损。尾流长度 = 车尾后方亏损 >10% 的连续距离（跨流向 ±2m 条带平均）；涡量结构 = 从 RG 解码速度场后统计 |curl|>1.2 /s、面积 ≥10 texel 的连通团；恢复 = 移除 mover 后尾部点相对同步参考场的亏损。

| 速度 | 尾流长度 | 街涡数 | curl 团 | max curl | 涡寿命 | 恢复 50% | 恢复 90% |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 2 m/s | **11.0 m** | 2 | 1 | 1.45 /s | 4.0 s | 5.53 s | 10.80 s |
| 5 m/s | **31.0 m** | 4 | 4 | 3.57 /s | 4.0 s | 8.13 s | 18.47 s |
| 8 m/s | **50.0 m** | 4 | 6 | 4.52 /s | 4.0 s | 6.40 s | 12.67 s |

转向（5 m/s / 0.8 rad/s，4s）：左涡强度和 4.78、右 8.66、**asym 0.29**。

原始输出：

```text
PHYSICS speed=2.0 wake_len=11.0 vortex_count=2 curl_blobs=1 max_curl=1.45 life=4.00 deficit0=0.44 recover50=5.53 recover10=10.80 end_x=-10.0
PHYSICS speed=5.0 wake_len=31.0 vortex_count=4 curl_blobs=4 max_curl=3.57 life=4.00 deficit0=0.45 recover50=8.13 recover10=18.47 end_x=5.0
PHYSICS speed=8.0 wake_len=50.0 vortex_count=4 curl_blobs=6 max_curl=4.52 life=4.00 deficit0=0.41 recover50=6.40 recover10=12.67 end_x=20.0
PHYSICS_TURN left=4.78 right=8.66 asym=0.29
PHYSICS_WAKE_MONOTONIC=true CURL_MONOTONIC=true
GROUND_FOG_PHYSICS_PROBE_OK speeds=3 wake=11.0/31.0/50.0 vortices=4 curl_blobs=4 max_curl=3.57 recovery=10.80/18.47/12.67 asym=0.29
```

## 3. 同机位视觉证据

- before：`docs/screenshots_physics_before/`（T-015 构建，8 张：3/4 开敞、俯视、低机位、3/4 尾流、俯视尾流、低机位尾流、密度场、6s 回填）
- after：`docs/screenshots_physics_after/`（同脚本同机位 8 张 + 速度/涡量/物理叠加 3 张 + 参数台 1 张）
- 10s 演示：`docs/ground_fog_physics_10s.mp4`（1.3MB）/ `docs/ground_fog_physics_10s.gif`（5.0MB）
  - 0–2s 3/4 低速 2.1 m/s；2–4s 俯视 7 m/s；4–6s 俯视涡量调试（交替涡街）；6–8s 低机位滑行；8–10s 停车回填。

同机位亮度量测（05_wake_topdown，sRGB→Lab L\*；尾流带 150–520×240–430，环境 900–1200×200–500）：

| | 尾流带 L* p50 | 环境 L* p50 | ΔL* |
| --- | ---: | ---: | ---: |
| before（T-015） | 59.1 | 61.9 | **−2.8** |
| after（T-001） | 57.5 | 61.8 | **−4.2** |

> 该量测只用于确认“尾流没有变成黑洞、也没有被抹平”，不是与参考视频的像素级对照。

## 4. 回归门禁

```text
GROUND_FOG_SMOKE_OK checks=162 shaders=6
INTERACTION baseline=0.377 ambient=0.595 cleared=0.237 ratio_clear=0.40 recover2.5=0.89x recover6.5=1.19x
GROUND_FOG_INTERACTION_PROBE_OK
GROUND_FOG_PHYSICS_PROBE_OK
```

- 静态车环境密度保留 40%（门禁 36–62%）；2.5s 0.89×（≥0.70）、6.5s 1.19×（≥0.85）。
- headless/GPU 600 帧 0 ERROR；`GROUND_FOG_VERIFY_OK` 见 `docs/verification.txt`。
- 性能：中 **43.4 FPS / P95 29.8ms / 168 dc / 7,706 prims**（verify 全量 41.8 / 30.6ms / 191 dc）；高 41.3 / 31.9ms（verify 38.0 / 32.9）；低 62.8 / 22.9ms（verify 60.3 / 24.5）；RT 640×360（中）/ 720×405（高）/ 480×270（低）。

## 5. 已知边界

- 涡街在正常成片里是软卷动；密度场/涡量场调试视图清晰。原因是 256² 仿真 + 640×360 体积积分 + 高光学厚度会平滑小尺度对比。继续加深涡核封顶会与 T-015 的高调乳白观感冲突。
- 运动尾流 90% 回填 10.8–18.5s 偏长（50% 5.5–8.1s）；静态车探针仍是 T-015 的 2.5s/6.5s 口径。
- 尾流长度会随 5s 行驶距离增长（2/5/8 m/s 分别 10/25/40m 轨迹）；本探针验证的是速度相关的亏损长度与涡量单调性，不是绝对物理标定。
- 参考视频无源码/参数；本实现是机制一致的原创可视化，不做参考帧入库。
