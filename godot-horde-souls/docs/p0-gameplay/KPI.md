# P0 玩法整改 · KPI 与证据（T-20261201-004）

> 角色：Game Engineer worker · 2026-12-01 · 父线程 T-20261130-014（复刻「割草 + 类魂」）
> 依据：`docs/play-compare/玩法对比分析.md` P0-A/P0-C、`docs/art-compare/美术整改brief.md` P0-2/P0-3/P0-5 的相机/可读性前提。
> 范围：只改玩法/相机/密度/可读性脚本与工具；美术资产与材质方向由 T-20261201-005 负责。

---

## 1. 结论先行

P0-A（画幅与密度）+ P0-C（精英/Boss 可读性 + 完美闪避/Break）已在同一构建落地，**真实 GPU 5 分钟 autoplay 的玩法 KPI 全过**：

- **击杀**：真实 GPU T=300s **2,495**（门槛 1200）；完整局 **350.9s / 2,700 击杀 / 0 死亡 / KPI_PASS**；headless fast 完整局 459.6s / 3,307 击杀 / 1 死亡。
- **同屏峰值**：真实 GPU **72 / 72**（alive / 相机可见；门槛 60）。
- **单挥命中中位数**：**25**（T300）/ 22（WIN），门槛 8。
- **同屏伤害数字峰值**：**20**（门槛 12；池上限 24）。
- **720p 真实 GPU**：第 3 波 74 敌 **P95 20.61ms / 107 dc**（门槛 ≤33.3ms / ≤150）；压测 92 敌 **22.27ms / 115 dc**；0 ERROR。
- **smoke**：`HORDE_SOULS_SMOKE_OK checks=160`（新增相机/屏高/密度/Break/完美闪避/第 4 段覆盖）。

**没过的项 / 风险**：完美闪避/Break 未被 autoplay 机器人自然触发（smoke 与截图覆盖）；5 人盲测未做（无真人）。**5 分钟 KPI 与真实 GPU 完整局均通过。**

---

## 2. 改动对照（父任务 → 本轮）

