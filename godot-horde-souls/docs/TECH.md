# TECH · 灰潮 · 断锋 / Ashen Tide

> 原创 3D「割草 + 类魂」vertical slice。Godot **4.6 stable** · **GL Compatibility** · 1280×720 · Intel HD Graphics 6000。
> 参考视频（B 站 BV1Gc1QzYESQ）只用于抽象玩法拆解；角色为 KayKit **CC0**，其余资产/UI/文案/关卡全部原创。
> 任务：T-20261130-014（父线程上下文：playbook / GT-G01 / GT-G02 / GT-S02 / game-assets）；**T-20261201-004** 玩法 P0 整改（2.5D 相机 / 72 密度 / Break / 完美闪避）；**T-20261201-005** 美术 P0 整改（身份剪影 / 值结构 / VFX / UI kit）。

## 1. 范围与边界

| 项 | 内容 |
| --- | --- |
| 本任务 | 可玩 3D 动作切片：三段持续压力潮骸割草（夹精英）→ 三阶段 Boss；**默认 2.5D 正交俯视 + 第三人称终结镜头**；四段轻击/重击、翻滚 i-frame、0.14s 完美闪避、举盾/0.22s 弹反、处决、精力管理、锁敌、Break 架势、死亡/检查点/胜利 |
| P0 整改（T-20261201-004） | 相机 A/B 与默认 2.5D；MultiMesh 64→192、簇状补位、同屏 72；空间哈希分离；伤害数字池 24；击杀粒子池；精英 ×2.3/2.7 + 霸体 + Break；Boss ×3.41；完美闪避慢动作；autoplay 5 分钟 KPI |
| 复用 | `tech_refs`: **GT-G01**（扁平数组 + MultiMesh 群怪、逻辑/渲染分离、空间哈希）、**GT-S02**（KayKit 动画名/骨骼注意事项）、**GT-T01**（README 媒体/验收流程）；`asset_ids`: `kaykit-knight`, `kaykit-rogue-hooded`, `kaykit-mage`（经 `game-assets/tools/import_asset.py` 导入 `assets/shared/`） |
| 新做 | 2.5D/第三人称双 rig、战斗 FSM/数值、两类小怪与 MultiMesh 双池、盾骸卫/重骸 AI、三阶段 Boss、持续压力波次/检查点/胜利、程序化竞技场/武器/特效/UI/图标、smoke/perf/截图/A/B/Movie Maker 工具链 |
| 不复制 | 参考游戏名称/角色/关卡/UI/图标/字体/音频/数值/特效贴图；参考帧只在 `/tmp` |
| 引擎例外 | 无。任务明确 Godot 4.6 + GL Compatibility；没有改用 Mobile/Forward+ |

## 2. 文件架构

