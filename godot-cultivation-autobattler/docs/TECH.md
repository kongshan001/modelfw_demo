# TECH · 《拾烬行》可玩 vertical slice（T-20261128-003）

> 引擎：Godot 4.6 · GL Compatibility · GDScript
> 设计画布：1080×2400（`canvas_items` + `aspect=keep`）；已验证 720×1600 真实视口。
> 本文是 engineer 的自测/交接说明；不替代 T-004 QA 与 T-005 美术复评。

## 1. 配置与场景

- `project.godot`
  - `run/main_scene="res://scenes/battle.tscn"`；旧的 `scenes/art_preview.tscn` 保留作 T-002 美术预览。
  - viewport 1080×2400；窗口 override 540×1200；`stretch/mode=canvas_items`、`aspect=keep`；
    `run/max_fps=60`；vsync 0；GL Compatibility；纹理过滤线性（非像素风）。
  - 竖屏锁定；默认标题页，不自动开战。
- `scenes/battle.tscn`：单节点 `Battle`（Node2D），全部由 `scripts/battle.gd` 程序化构建世界与 UI。
- 摄像机：无 Camera2D，背景/单位用 1080×2400 设计坐标；屏幕震动只移动 `world`（≤3px、0.16s）。

## 2. 架构

```
Battle (Node2D, scripts/battle.gd)
├─ World (Node2D)
│  ├─ Background (bg_back/mid/fg + 漂浮余烬，慢视差)
│  ├─ Ground (目标环、地面预警由 VFX 池绘制)
│  ├─ Units (角色/Boss/敌人 Sprite2D + 阴影 + 单位血条 + 名字/宗主旗 + “!”)
│  ├─ Fx (VFX 对象池 + 投射物池 + 地面预警)
│  └─ Floating (8 个飘字 Label 池)
└─ CanvasLayer(5) → HUD / Title / Result
BattleSim (RefCounted, scripts/battle_sim.gd)  ← 纯逻辑，无 Node
```

- **BattleSim**：所有数值/AI/技能/波次/Boss/胜负/托管/倍速；以 0.05s 上限分步推进，可在 headless 里
  用固定种子跑完整局。Battle 每帧 `sim.tick(delta)`，取 `sim.take_events()` 驱动视图与 HUD。
- **事件总线**（sim → view）：`attack`、`cast_start`、`skill_impact`、`damage`、`heal`、`shield`、
  `hit`、`telegraph`、`ground_burn`、`fuse_start/explode`、`windup`、`shoot`、`boss_spawn/cast`、
  `unit_died`、`shake`、`report`、`result`、`wave_warning`、`spawn`、`wipe_pending`。
- **确定性**：`RandomNumberGenerator.seed = seed_value`；伤害 ±5% 均走同一 RNG；工具可用
  `debug_start(seed)`、`debug_advance()` 复现。重开/托管再战递增种子（base + run_index×17）。
- **Capture 模式**：`set_capture_mode(true)` 关闭 `_process` 实时推进；工具调用
  `advance_capture(dt)`/`debug_advance(seconds, step)` 手动步进，保证截图/GIF 可复现。
  `Engine.max_fps=0` 仅在 capture/perf 工具中设置。

## 3. 数据表（`data/`，全部 JSON，可热改）

- `units.json`：allies[] / enemies[] / boss。
  - ally 字段：`id, display_name, role, level, star, captain, max_hp, atk, armor_pct,
    attack_interval_sec, range_m, move_speed_mps, skill_id, power_display, formation_norm,
    display_h, pivot_y, portrait/avatar/card/skill_icon, accent`。
  - enemy 字段：`max_hp, atk, armor_pct, attack_interval_sec, range_m, move_speed_mps, anim2,
    windup_sec/keep_min_m`（蛛）、`fuse_sec/blast_radius_m`（炭傀）、`display_h/pivot_y`。
  - boss：`skills.molten/pulse/core` 的全部数值与首次施放时间。
- `skills.json`：`id, owner_id, display_name, cooldown_sec, cast_sec, range_m, target_rule,
  auto_policy, effects[], vfx, icon, ui_desc`。MVP 仅 `greedy_on_cd`。
- `waves.json`：`id, number, at_sec, telegraph_sec, spawns[{enemy_id,count,slots_norm,
  interval_sec}], boss`。当前 5 波：0/12/26/40/52s。