| 维度 | 父任务 T-20261130-014 | 本轮 | 证据 |
| --- | --- | --- | --- |
| 默认相机 | 第三人称 SpringArm 6.3m / pitch −25° / FOV 66° | **2.5D 正交近似**：距离 15m / pitch −55° / ortho size 16.5m；玩家屏高 **6.1%**、小怪 4.2%；Boss 战 21m + 前探 3.5m | `docs/p0-gameplay/shots/01_topdown_horde.png`、`07/08` A/B |
| 第三人称 | 唯一镜头 | 保留为 **Boss 处决/终结镜头**（`play_finisher_camera`，7.0m/FOV62，2.6s 后回俯视）；`V` 手动切换 | `shots/06_finisher_third.png` |
| 输入/锁定 | 相机相对 + Q/Tab 锁定 | 保持相机相对；默认不锁定；俯视下锁定不再转镜头 | smoke |
| 同屏敌人 | 22（压测 34） | 目标 52/62/**72**；MultiMesh 池 **192**；开场 40/44/48 围绕玩家前方 | autoplay `peak_alive=72` |
| 生成 | 均匀撒环，3 波 14/16/20 | 开场 40/44/48（玩家前方 1.5m、半径 4.5–8.5m）+ **每簇 8–12 只沿 6.5–9.5m 视野边缘补位**（间隔 0.9s），每波 90/100/110s 持续压力 | `hs_game.gd` `_pressure_spawn` |
| 轻击 | 3 段 / 77° 半角 / 3.2–3.6m | **4 段** / 100–110° 半角 / **4.2–4.4m**；末段 **360° / 5m / 35 伤害 / 20 精力** | `shots/02_spin_combo4.png` |
| 刀光 | 弧宽约 20–25% 屏宽 | 网格带厚 ×2 + 视觉外径 ×1.5，回旋斩为整圈；A/B 帧约 40% 屏宽 | `shots/02`、A/B GIF |
| 伤害数字 | Label3D 每击最多 4 个，1–7 同屏 | **24 槽数据池 + HUD 单 CanvasItem 投影绘制**；单挥最多 10 个，峰值 20 | `shots/09`、autoplay `dn_visible_peak=20` |
| 击杀粒子 | 每杀新建 CPUParticles | **192 片 MultiMesh 池（1 dc）**，每杀 4–8 片 | `hs_fx.gd` |
| 分离力 | O(n²) 成对推挤 | **40×40 固定网格空间哈希（3×3 邻格）** | smoke 130 敌 |
| 精英体型 | 1.06 / 1.16× | **2.3 / 2.7×**（+独立血条/Break 条/霸体） | `shots/03_elite_break.png` |
| Boss 体型 | 1.55× | **3.41×**（1.55 × 2.2） | `shots/05_boss_break.png` |
| 精英受击 | 轻击积累韧性 | **轻击不打断、不积累韧性/架势；重击打断前摇并 +15 Break** | smoke |
| Break | 无 | 0–100；重击 +15、完美闪避反击 +30；**破防 3s 受伤 +50%** | `shots/03/05` |
| 完美闪避 | 仅 0.28s i-frame | **0.14s 完美窗**：0.5s 慢动作、返 10 精力、反击 +30 架势、HUD 提示 | `shots/04_perfect_dodge.png` |
| 预警环 | 可被身体/镜头遮挡 | 俯视 360° + `no_depth_test`/render_priority 2，完整可见 | `shots/05`、A/B |
| 移速/冲刺 | 4.6 / 6.5 m/s | **6.4 / 8.0 m/s**（P1-1 建议 6.4–6.8 / 7.8–8.2） | smoke |

---

## 3. 5 分钟 autoplay

### 3.1 验收口径

命令：

```bash
godot --path godot-horde-souls --resolution 1280x720 -- --autoplay
```

> 真实 GPU 日志：`docs/p0-gameplay/verification-autoplay.txt`。机器同时有并行 worker（perf loadavg 6.53–8.43）；KPI 取 `run_time=300s` 的快照。

| KPI | 门槛 | 真实 GPU T=300s | 真实 GPU 完整局（WIN） | headless fast 完整局 | 判定 |
| --- | ---: | ---: | ---: | ---: | --- |
| 击杀 | ≥1,200 | **2,495** | **2,700**（350.9s） | **3,307**（459.6s） | PASS |
| 同屏峰值（alive） | ≥60 | **72** | **72** | **72** | PASS |
| 同屏峰值（相机可见） | ≥60 | **72** | **72** | **72** | PASS |
| 单挥命中中位数 | ≥8 | **25** | **22** | **22** | PASS |
| 同屏伤害数字峰值 | ≥12 | **20** | **20** | **21** | PASS |
| 死亡 | — | 0 | 0 | 1 | — |
| 弹反 / 完美闪避 / Break | — | 9 / 0 / 0 | 15 / 0 / 0 | 25 / 0 / 0 | 见 §6 |

**判定**：5 分钟合同四项与真实 GPU 完整局全部通过。真实 GPU **350.9s / 2,700 击杀 / 0 死亡** 通关，`HORDE_SOULS_AUTOPLAY_KPI_PASS`；headless fast 完整局 459.6s / 3,307 击杀 / 1 死亡，用于交叉验证。人类玩家的弹反/完美闪避成功率仍**未经真人验证**。

### 3.2 机器人本轮的修复（与玩法数值无关）

- 0 精力时冲刺会锁死回复 → 持续高压不冲刺；退避时仍可攻击（kiting）；低血在 2.2m 外、附近无起手时空窗喝药。
- 收紧开场/补位半径（4.5–8.5m / 6.5–9.5m）后，机器人不用长距离追怪，72 敌始终在 2.5D 视野内；真实 GPU 0 死亡通关。
- 镜头从 21m 改到 16.5m（玩家 6.1%）后，同屏敌人更多、击杀率更高；Boss 战自动拉远 21m + 前探 3.5m。

### 3.3 复跑与复核

- 真实 GPU 复跑：`godot --path godot-horde-souls --resolution 1280x720 -- --autoplay`；最终构建退出码 0，日志末行 `HORDE_SOULS_AUTOPLAY_KPI_PASS`。
- headless 快速迭代：`godot --headless --path godot-horde-souls -- --autoplay --autoplay-fast`（2.5× 时间，用于验证完整局/Boss）。
- 若要“全 Run 必胜”成为门槛：建议将 autoplay 限时放宽到 600s，或把玩家 HP 按参考 220 调整（本轮未改 HP，避免超出“只调移速/体力”的范围）。

---

## 4. 真实 GPU 性能（1280×720）

命令：

```bash
godot --path godot-horde-souls --resolution 1280x720 -s tools/perf_horde_souls.gd
```

原始 JSON：`docs/p0-gameplay/perf_p0_gameplay.json`；口径：Intel HD Graphics 6000 / OpenGL 4.1 / GL Compatibility / vsync off / `Engine.max_fps=0` / 真实窗口 / HUD 可见 / 60 帧预热 + 8s（Boss/压测 6s）采样。

| 场景 | 同屏敌人 | avg FPS | **P95** | P99 | **draw calls** | objects | primitives |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 第 3 波峰值（72+2） | 74 | **62.1** | **20.61 ms** | 25.23 ms | **107** | 276 | 64,123 |
| Boss 实战 | 1 | **80.4** | **16.86 ms** | 21.06 ms | 93 | 279 | 37,110 |
| 压测 90+2 | 92 | **54.0** | **22.27 ms** | 31.28 ms | 115 | 293 | 76,423 |

- 最终采样 loadavg `6.53 7.55 8.43`（仍有并行 worker）。**P95 20.61ms 是验收口径**，通过 30fps 硬线；压测 92 敌 22.27ms 也过线。
- 与父任务 22 敌基线（61.9 FPS / P95 23.09ms / 123 dc）比：同屏 3.4×，P95 −2.5ms，dc −16。**72 敌没有增加 draw call**（MultiMesh + HUD 数字池）。
- 峰值场景的 camera 为默认 2.5D 正交 rig（非 film camera）。

---

## 5. 相机 A/B（同波同脚本、仅换镜头）

- A/B 演示：`docs/p0-gameplay/ab_camera_side.mp4`（左=第三人称，右=2.5D，10s）
- GIF：`docs/p0-gameplay/ab_camera.gif`（7.3MB / 10s / 10fps / 880×248，左=第三，右=2.5D）
- 单独片段：`ab_third.mp4`、`ab_top.mp4`（各 10s / 1280×720）
- 同帧截图：`shots/09_ab_top_still.png`、`shots/10_ab_third_still.png`、`shots/11_ab_side_still.png`
- 记录方式：Godot Movie Maker `--fixed-fps 30`，同一 `tools/ab_camera_demo.gd` 时间线（72 敌、同一玩家位置、同一攻击脚本），仅 `--camera=top|third`；裁掉 2.2s 加载预热后取 10s。
- 观察（非盲测）：第三人称同帧只见正面 ~30–35 只，玩家被怪墙遮住；2.5D 同帧 360° 可见 64–72 只、伤害数字与回旋刀光完整。**5 人盲测未做**，不做“≥4/5 选俯视”的结论。

---

## 6. 截图（11 张，1280×720，真实 GPU）

| 文件 | 内容 |
| --- | --- |
| `shots/01_topdown_horde.png` | 2.5D 默认镜头，72 敌包围（第 3 波 HUD） |
| `shots/02_spin_combo4.png` | 第 4 段 360° 回旋斩 + 18 个伤害数字 |
| `shots/03_elite_break.png` | 盾骸卫 ×2.3 / 独立血条 + Break / 架势崩溃 +50% |
| `shots/04_perfect_dodge.png` | 完美闪避提示 + 反击 +30 架势 / 慢动作 |
| `shots/05_boss_break.png` | Boss ×3.41 / Break 破防 / 底部架势条 |
| `shots/06_finisher_third.png` | 第三人称终结镜头 |
| `shots/07_ab_third.png` | A/B 三人称同帧 |
| `shots/08_ab_top.png` | A/B 2.5D 同帧 |
| `shots/09_ab_top_still.png` | A/B 10s 片段 t=5s（俯视） |
| `shots/10_ab_third_still.png` | A/B 10s 片段 t=5s（第三人称） |
| `shots/11_ab_side_still.png` | A/B 并排同帧（左第三 / 右 2.5D） |

10s 玩法 MP4：`docs/p0-gameplay/p0_gameplay.mp4`（1280×720 / 30fps / 4.7MB；俯视割草 → 精英破防/处决 → Boss 完美闪避/破防 → 终结镜头）。

---

## 7. 自测输出（原始）

```text
# headless 600 帧
godot --headless --path godot-horde-souls --quit-after 600
# → 0 ERROR / 0 SCRIPT ERROR

# smoke（新 160 项）
godot --headless --path godot-horde-souls -s tools/smoke_horde_souls.gd
# → HORDE_SOULS_SMOKE_OK checks=160

# 截图
godot --path godot-horde-souls --resolution 1280x720 -s tools/p0_screenshots.gd
# → HORDE_SOULS_P0_SHOTS_OK count=8 size=(1280, 720)

# 性能
godot --path godot-horde-souls --resolution 1280x720 -s tools/perf_horde_souls.gd
# → HORDE_SOULS_PERF_OK wave3_avg=62.1 wave3_p95_ms=20.61 dc=107 peak=92 ... p95_pass=true dc_pass=true

# autoplay（真实 GPU，日志见 verification-autoplay.txt）
# → HORDE_SOULS_AUTOPLAY_KPI T300 ... kills=2495 peak_alive=72 peak_visible=72
#   median_hits=25 dn_visible_peak=20 deaths=0
# → HORDE_SOULS_AUTOPLAY_WIN time=350.9 deaths=0 kills=2700
# → HORDE_SOULS_AUTOPLAY_KPI_PASS
# headless fast 完整局（同构建交叉验证）
# → HORDE_SOULS_AUTOPLAY_WIN time=459.6 deaths=1 kills=3307

# A/B / 视频
godot --path godot-horde-souls --resolution 1280x720 --write-movie /tmp/hs_ab_top.avi --fixed-fps 30 res://tools/ab_camera_demo.tscn -- --camera=top
godot --path godot-horde-souls --resolution 1280x720 --write-movie /tmp/hs_ab_third.avi --fixed-fps 30 res://tools/ab_camera_demo.tscn -- --camera=third
godot --path godot-horde-souls --resolution 1280x720 --write-movie /tmp/hs_p0_video.avi --fixed-fps 30 res://tools/p0_video_demo.tscn
```

---

## 8. 风险 / 限制

1. **只实测 1280×720**；1920×1080 未承诺。
2. 压测 92 敌 P95 22.27ms / 115 dc 已过线；>100 敌与 1080p 未测。
3. 最终采样 loadavg 6.53–8.43（仍有并行 worker）；干净环境需复测。
4. **autoplay 耐力风险**：真实 GPU 最终构建 0 死亡、350.9s 通关；但 120 HP 在 72 密度下仍紧，早前旧镜头/旧补位半径的一次运行曾 2 死亡超时（已随 retune 修复）。未改 HP，保持“只调移速/体力”的任务边界。
5. **autoplay 未自然触发完美闪避/Break**：机器人在 Boss 前摇用举盾/翻滚，未卡 0.14s 完美窗；功能由 smoke + 截图覆盖，不代表人类成功率。
6. **5 人盲测未做**：A/B 的“≥4/5 选俯视”是设计验收，不是本轮已完成证据。
7. 精英 ×2.3/2.7 与 Boss ×3.41 是“玩法可读性体积”，不是永久美术比例；T-20261201-005 若重做剪影可重新定标。
8. 群怪仍不参与静态碰撞；72 敌靠空间哈希分离力，可能视觉重叠。
9. 机器人只证明“能跑通 KPI/完整局”，不证明难度/趣味性；极少数运行会在 Boss 距离外僵持（已修 kiting/喝药，未做 10 次鲁棒性回归）。