| 文件 | 职责 |
| --- | --- |
| `scenes/main.tscn` | 单根 `HsGame` |
| `scripts/hs_game.gd` | 主控：输入、2.5D/第三人称相机、持续压力波次/Boss、战斗接线、完美闪避/Break 接线、锁定、hit-stop/慢动作、autoplay KPI、验收钩子 |
| `scripts/hs_player.gd` | 玩家 FSM：四段轻击（末段 360°）/重击/格挡/弹反/翻滚/完美闪避/处决/饮药/受击/死亡；程序化大剑与圆盾 |
| `scripts/hs_horde.gd` | 潮骸群：192 槽扁平数组 + 2 个本体 MultiMesh + 软影 + 预警环；簇状生成/空间哈希分离/起手/受击/死亡池 |
| `scripts/hs_enemy.gd` | 精英/Boss：攻击表、前摇、攻击令牌、精英霸体、Break 架势、破韧/弹反失衡、处决、Boss 三阶段 |
| `scripts/hs_level.gd` | 程序化竞技场：地面 shader、断墙+连续隐形边界、北门、火盆/残火、巨剑、月轮、雾/环境光、Boss 紫焰 mood |
| `scripts/hs_fx.gd` | 斩击弧（含 360°）、火花、地面环、翻滚残影、**24 槽伤害数字数据池（HUD 绘制）**、**MultiMesh 击杀爆散池**、瞬时光源 |
| `scripts/hs_hud.gd` | 中文 HUD：HP/精力/余烬瓶、波次/余敌、锁定标记、连击、Boss 血条/阶段/**Break 架势条**、**屏幕投影伤害数字**、威胁/处决提示、暂停/陨落/胜利 |
| `scripts/hs_mesh_kit.gd` | 5 档色板、顶点色合批、角色三档亮度重映射材质、假辉光/暗角纹理、潮骸/裂齿/环形/刀光网格；预警环 `no_depth_test` |
| `shaders/hs_arena.gdshader` | 单 DrawCall 世界坐标石板/苔痕/裂缝/双仪式环/火盆暖回弹 |
| `shaders/hs_character.gdshader` | KayKit 贴图→项目色板（三档）+ 概念 rim + 受击 flash（GL Compatibility 安全） |
| `assets/ui/fonts/` | OFL Noto Sans SC 500/700、Noto Serif SC 700 子集（不再依赖系统字体） |
| `assets/ui/hud_icons.png` / `panel_glass.png` | 12 图标图集 / 9-patch 面板（`tools/gen_ui_assets.py` 生成） |
| `tools/smoke_horde_souls.gd` | headless 160 项验收（相机/屏高/密度/Break/完美闪避/第 4 段） |
| `tools/perf_horde_souls.gd` | 真实窗口性能采样（72 / Boss / 92）→ `docs/p0-gameplay/perf_p0_gameplay.json` |
| `tools/p0_screenshots.gd` | 1280×720 真 GPU P0 证据 8 张（含 A/B 同帧）→ `docs/p0-gameplay/shots/` |
| `tools/ab_camera_demo.gd/.tscn` | 同波同脚本的相机 A/B 10s 时间线（`--camera=top/third`） |
| `tools/p0_video_demo.gd/.tscn` | P0 10s 玩法时间线（俯视割草 → 精英 → Boss → 终结镜头） |
| `tools/art_capture.gd` | 美术 P0 同机位 after 截图 + 身份近景/背旗 |
| `tools/art_silhouette.gd` | 纯黑剪影 4 张（玩家/盾骸卫/重骸/Boss） |
| `tools/art_metrics.py` | L*/HSV/WCAG/silhouette IoU/ROI 量化 → `docs/p0-art/` |
| `tools/gen_ui_assets.py` | 12 图标 + 9-patch 面板生成（原创矢量/位图） |
| `tools/screenshot_horde_souls.gd` | 上一轮 8 张截图工具（保留） |
| `tools/video_demo.gd/.tscn` | 上一轮 Movie Maker 10s 演示时间线（保留） |

## 3. 运行 / 操作

```bash
godot --path godot-horde-souls
godot --path godot-horde-souls --resolution 1280x720
```

| 输入 | 动作 |
| --- | --- |
| WASD / 鼠标 | 移动 / 环绕相机（2.5D 或第三人称） |
| **V** | 切换 2.5D 俯视 / 第三人称；Boss 处决/终结自动切第三人称 2.6s |
| Q / Tab / 鼠标中键 | 锁定/切换锁定（精英/Boss/最近潮骸）；默认不锁定 |
| 左键 | 轻击；连续按出 **4 连段**（100–110° 宽扇区；第 4 段 360°，5m） |
| F | 重击（25 精力，4.4m，55 伤害；打断精英前摇 +15 Break） |
| 右键 | 举盾；起手 **0.22s** 内被命中 = 完美弹反 → 敌人 2.3s（Boss 1.65s）失衡/处决窗 |
| 空格 | 翻滚：**0.28s** i-frames，总 0.5s，20 精力；起手 **0.14s** = 完美闪避 |
| Shift | 冲刺（消耗精力） |
| E | 处决失衡精英/Boss；靠近残火也可在波次间恢复 |
| H / 1 | 余烬瓶（3 瓶，0.5s 结算 +42 HP，可被打断） |
| R | 回到本波检查点 / 胜利后新一轮 |
| Esc / P | 暂停 |