- `stage_1_7.json`：`time_limit_sec=90`、`wave_ids`、`seed=20261128`、展示战力 12,480/9,760、
  境界文案、`best_time_key`。
- `ui_text.json`：全部固定中文文案与战报模板（避免散落硬编码）。
- 坐标：设计像素；1m=60px（`BattleSim.M`）。战斗区 x 70–1010、我方 y 950–1780、敌方 y 470–1770。
  我方阵位按屏幕比例 `formation_norm`（沈 42%/68.3%、岑 58%/70.2%、桑 50%/72.1%）。

## 4. 战斗规则

### 4.1 索敌/移动/攻击

- 我方：沈/岑找最近敌人（10m 索敌半径≈620px）；桑普攻灵矢打最近敌人，治疗由技能负责；
  无敌人时回阵位。到射程后停下按 `attack_interval` 普攻。目标死亡下一 tick 重选。
- 敌方：最近我方；沈的嘲讽（仅非 Boss）2.5s 强制改目标；Boss 优先沈，否则最近。
- 蚀脉蛛：保持 4–6.5m；<4m 后撤、>6.5m 前压；0.4s 前摇后发射 900px/s 弹道（命中才结算）。
- 炭傀：进入 1.2m 开始 1.2s 引信（脉冲 VFX + “!”）；提前击杀则不爆；爆炸 2.2m/260 后自身死亡。
- 熔壳蜥：慢速重甲近战；Boss：1.0m/s 走向沈，2.0m 内普攻。
- 同队软分离 36px；逐帧 O(n²)，单位 ≤17（14 敌上限 + Boss + 3 我方）。
- 未实现 brief 的 0.15s 受击硬直与 0.08s 血条闪白（见 §11）。

### 4.2 三个技能（greedy_on_cd）

| 技能 | 拥有者 | CD | 施法 | 效果 | 自动条件 |
| --- | --- | --- | --- | --- | --- |
| 烬壁 | 沈 | 12s | 0.3s | 护盾 900（4s）+ 自身 5m 内非 Boss 嘲讽 2.5s + 减伤 30%（3s） | CD 好即放（自身永远合法） |
| 流火符 | 岑 | 9s | 0.3s | 选最密簇主目标；3m 内最多 3 敌各 420 + 灼烧 60/s×3s（无视护甲） | CD 好且 7m 内有敌 |
| 回春引 | 桑 | 14s | 0.3s | 最低 HP 队友 +700、清灼烧；全员满血则 350 护盾（4s） | CD 好即放（满血会转盾） |

- 施法开始时锁定主目标/进入 CD；0.3s 后结算；施法者死亡取消。主目标死亡则岑在结算时改选最近合法敌。
- 护盾先吸收伤害，减伤随后乘算；护盾/减伤到期清零。灼烧 0.5s 一跳（30/跳，合并显示）。
- 嘲讽不作用于 Boss（brief §3.3）。Boss 施法期间不普攻；50% 炉心裂若撞上另一个施法，会延迟到当前施法结束再触发。
- 回春引“治疗最低 HP”按 HP 比例选择；治疗量取缺口与 700 的小值。

### 4.3 波次/Boss/胜负

- 波次：at_sec 先播 1.0s（Boss 1.2s）地面预警 → 到点从上方 slots 生成；W4 两只炭傀间隔 0.4s；
  同屏活敌 ≤14，超出则 pending 1s 重试；Boss 生成不受普通上限限制。
- Boss：HP 8500 / ATK 180 / 攻速 1.667s / 护甲 15%；登场 1.2s 咆哮（不动）。
  - 熔核坠：首次 5s 后、CD 11s；1.8s 预警（半径 3.2m），520 伤害 + 4s 火地（80/s，每 0.5s 跳）。
  - 脉爆：首次 8s 后、CD 15s；1.2s 预警（4m），320 + 1.5m 击退；任何我方在 4.5m 内才触发。
  - 炉心裂：HP ≤50% 一次，1.5s 咆哮，召 2 灰魇 + 攻速 +20%（间隔 /1.2）；不无敌。
- 胜利：所有波次（含 Boss 波）已生成 + 场上无活敌；同帧计时归零时优先胜利。
- 失败：90s 到且仍有活敌；或全员倒地，延迟 1.5s 展示。
  - **2026-11-28 修复**：调试时间跳转曾使“计时到 0 且无活敌”误判胜利；现已要求
    `_all_waves_spawned()` 才允许超时胜利，正常时间轴不受影响。
- 计时：sim 时间随倍速加速；结算/失焦暂停时停止。托管倒计时使用真实时间（不随倍速），失焦暂停。

### 4.4 自动 / 手动 / 托管 / 倍速

- 默认自动 ON：技能 CD 好即按上表贪心释放；普攻始终自动。
- 自动 OFF（托管 OFF）：普攻继续；点卡释放（`sim.cast_skill` 返回 0=成功 / 1=无合法目标 /
  2=冷却或施法中 / 3=倒地 / 4=自动 ON 被拦）。UI 对应 toast：冷却/无目标/倒地/自动施放中。
- 托管 ON：强制自动 ON；胜利后结果层显示 3s 倒计时自动再战（返回山门可取消）；失败不自动。
  托管 ON 时点“自动”会同时退出托管与自动（把操作权交回玩家）。
- 倍速：×1/×2 只缩放 sim 时间/冷却/波次，不缩放 UI/VFX/托管倒计时；按钮为 ×1/×2 两种贴图。
- 重开：`sim.reset()` 清空实体/计时/冷却/波次/投射物/火地/事件；保留自动/托管/倍速开关；
  种子递增，避免完全相同序列（仍可 QA 复现）。

## 5. 视图与 UI

### 5.1 世界

- 背景：T-002 三层 1080×2400；中/前景慢视差；22 个程序化余烬。
- 单位：T-002 2048 战斗图集帧（idle 4 / attack 4；炭傀用 fuse 4）；Boss 用 768×2 idle/cast 独立表。
  `Sprite2D.centered=false`，`offset=(-cell/2, -cell*pivot_y)`，显示高度 238/228/232（我方）、
  224/196/188/212（敌）、420（Boss）；脚底 pivot 0.969/0.953/0.961。
- 排序：`z=100+foot_y/10`；VFX 400；单位血条 600；名字/宗主旗 610；飘字 800。
- 单位血条：MiniBar 自绘（纹理 frame + region 裁切 fill + 护盾叠图）；我方 120×12、敌 96×10；
  Boss 顶部 HUD 520×18。卡片 HP 160×14 同步。
- 目标环：沈当前目标脚下 44px `icon_target`（脉冲）；Boss 无额外环（顶部血条+名字）。
- 预警：warn_circle 循环至持续时间，缩放 = 半径px/128；波次落点 1.5×/Boss 1.9×；火地 0.28 alpha。
- 屏幕震动：≤3px、0.16s，仅移动 world。

### 5.2 顶部 HUD（1080 基准）

- 头像 96 @ (48,96)；境界 chip 190×56；战力 12,480；中关卡牌 320×142；计时炉火刻度 300×22 + 32px 数字。
- 右敌头像/「蚀灵 · 炼气六层」/9,760；Boss 血条 520×18 + 26px 名字（Boss 登场才显示，死亡隐藏）。
- 计时 ≤15s 换 danger 贴图并变红；不靠颜色单一区分（数字也在变）。

### 5.3 中部 / 底部

- 战报条 (48,1840,984,100)：最新 30px + 上一条 21px + 右侧波次/首领标签；系统战报替代聊天。
- 操作 (1950)：托管 120×88、自动 120×88、×1/×2 112×88、返回 88×88；全部 ≥88×88 触控。
  自动 OFF 用 auto_off 暗底 + “手动”；ON 用 auto_on 琥珀 + “自动”。
- 三卡 (2050)：300×260，x=62/390/718；头像框→头像、名字 30、定位 20、Lv 24、五火点 20、
  HP 160×14、技能图标 50、冷却环 58、技能名 20、冷却 18、宗主印 50（仅沈）。
  冷却：暗罩 0.12–0.32 + 剩余秒数 + 橙色弧；就绪薄荷；倒地整卡去色 + “倒地”，仍可点但只提示。
- 布局审计：`audit_layout()` 检查可见 Control 是否越出 1080×2400、固定宽度 Label 是否截断、
  非禁用按钮是否 <88×88；smoke 在标题/战斗/结算三态均为 0 越界、0 截断、min 88。

### 5.4 标题 / 结算