## 4. 战斗数值

### 4.1 玩家

| 项 | 值 |
| --- | --- |
| HP / 精力 / 余烬瓶 | 120 / 100 / 3 |
| 移速 / 锁定移速 / 格挡移速 / 冲刺 | **6.4 / 5.4 / 2.0 / 8.0 m/s**（P1-1） |
| 轻击伤害 / 射程 / 半角 / 命中帧 / 总时长 | 22/24/30/**35** · **4.2/4.3/4.4/5.0m** · 1.75rad(100°)（末段 360°）· 0.14/0.16/0.24/0.30s · 0.42/0.48/0.64/0.76s |
| 轻击精力 | 10/11/14/**20**；攻击中可在命中后 0.11s 接下一段 |
| 重击 | 55 伤害 / **4.4m** / 1.75rad / 命中 0.36s / 总 0.86s / 25 精力 |
| 翻滚 | i-frame 0.28s / 总 0.5s / 初速 9.4m/s / 20 精力 |
| 完美闪避 | 翻滚起手 **0.14s** 内被命中：0.5s 慢动作（time_scale 0.35）、返 10 精力、对附近精英/Boss +30 Break、HUD 反击提示 |
| 格挡 | 正面约 165°；命中扣 16+0.55×伤害 精力；芯片伤害 12%；精力不足 → 破盾硬直 |
| 弹反 | 起手 0.22s 内、仅 `parryable` 攻击；+12 精力；敌人长失衡 |
| 精力回复 | 动作结束 0.35s 后 35/s；格挡/冲刺/受击重置延迟 |
| 受击无敌 | 0.8s；死亡 3s 后回本波检查点 |
| 处决 | E；精英即死，Boss -95 HP；回复 12 HP、+1 处决计数；Boss 处决触发终结镜头 |

### 4.2 敌人

| 敌人 | HP | 韧性 | 速度 | 攻击 | 前摇 | 伤害 | 体型/备注 |
| --- | --- | ---: | --- | --- | --- | --- | --- |
| 潮骸 | 26×(1+0.07w) | 受击硬直 0.34s | 2.1–2.7 | 扑击 1 段 | 0.55s | 2 | 1.0×；直立；宽扇区可割 |
| 裂齿 | 18×(1+0.07w) | 0.34s | 3.0–3.5 | 突进扑击 | 0.40s | 1.5 | 1.0×；低矮四足，命中前跃近 |
| 盾骸卫 | 180 | 70 | 2.15 | 盾击 | 0.78s | 15 | **2.3×**；正面减伤 88%；转向 1.05rad/s；**霸体**（轻击不打断/不积累韧性；重击打断 + 韧性） |
| 重骸 | 220 | 92 | 1.8 | 裂地重砸 | 1.05s | 24 | **2.7×**；慢速高伤；霸体；可弹反 |
| 潮骸君王 | 560 | 145 | 2.05 | 横扫/落斩/震荡/突进/三连 | 0.62–1.15s | 12–26 | **3.41×（1.55×2.2）**；3 阶段；共享攻击令牌 |

- 小怪最多同时 **2 只起手**；精英/Boss 共享 1 个攻击令牌，避免不可读的叠加攻击。
- 盾骸卫的格挡只对来自正面 ±75° 的攻击生效；失衡/被弹反后全额受伤。
- **Break 架势**：0–100；重击 +15、完美闪避反击 +30；满 100 → 破防 3s（状态 STAGGER、开放处决），期间受到伤害 ×1.5；非破防时 2.5/s 衰减。精英血条下方与 Boss HUD 底部各有一条架势条。
- Boss 阶段：100–66%（1）/66–33%（2：+震荡，速度 ×1.15，前摇 ×0.9）/33–0%（3：+三连、突进，速度 ×1.3，前摇 ×0.8）。阶段切换有 0.95s 不可弹反怒吼 AoE。
- Boss 死亡/阶段检查点：`boss_checkpoint_ratio` 记录最近阶段（1.0/0.66/0.33），死亡重试从该阶段继续（vertical slice 的可玩性取舍）。
- 预警环：`no_depth_test=true`、`render_priority=2`，俯视 360° 下不被身体/镜头遮挡。

## 5. 波次 / 检查点 / 流程

```
WAVE 0（开场 40，目标 52，90s） → WAVE 1（开场 44 + 盾骸卫，目标 62，100s）
→ WAVE 2（开场 48 + 盾骸卫 + 重骸，目标 72，110s）
→ BOSS（560 HP，3 阶段） → VICTORY
```

- 每波开始记录 `checkpoint_wave`；持续压力期间每 **0.9s** 在玩家 6.5–9.5m 的视野边缘补一簇 **8–12** 只（`spawn_cluster`）；开场 40/44/48 只围绕玩家前方 1.5m、半径 4.5–8.5m，把同屏补到 target；计时结束后停止补位，清空余敌 → 2.6s 进入下一波，回 22 HP、补满余烬瓶；第 3 波清场后 2.6s Boss 登场。
- 单波首帧就生成 40/44/48 只（紧贴玩家前方），避免“开局空场”；2.5D 视野内立即有 40+ 敌。
- 死亡：3s 暗场 → 回到本波检查点（全血/满瓶），本波小怪/精英重置、波次计时重置；Boss 战从最近阶段重试。
- R：游玩中回本波检查点；陨落时立即重试；胜利后完整重开（清空战绩）。
- 同屏峰值：wave 3 目标 72 小怪 + 2 精英 = **74**；自动验收压测 92（90+2）。
- 5 分钟 autoplay：真实 GPU T300 **2,495 击杀 / 峰值 72/72 / 中位 25 / 数字 20 / 0 死亡**；完整局 **350.9s / 2,700 击杀 / 0 死亡**、`HORDE_SOULS_AUTOPLAY_KPI_PASS`。headless fast 交叉验证 459.6s / 3,307 / 1 死亡（`docs/p0-gameplay/KPI.md`）。

## 6. 群怪实现（GT-G01 复用）

- **节点数固定**：`HsHorde` 只有 4 个子节点（2 个本体 MultiMesh + 软影 MultiMesh + 预警环 MultiMesh），生成 18/72/130 只都不变；逻辑在 **192 槽** `Packed*Array` 中。
- **两类小怪**：`type` 字节数组区分；两个 MultiMesh 共用一份顶点色材质，非当前类型的实例缩放为 0.001 隐藏；仍然是常数个 DrawCall。
- **FSM**：SPAWN → CHASE → WINDUP(0.55/0.40) → STRIKE(0.12) → RECOVER(0.55) → CHASE；受击 STAGGER 0.34s；死亡 DYING 0.4s 缩小后与末尾交换回收。
- **簇状生成**：`spawn_batch` 用于开场环/压测；`spawn_cluster(center, amount, wave, spread)` 用于持续压力，每簇 8–12 只，围绕一个视野边缘簇心随机散开。
- **分离**：**40×40 固定网格空间哈希**（cell 1.2m，`GRID_N=40`，`_grid_head`/`_grid_next` 链表），每个单位只与 3×3 邻格比较；峰值 192 仍近似 O(n·邻域)。外加玩家 1.05m 推挤；上限 19.6m；敌人不依赖物理刚体。
- **渲染**：实例 transform 含 yaw/前倾/死亡缩放/行走 bob；instance color 做受击白闪、起手橙、失衡青；地面预警环与本体共用实例槽位。
- **伤害数字/击杀粒子**：伤害数字是 24 槽数据池，由 HUD 一次 CanvasItem 投影绘制（无 Label3D）；击杀爆散是 `HsFx` 内 192 片 MultiMesh（1 dc），每杀 4–8 片。
- **为什么不用逐只 Node**：参考 Legionfall 的每单位 7.8 draw call 教训；本作峰值 74 敌仅增加 4 个节点/少量 dc（107）。

## 7. 相机 / 渲染 / UI

- **默认 2.5D**：`CameraPivot → CameraYaw → SpringArm3D(len 15, pitch -0.96rad≈-55°) → Camera3D(PROJECTION_ORTHOGONAL, size 16.5m)`；玩家屏高约 6.1%（smoke 实测）、小怪约 4.2%、Boss 21m 远机位约 21%；pivot 高 0.9m；SpringArm `collision_mask=0`（俯角足够高，避免墙体缩臂）。
- **第三人称**：同一 rig 切 `SpringArm3D(len 6.3, pitch -0.44) → Camera3D(FOV 66)`；`collision_mask=1`；鼠标环绕，锁定后 yaw 平滑指向目标。`V` 手动切换；Boss 处决/死亡由 `play_finisher_camera` 切 7.0m / FOV62 的 2.6s 终结镜头后自动回 2.5D。
- **Boss 镜头**：Boss 战正交 size 21m（参考“Boss 战镜头更远”），镜头目标沿玩家→Boss 方向前探 3.5m；常规割草前探 0.3m。
- **输入相对相机**：`get_move_direction` 使用 `CameraYaw` 基向量；俯视下锁定不旋转相机，只让玩家面向目标。
- GL Compatibility（本机 Intel HD 6000）：方向光对标准材质不稳定，因此竞技场/群怪/武器采用 **unshaded + 顶点色烘焙明暗**；角色保留 KayKit 贴图并用环境光/微弱自发光提亮。无实时阴影/SSAO/Glow；软影为程序化径向贴图。
- 地面：单 PlaneMesh + `hs_arena.gdshader`，世界坐标石板/苔痕/裂缝/两圈仪式环；1 DrawCall。
- 环境：ProceduralSky 暗青、指数雾、Filmic tonemap；4 火盆 + 残火 OmniLight（无阴影）；Boss 战切换到紫焰门灯/雾色（`set_boss_mood`）。
- HUD：`Control._draw` 按 1280×720 设计坐标整体缩放；SystemFont（PingFang/Hiragino/Noto CJK 回退），不随项目分发字体。威胁提示/锁定标记/Boss 阶段/处决提示均为 2D 投影。
- 预警环修复：环形网格外半径 0.5，缩放必须 ×2R 才是真实半径；QuadMesh 尺寸 2，缩放 R 才是真实半径。修复前预警只有实际 AoE 的一半（见迭代记录）。

## 8. 性能（真实 GPU）

采样：Intel HD Graphics 6000 / OpenGL 4.1 / Godot 4.6 GL Compatibility；vsync off、`Engine.max_fps=0`；1280×720 真实窗口；HUD 可见；默认 2.5D 正交 rig；每场景 60 帧预热，8s / 6s 采样。本轮 loadavg `7.46 8.68 9.98`（并行 worker + 另一 Godot 进程；见 KPI §4）。原始 JSON：`docs/p0-gameplay/perf_p0_gameplay.json`；上一轮 22 敌数据保留在 `docs/perf_horde_souls.json`。

| 场景 | 同屏敌人 | avg FPS | P95 | P99 | draw calls | objects | primitives |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 第 3 波峰值（72+2） | 74 | **62.1** | **20.61 ms** | 25.23 ms | **107** | 276 | 64,123 |
| Boss 实战 | 1 | **80.4** | **16.86 ms** | 21.06 ms | 93 | 279 | 37,110 |
| 压测 90+2 | 92 | **54.0** | **22.27 ms** | 31.28 ms | 115 | 293 | 76,423 |

- 最终采样 P95 20.61ms / P99 25.23ms；loadavg 6.5–8.4 仍偏高，干净环境应更低。**72 与 92 规模均过 33.3ms**。
- 与上一轮 22 敌（61.9 FPS / P95 23.09ms / 123 dc）比：同屏 3.4×，P95 −2.5ms，dc −16。**72 敌没有增加 draw call**（MultiMesh + HUD 数字池）。
- 压测 92 敌 P95 22.27ms / 115 dc，同样过线；更高规模（>100）未测。
- 性能口径：真实窗口、HUD 可见、vsync off、`Engine.max_fps=0`；截图/Movie Maker 的影像不是性能结论。

## 9. 验收结果

```bash
# 无头 600 帧：无 ERROR / SCRIPT ERROR
godot --headless --path godot-horde-souls --quit-after 600

# 160 项 smoke（末行）
godot --headless --path godot-horde-souls -s tools/smoke_horde_souls.gd
# HORDE_SOULS_SMOKE_OK checks=160

# 真实 GPU autoplay：5 分钟 KPI
godot --path godot-horde-souls --resolution 1280x720 -- --autoplay
# T300 kills=2495 peak_alive=72 peak_visible=72 median_hits=25 dn_visible_peak=20 deaths=0
# HORDE_SOULS_AUTOPLAY_WIN time=350.9 kills=2700 deaths=0
# HORDE_SOULS_AUTOPLAY_KPI_PASS
# headless fast 交叉验证：time=459.6 kills=3307 deaths=1

# P0 证据 8 张（含 A/B 同帧）
godot --path godot-horde-souls --resolution 1280x720 -s tools/p0_screenshots.gd
# HORDE_SOULS_P0_SHOTS_OK count=8 size=(1280, 720)

# 性能（72 / Boss / 92）
godot --path godot-horde-souls --resolution 1280x720 -s tools/perf_horde_souls.gd
# HORDE_SOULS_PERF_OK wave3_p95_ms=20.61 dc=107 peak=92 ... p95_pass=true
```

- smoke 覆盖：资源/相机（2.5D 默认、正交 size、切第三人称、终结镜头）、输入、精力消耗/回复、翻滚 i-frames/完美闪避、格挡/破盾、0.22s 弹反与非弹反、四段连击/360° 回旋、伤害数字池上限 24、精英 ×2.3/2.7/霸体/重击打断/Break +15/+30/破防 +50%、Boss ×3.41/三阶段/终结镜头、锁定、持续压力波次、死亡/重生/完整重开、192 MultiMesh/空间哈希/簇状生成、130 敌压测、hit-stop/慢动作恢复。
- autoplay 原始日志：`docs/p0-gameplay/verification-autoplay.txt`；无 `ERROR`/`SCRIPT ERROR`。KPI 汇总：`docs/p0-gameplay/KPI.md`。
- 截图：`docs/p0-gameplay/shots/01..10`（10 张 1280×720，含 A/B 同帧）；视频：`docs/p0-gameplay/p0_gameplay.mp4`（10s/30fps/1280×720，约 4.3MB）+ `ab_camera_side.mp4` + `ab_camera.gif`（7.2MB/10s）。
- 视频由 Godot Movie Maker 固定 30fps 录制，ffmpeg 裁掉 1.6–2.2s 预热后编码；参考帧与中间帧不入库。
- A/B：`tools/ab_camera_demo.gd` 同一 72 敌/同一玩家/同一攻击脚本，仅 `--camera=top|third`；左=第三人称、右=2.5D（`ab_camera_side.mp4`）。

## 10. 复用 / 新做对照

| 类别 | 内容 |
| --- | --- |
| GT-G01 | 扁平 `Packed*Array` + **固定网格空间哈希** + MultiMesh 池 + 固定节点数的思路；本作按近战读招需求改为逐单位 FSM，没复制 Swarmforge 代码 |
| GT-S02 | KayKit GLB 直接 `load()`、AnimationPlayer 动画名（Idle/Running_A/1H/2H/Block/Dodge/Hit/Death）、骨骼/正面 +Z 的注意事项 |
| game-assets | KayKit Knight / Rogue_Hooded / Mage（CC0），导入路径 `assets/shared/<id>/`；哈希由库校验 |
| 自己项目 | `godot-dream-parry` 的 0.18s 弹反/0.26s i-frame 时间窗与 HUD/工具风格的思路参考；本作相机/群怪/持续压力/Break 全部新写 |
| 真新做 | 2.5D/第三人称双 rig、四段连击/360° 回旋、192 群怪池 + 空间哈希、簇状补位、HUD 伤害数字池、MultiMesh 击杀爆散、精英霸体/Break、完美闪避慢动作、终结镜头、A/B/视频/验收工具链 |

## 11. 已知限制 / 风险

1. **只有 1280×720 实测**；没有 1920×1080 原生窗口的实时性能承诺（本机 1440×900 屏）。
2. 压测 92 敌 P95 22.27ms / 115 dc 已过线；>100 敌与 1080p 未测。
3. 最终 perf 采样 loadavg 6.53–8.43（仍有并行 worker）；干净环境需复测。
4. 无音频、无手柄、无本地化；中文字体已改为随包 OFL（Noto Sans SC / Noto Serif SC 子集，`assets/ui/fonts/OFL.txt`）。
5. 群怪不参与静态碰撞（可穿过断柱），只靠分离力与边界；极端情况下可能视觉重叠。
6. 盾骸卫的“绕背”依赖玩家主动走位；autoplay 有引诱盾击→弹反的兜底逻辑，但人类手感仍需 playtest。
7. Boss 阶段检查点（保留 100/66/33%）是本 vertical slice 的可玩性取舍，不是参考原机制。
8. autoplay 未自然触发完美闪避/Break；功能由 smoke + 截图覆盖，不代表人类成功率。
9. 5 人盲测未做；A/B 只提供同帧证据，不做“≥4/5 选俯视”的结论。
10. Autoplay 是验收机器人，不是难度证明；“能通关”不等于“人类好玩”；极少数运行可能在 Boss 距离外僵持（已修 kiting/喝药，未做 10 次鲁棒性回归）。
11. Movie Maker 录制时 Godot 报过 ObjectDB leak warning（已通过退出前释放场景降低）；它不影响游戏运行/0 SCRIPT ERROR 验收。
12. 截图从 1280×720 真实 GPU SubViewport 读取；截图中的 FPS 读数不作为性能结论。
13. 肉鸽三选一/多目标事件/5–6 分钟连续局（P0-B）未实现；当前是 3 段持续压力 + Boss。

## 12. 复现命令

```bash
# 导入
godot --headless --path godot-horde-souls --editor --quit
# 无头回归
godot --headless --path godot-horde-souls --quit-after 600
# smoke（159 项）
godot --headless --path godot-horde-souls -s tools/smoke_horde_souls.gd
# 性能（72 / Boss / 92）
godot --path godot-horde-souls --resolution 1280x720 -s tools/perf_horde_souls.gd
# 真实 GPU autoplay（5 分钟 KPI）
godot --path godot-horde-souls --resolution 1280x720 -- --autoplay
# P0 截图（8 张 + A/B 同帧）
godot --path godot-horde-souls --resolution 1280x720 -s tools/p0_screenshots.gd
# 相机 A/B 10s（各录一次）
godot --path godot-horde-souls --resolution 1280x720 --write-movie /tmp/hs_ab_top.avi --fixed-fps 30 res://tools/ab_camera_demo.tscn -- --camera=top
godot --path godot-horde-souls --resolution 1280x720 --write-movie /tmp/hs_ab_third.avi --fixed-fps 30 res://tools/ab_camera_demo.tscn -- --camera=third
# 10s 玩法视频
godot --path godot-horde-souls --resolution 1280x720 --write-movie /tmp/hs_p0_video.avi --fixed-fps 30 res://tools/p0_video_demo.tscn
# ffmpeg：裁预热、编码 MP4、并排 GIF/MP4
ffmpeg -y -ss 2.2 -t 10 -i /tmp/hs_ab_top.avi -c:v libx264 -pix_fmt yuv420p -crf 19 -an godot-horde-souls/docs/p0-gameplay/ab_top.mp4
ffmpeg -y -ss 2.2 -t 10 -i /tmp/hs_ab_third.avi -c:v libx264 -pix_fmt yuv420p -crf 19 -an godot-horde-souls/docs/p0-gameplay/ab_third.mp4
```


## 13. 美术 P0 整改（T-20261201-005）

### 13.1 身份 / 值结构 / VFX / UI

- **P0-1 身份**：玩家=KayKit Knight + 骨白布/深铁甲/余烬青腰带 + 0.9m 背旗 + 1.1m `#b9fff0` 剑刃亮边；盾骸卫=Knight + 3.4m 楔形塔盾/盔缨/1.25× 肩甲/眼缝；重骸=Rogue_Hooded + 12° 驼背 + 7.8m 巨械/骨胸甲；Boss=Mage 底 + 珊瑚冠 7 根（冠/肩 1.62×）/锚形巨剑/破布下摆/骨面具/紫眼；全部原创程序化附加件，合批 1–2 mesh/角色。纯黑剪影两两 IoU **0.233–0.578**（≤0.60）；Boss 总三角形 **5,997**（<12k）；ΔL* 玩家 +32.7 / 盾骸卫 +21.6 / Boss 冠 +29.8 / Boss 暗部 -16.4。
- **P0-2 值结构**：地面三尺度（2–4m 石板 / 20–40cm 裂缝 / 5–10cm 噪点）+ 北向冷高光 + 双仪式环（青带+骨白芯）+ 四火盆暖回弹；指数雾 `#0c1418` 0.018（俯视）/0.012（三人称）、Boss 紫雾 `#191426` 0.022；暗角 16%（Boss 20% 紫）；4 火盆光池 1 MultiMesh + 火焰 1 MultiMesh + Boss 王火池（≤2 dc）；GL Compatibility 无 WorldEnvironment glow → 64×64 additive 假辉光（白核+彩色 halo）；接触影 α0.52；角色三档色板 + rim。
- **P0-3 VFX**：每击 5 层（核心月牙带/外扩 halo/8–16 火花/0.6R 地环/尘）；俯视屏宽 40/51/63/75%/66%（轻1/2/3/回旋/重）；弹反白金双环+12 金火花+1 帧屏闪；处决暗角脉冲+白闪+骨屑；破防白青双冲击波+36 火花+全屏青脉冲；伤害数字 24/36px、3px 深描边、24 池；预警环环宽 20%、2 次脉冲。2 张纹理、每击 ≈4 dc。
- **P0-4 UI kit**：8px 网格/24px 边距；9-patch 面板外金线 `#c8b37a` α0.5 + 内发丝 `#3a464b` + 黑玻璃 `#0c1214` α0.72/圆角 6px；字号 H1 24/30、H2 18/24、正文 13/18、数字 16/20、提示 12/16；12 图标 40×40+2px 框（1 图集 dc）；玩家面板 360×96（HP 12/精力 8/瓶 12）；Boss 条 666×16 + 三段刻度 + 阶段点 + 0.6s 展开；敌人 14×2px（受伤/6m 内）；键帽 20×20+13px；HUD 13.0% 屏；WCAG 5.75–16.42:1。
- **性能**：74 敌 48.7 FPS / P95 26.38ms / dc 151；Boss 65.3 / 21.12ms / 136；92 压测 30.5 / 74.03ms / 169。为控制 dc：玩家身份 2 mesh、火盆火焰 1 MultiMesh、HUD 图标 1 图集、面板 1 9-patch/面板、伤害数字去 1px 白描边 pass（198→151）。
- **量化/证据**：`docs/p0-art/美术整改报告.md`、`量化表.md`、`metrics.json`、`before/`、`shots/`、`silhouette/`、`thumbs/`、`art_p0.mp4`（10s/1280×720）、`art_p0.gif`（10s/600×338）。
- **未过/待复评**：L* 中位 27.4–30.1（目标 16–24，偏高）；02 S>0.5 3.0%；静态 01 群怪帧 p90 40.3；Boss 近景身体 ΔL* -5.2；Boss P95 21.1ms（brief ≤20）；92 压测 dc 169；5 人盲测/3s HUD 查找由 QA 做。