- 标题：T-002 Logo 800×400 + “试玩版 · 原创演示” + 下地宫 480×150 + 操作提示 + 最佳时间 + IP 声明。
- 结算：自绘 `ui_panel_ink` 9-slice 900×960 @ (90,620)，不受 T-002 结算图烘焙时间限制。
  - 胜利：图标/标题「炉火不熄」/通关 mm:ss/新炉火时计或最佳/存活/托管倒计时/再战/返回山门/
    下一关禁用占位（“试玩版止步 1-7”）。
  - 失败：「灯火黯灭」/时限耗尽或全员倒地/提示/再战/返回山门；无托管自动再战。
- 最佳时间：`user://shijinxing_best_time_1_7.txt`；胜利且更优时更新。

## 6. 对象池 / 资源

- **单位帧**：2048 战斗图集（AtlasTexture）+ Boss 2 张 768×2 独立表；无逐帧文件加载。
- **VFX 池**：8 组 × 8 帧；剑弧/符火/治疗/护盾/受击/死亡/预警/引信。
  - 每组 6 个 Sprite2D（warn_circle 10 个以覆盖波次落点+Boss 预警），additive 材质用于
    剑弧/符火/治疗/护盾/受击/死亡；warn/fuse 用 mix。
  - 单次播放按 fps 走 8 帧；循环预警带 ttl，alpha ≤0.75；同一时刻大量预警会复用最旧实例。
    （T-002 manifest 建议 warn ≤6；本 pass 为可读性用到 10，720 实测仍 113 FPS，见 §9。）
- **飘字池**：8 个 Label；普攻白 46 / 技能橙 54 / 治疗薄荷 40 / 我方受伤红 40 / 灼烧 34；
  0.55s 上浮 48px；超过 8 个复用最旧。
- **投射物池**：12 个径向光点 Sprite2D，按 sim.projectiles 同步。
- **UI**：T-002 的卡框/按钮/血条/图标/计时/印章/宗主旗等独立 PNG；字体 OFL Noto 子集。
- **字体**：`assets/fonts/*.otf` 531 字形；T-003 在 `tools/art_gen/build_fonts.py` 增加运行时文案
  补充字符并重跑；新增文案若含未收字需重跑，否则 Godot 回退系统 CJK。
- **未使用的 T-002 资产**：`ui_overlay_victory/defeat.png`（烘焙固定时间）、UI 1024 图集（本实现用
  独立 PNG 更直观）、部分装饰；保留未删，供 P1/复评。

## 7. 截图 / 视频 / 性能工具

- `tools/screenshot_battle.gd`：1080×2400 SubViewport + 720×1600 SubViewport
  （`size_2d_override=1080×2400`、`size_2d_override_stretch=true`，等价 canvas_items 缩放）。
  真实 GPU；固定种子/时间点；输出 11 张 PNG。标题前会清 `user://` 最佳时间以得到干净截图。
- `tools/gif_battle.gd`：540×1200 SubViewport（override 1080×2400），12fps 固定步进：
  - intro 12s：x1、自动 OFF、第 ~1.83s 点岑灼卡（脚本在目标进入 7m 时触发）。
  - boss 13s：先无渲染快进到 55s，再 ×2 步进；覆盖 Boss 登场/50%/胜利。
  - 帧由 ffmpeg 编码 MP4/GIF（540×1200 MP4；432×960 GIF）。
- `tools/perf_battle.gd`：真实 GPU offscreen，Boss 阶段，60 帧预热后按 8s 墙钟采样；输出
  avg FPS、P95 帧时、最慢帧对应 min FPS、draw calls 均值/峰值。
- `tools/balance_sim.gd`：headless 5 局固定种子；输出胜负/时长/伤害/技能/召唤。
- `tools/smoke_cultivation.gd`：真实场景 + UI 快照 + 布局审计 + 模拟单测 + 5 局平衡；
  末行 `CULTIVATION_SMOKE_OK`。

## 8. 调参与证据

### 8.1 初始与调整

- 初始按 brief 基线（我方 ATK 120/210/90、Boss HP 10000）跑 5 局：**3/5 胜**，胜局 86.5–86.9s，
  2 局超时。根因：有效 DPS ~400，低于 brief §7.2 的 500–650；Boss 阶段约 33s。
- 一次合并调整（**未按 brief 的单变量顺序**，已在交付中标注）：我方 ATK → 150/260/115，
  Boss HP → 8500（-15%）。5 局 → **5/5 胜，77.87/77.87/78.53/78.53/77.87s**，中位 78.53；
  每局击杀 19、技能 20、召唤 2，均有惊无险（存活 3/3）。
- 若 QA 复测仍偏慢/偏快，建议按 brief 的单变量顺序再调：Boss HP ±10% → 回春 CD ±2s →
  波次间隔 ±3s；数据表可热改。

### 8.2 验收日志

- `docs/smoke_T-20261128-003.log`：真实 GPU，111 PASS + `CULTIVATION_SMOKE_OK`。
- `docs/balance_T-20261128-003.log`：5 局明细 + `BALANCE_SUMMARY wins=5/5`。
- `docs/perf_T-20261128-003.log`：720/1080 实测。
- `docs/console_headless_T-20261128-003.log` / `docs/console_gpu_T-20261128-003.log`：0 ERROR。
- 截图/视频清单见 README §4。

## 9. 性能实测（Intel HD 6000 / OpenGL 4.1 / 真实 GPU offscreen）

| 视口 | 平均 FPS | P95 帧时 | 最慢帧→min FPS | draw calls 均值/峰值 |
| --- | --- | --- | --- | --- |
| 720×1600（canvas 1080×2400） | **113.5** | **13.52ms** | **41.6** | 188.3 / 207 |
| 1080×2400 | **75.6** | **20.39ms** | **28.4**（单帧） | 186.6 / 199 |

- 方法：Boss 阶段、60 帧预热、8s 墙钟采样；模拟步进 1/60；vsync 关闭、`Engine.max_fps=0`（仅工具）。
- 结论：720p ≥30 有充足余量；1080p 平均/P95 达标，但存在一次慢帧（min 28.4）。
- **draw calls ~188** 高于 brief §9.1 的 ≤80 提案；主要来自 HUD/卡/文字与单位血条。若 QA 要求，
  后续可合并 UI 图集/文字批处理或降低血条刷新；当前帧率未受影响。
- 项目默认窗口 540×1200 的实际负载低于以上两项；720/1080 数字是较保守的画布分辨率证据。

## 10. 测试覆盖（111 checks）

- 启动/标题：标题层、三卡、宗主印唯一、0 越界/0 截断、720 为 1080 的精确 2/3。
- 自动战：W1 生成/存活/索敌/前压/伤害/击杀/自动技能/灼烧；计时 x1。
- 手动：自动 OFF 标签、无目标拒绝、烬壁释放/护盾、卡点释放回春引、冷却 toast、自动 OFF 期间无自动施法。
- 自动/托管：切回自动、托管强制自动、托管中按自动退出双开。
- 倍速：x1≈1s、x2≈2s、按钮文案。
- Boss：52s 生成、顶部血条/名字、50% 核心召唤、暂停计时。
- 胜负：胜利/托管 3s 自动再战/失败（超时）/重开全量重置/倒地卡。
- 单测：W1–W3 敌种、Boss 召唤、unit_died、全灭 1.5s 失败；5 局平衡。
- 布局：标题/战斗/结算三态 0 越界、0 固定宽度截断、min button ≥88×88。
- 真实 GPU console：启动/截图/GIF/性能工具均未见 SCRIPT ERROR/ERROR。

## 11. 已知偏差 / 工程取舍

1. **数值**：ATK 与 Boss HP 相对 brief 调整；未做单变量调参；H2（手动比自动快 ≥3s）未做人类测试。
2. **受击反馈**：用 hit_spark + 飘字 + 血条同步，未做 0.15s 硬直/0.08s 白闪；Boss 脉爆有击退。
3. **桑小满**：普攻为伤害灵矢；治疗由回春引承担（brief AI 文字有两种读法；按 §7.2 的 HPS 预算选择）。
4. **warn_circle 池** 10 个（T-002 manifest 建议 6），用于波次落点 + Boss 预警并存；性能仍达标。
5. **draw calls** ~188（brief 提案 ≤80）；未做 UI 合批。
6. **9:19.5** 未截图；`aspect=keep` 预期 ≤14px 留边、不裁切；如需硬证据，T-004 可加 1080×2340 视口截图。
7. **结果层** 未使用 T-002 的烘焙结算图（固定 01:12 文案），改 9-slice + 动态文本。
8. **标题 Logo** 自带深色矩形底；属 T-002 资产，未重绘。
9. **音频/聊天/1-8/×3/养成** 均 P1，未做；无战斗内暂停按钮（仅失焦暂停；返回=直接放弃）。
10. **Boss 核心** 若撞上其他施法会延迟触发（不打断），不是 bug；已在 §4.3 记录。
11. **字体**：新增文案必须重跑 `build_fonts.py`；当前运行时文案 0 缺字。
12. **QA/美术复评** 未进行；本文与截图不构成放行。

## 12. 交接建议

- **T-004 QA** 优先验证：A1 自动 5 次（已给 seed/日志）、A2 托管（可看 `11_trust_result` + smoke）、
  A3 自动/手动、A4 倍速、A5 三卡、A6 重开、A7 720/9:19.5、A8 可读性、A9 FPS（已给 perf 方法）、
  A10 稳定性、A11 IP、A12 时长。
- **T-005 美术** 优先看：Boss 剪影/VFX 遮挡（本 pass 已把普攻/技能 VFX 缩小约 40–60%）、
  三卡对比、720 缩略、标题底、IP 近似。
- **P1 工程**：音频、UI 合批/draw calls、9:19.5 视口、命中白闪/硬直、暂停按钮、1-8、本地假聊天、
  低特效开关、最佳时间/存档扩展。

---

## 13. T-004 QA 结论（2026-11-28 · game-qa-lead）

- **REJECT（不可放行）**：P1 `QA-P1-VFX-01` —— 标题→战斗/重开后 `_clear_battle_view()` 清空 `vfx_active`，`_play_vfx()` 不再回填，`_tick_view()` 只遍历 `vfx_active`；所有 VFX 冻结首帧、ttl 到期不隐藏。复现：`godot --path . -s tools/qa_probe_vfx.gd`（`after_title_enter_vfx_active=0`、2s 后 warn `t=0.0/active=true/visible=true`）。详见 `docs/qa-T-20261128-004.md` §5。
- 其余实测：自动 5/5 胜 77.87–78.53s；QA 122 checks（真实 GUI/实时托管/暂停/重开）；smoke 111 checks `CULTIVATION_SMOKE_OK`；720 avg 112.0 / P95 14.15ms、1080 avg 77.0 / P95 19.41ms（稳定轮）；0 ERROR/WARNING；1080/720/9:19.5 布局通过。
- 复测入口：`tools/qa_probe_vfx.gd` + `tools/qa_acceptance.gd` + `tools/smoke_cultivation.gd` + `tools/perf_battle.gd`；修复后由 T-004 复测再交 T-005。

---

*T-20261128-003 · 2026-11-28 · game-engineer*

---

## 14. T-005 美术复评结论（2026-11-28 · game-art-director，独立）

- **REJECT（不可外放）· 6.8/10**：报告 `docs/art-review-final-T-20261128-005.md`；证据 `docs/art_review_T-20261128-005/`。
- **P0**：`QA-P1-VFX-01` 仍未修复；本轮只读复跑 `tools/qa_probe_vfx.gd` → `after_title_enter_vfx_active=0`、hit 1s 后 `t=0.0/active=true`、warn 2s 后 `t=0.0/visible=true`。抽帧同一星爆 2.5s→11.5s、Boss 0.5s→8.0s 不消失。
- **P1**：①单位叠压/名牌碰撞（36px 软分离 vs 160–180px 精灵宽，敌方血条与沈铭牌同高）；②明度分离不足（ΔL*：沈 +10.7、Boss +7.8、熔壳蜥 +5.6、炭傀 +0.7）；③命中星爆单星 172×104px、两星并排 272px 且为通用 8 角星，脱离余烬语言；④标题 Logo alpha 中心 239、角 16、透明像素 0%，首屏可见硬矩形底。
- **已量化通过项**：三主角剪影 IoU 0.630–0.742；UI 文本对比 5.1–16.6:1；Boss 血条 fill/empty 3.10:1；按钮 ≥88×88；720 无溢出。
- **参考图限制**：附件 `.cc-connect/attachments/img_1795869267260_0.jpg` 已不在磁盘，像素级 IP 近似 NOT ASSESSED；按 brief §1.2 抽象边界评估，未复制参考素材。
- **复审条件**：修 P0（全池 tick/回填）→ 落 P1（扇开/铭牌、明度/rim、hit_spark、Logo alpha）→ 重跑 probe/122 checks/smoke/perf → 重出 1080/720/9:19.5 截图与 10s MP4 → 独立复审。预计 7.5–7.8。
