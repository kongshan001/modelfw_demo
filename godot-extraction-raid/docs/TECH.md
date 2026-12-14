# TECH · 残响中继站 / Afterwave Relay

> 任务：T-20261214-002（初版）+ T-20261215-004（follow-up：2D SDF 手电筒 + 软阴影潜行视野）
> 引擎：Godot 4.6 stable / GDScript / GL Compatibility / 逻辑画布 1280×720
> 说明：本文以源码为准；所有美术为程序化原创，无第三方运行时依赖。`asset_ids=[]`，`tech_refs=[GT-T01]`。

## 1. 分层与文件

```
main.gd                 应用状态机；基地/行动/结算；HUD/背包/结算接线；光照 shader 参数（SDF/暮色 A/B + F/F2/F3）；demo API
├─ sdf_field.gd         2D SDF 距离场生成（墙/掩体/箱矩形 → 384×240 EDT 纹理）+ CPU 安全圆步进可见度（纯 RefCounted）
├─ game_state.gd        跨局数据：回响点、器材柜、3 项升级、统计；user:// JSON（纯 RefCounted）
├─ raid_rules.gd        单局规则：5:00 计时、激活、撤离进度、超时（纯 RefCounted）
├─ inventory.gd         6×4 背包数据（纯 RefCounted）
├─ items.gd             9 类战利品、稀有度/价值/占格/堆叠、箱子权重（纯逻辑）
├─ station_map.gd       地图数据/碰撞/静态美术/灯光锚点/LOS 工具
├─ player.gd            CharacterBody2D；输入、hitscan、换弹、冲刺、绘制
├─ enemy.gd             3 archetype + FSM + 视野遮挡 + 前摇/血条/闪白
├─ enemy_bullet.gd      手动步进弹丸（墙体射线 + 线段-圆命中）
├─ loot_chest.gd        确定性掉落、按住 E 搜索、剩余物资
├─ extraction_zone.gd   撤离圈状态、脉冲、倒计时环
├─ pickup.gd            丢弃后的地面拾取
├─ fx.gd                曳光/粒子/浮字/环/弧/残影（单节点池）
├─ hud.gd               HUD、小地图、撤离倒计时、受击红边（20Hz 重绘）
├─ backpack_panel.gd    6×4 背包面板（Tab 暂停世界）
├─ base_screen.gd       行动大厅（简报/器材柜/升级/部署；全自绘 UI）
├─ result_screen.gd     成功/失败结算
├─ crosshair.gd         屏幕准星（每帧，后坐力扩散）
├─ ui_theme.gd          色板/系统 CJK 字体/切角面板/文本/条形
└─ item_art.gd          9 个原创矢量物品图标
shaders/sdf_flashlight.gdshader 2D SDF 安全圆 Ray Marching + k·h/t 软阴影手电 + 灯池/暮色/调试视图（默认）
shaders/dusk_overlay.gdshader   旧单 pass 暮色 + 3 灯池 + 径向光 + 瞄准锥 + 扫描带（F2 A/B 保留）
```

`game_state.gd`、`raid_rules.gd`、`inventory.gd`、`items.gd` 不依赖场景树，可被 headless 工具直接实例化。

## 2. 应用状态机（main.gd）

```
BOOT ──> BASE ──(部署)──> RAID ──(撤离成功 / 阵亡 / 超时)──> RESULT
          ^                                                │
          └──────────────── 返回基地 (ESC / 按钮) ──────────┘
                              │
                              └── 再次部署 (Enter / 按钮) ──> RAID
```

| 状态 | 内容 | 输入 |
| --- | --- | --- |
| `base` | `base_screen`：简报、器材柜、升级、回响点；无世界 | 鼠标点击；Enter/Space 部署 |
| `raid` | `RaidWorld`（地图/玩家/敌人/箱子/撤离点/FX）+ HUD + 准星 + 背包 | 键鼠；背包打开时 `get_tree().paused = true` |
| `result` | 冻结的 `RaidWorld` + `result_screen` | 鼠标；Enter 再次部署；Esc/Tab 返回基地 |

- `main.process_mode = ALWAYS`，`world.process_mode = PAUSABLE`；打开背包时暂停世界（`ui_layer` / `main` / 背包面板为 ALWAYS，仍能响应 Tab/I/Esc）。
- 行动开始：`rules.reset()`、`inventory = 6×4 + 初始凝胶`、生成 9 箱 / 8 敌 / 玩家 / 撤离点 / 相机（zoom 1.25）/ FX。
- 行动结束：`raid_active=false`、`world.process_mode=DISABLED`、玩家控制关闭、HUD/准星隐藏、显示结算。
- 成功：`state.transfer_loot(inventory.entries)` → 回响晶片换回响点、器材入库（满则溢出折现）、清空背包、记录 `extractions`。
- 失败：`state.lose_run(inventory.entries)` → 返回遗失摘要、清空背包、记录 `deaths`；器材柜/回响点/升级不动。
- 相机：跟随 `player + aim_dir * 26`，指数平滑（`1 - exp(-7.5·dt)`），zoom 1.25，limits 80/80/2320/1420；震屏 `trauma²` 叠加正弦，实时衰减 1.5/s。

### 2.1 Demo / 验收 API

`main.gd` 暴露给截图/视频/autoplay/smoke 的方法（只用于验收与媒体，不替代正常键鼠路径）：

`demo_use_save_path`、`demo_reset_state`、`demo_seed_state`、`demo_start_raid`、`demo_finish`、`demo_set_god`、`demo_freeze_rules`、
`demo_set_manual_interaction`、`demo_teleport`、`demo_move`、`demo_aim_at`、`demo_clear_aim`、`demo_fire_at`、`demo_set_crosshair`、
`demo_open_backpack`、`demo_close_backpack`、`demo_get_backpack`、`demo_add_loot`、`demo_add_demo_loot`、`demo_prompt`、
`demo_search_chest`、`demo_force_extraction_progress`、`demo_set_enemy_alert`、`demo_stage_combat`、`demo_loot_setup`、`demo_extraction_setup`、
`demo_get_mode/state/inventory/rules/player/enemies/chests/extraction/result/base_screen/result_screen`。

## 3. 单局规则（raid_rules.gd）

| 项 | 值 |
| --- | --- |
| 行动总时长 `RAID_TIME` | 300 秒（05:00） |
| 撤离激活时间 `UNLOCK_TIME` | 90 秒（01:30） |
| 撤离激活条件 2 | `chests_searched >= 2`（首次搜完箱子计数） |
| 撤离圈内滞留 `EXTRACT_HOLD` | 3.0 秒 |
| 超时 | `elapsed >= 300` → `finished=true, success=false, reason="超时"` |

`tick(delta, in_zone)` 返回 `{activated, extracted, timeout}`：推进时间 → 激活判定 → 圈内累加 / 圈外清零 → 3 秒成功 / 300 秒超时；已结束不再改变结果。`register_chest_search()` 返回“是否因此激活”。

## 4. 玩家（player.gd）

| 项 | 值 |
| --- | --- |
| HP | 100 |
| 移动速度 | 212 px/s |
| 冲刺 | 560 px/s，0.16 s，冷却 1.0 s，无敌 0.18 s |
| 受击无敌 | 0.40 s |
| 弹匣 / 备弹 | 12 / 84 |
| 射击间隔 | 0.135 s（按住左键连发） |
| 换弹 | 1.25 s，R 触发；空弹匣开火自动触发；备弹不足按剩余装填 |
| 伤害 | `17 + 3 × damage_level`（17–26） |
| 命中 | hitscan 射线，mask `1|4`（世界+敌人），最远 980 px；`exclude=[self]` |
| 瞄准 | `get_global_mouse_position()`；demo 用 `aim_override` |

- 输入：`Input.is_physical_key_pressed`（WASD/方向键/Shift/E）；鼠标左键 `Input.is_mouse_button_pressed`；`flashlight_on` 默认 true（F 切，见 §17）。
- 后坐力 `recoil` 0→1 后 7.5/s 衰减：枪身后移 3.5px + 准星扩散 + 相机微震。
- 信号：`fired(from,to,hit_kind)`、`hurt(amount)`、`died`、`dashed(from,dir)`、`reload_started`、`reloaded`、`notify`。
- 碰撞：layer 2，mask 1|4，半径 11。绘制：影子、腿摆、背包、手臂、躯干（胸口薄荷条）、头/护目镜、脉冲发射器、枪口焰、换弹进度环、无敌/受击环、冲刺残影。

## 5. 敌人（enemy.gd）

### 5.1 数据

| archetype | HP | 速度 | 侦测（×0.86） | 攻击 | 前摇 | 冷却 | 弹速 | 备注 |
| --- | ---: | ---: | ---: | --- | ---: | ---: | ---: | --- |
| `hound` 拾音猎犬 | 58 | 126 | 255 → 219 | 近战 14（≤50px） | 0.45 | 1.0 | — | 直冲；硬直 0.17 |
| `gunner` 调频哨兵 | 72 | 94 | 350 → 301 | 单发 9（≤400px，保持 ~245） | 0.58 | 1.55 | 610 | 横移；硬直 0.17 |
| `warden` 主控守夜人 | 185 | 102 | 430 → 370 | 三连发 8×3（间隔 0.12s，≤390）/ 近战 18（≤56） | 0.50 | 2.0 | 670 | 精英；硬直 0.10；半径 15 |

### 5.2 FSM

```
PATROL ──看见玩家──> ALERT(0.38s) ──> CHASE ──(射程/冷却/视线)──> ATTACK(前摇→命中/发射)
  ^                                   │                              │
  │                                   └──丢失视线 3.2s──> PATROL      │
  └──────────────── STAGGER(0.10–0.17s，被命中) <────────────────────┘
                                                         DEAD(0.55s 淡出后清理)
```

- **PATROL**：在 2–4 个巡逻点之间以 0.55× 速度走动，到点等待 1.15 s。
- **ALERT**：停下、`!` 图标 + 扩散环、面向玩家；0.38 s 后进入 CHASE。
- **CHASE**：近战直冲；远程保持 `keep_range` 并横向绕行（每 1.6 s 换向）；被挡时 ±0.85 rad 侧向避障 0.45 s。
- **ATTACK**：前摇期间不移动；远程画红色瞄准线 + 枪口亮点，近战画红色扇形；前摇结束才造成伤害/发射（远程发射时仍校验距离与 LOS）。
- **STAGGER**：被命中打断，硬直 + 击退（猎犬/哨兵 130，守夜人 60）。
- **DEAD**：碰撞层清零、0.55 s 淡出、`queue_free()`，`killed(pos, archetype)`。
- **视野遮挡**：`_can_see_player()` = 距离 ≤ `effective_detect_range()`（`detect × 0.86`，玩家关手电再 ×0.55）+ 物理 LOS `MapScript.has_los` + SDF 软影可见度 `≥ 0.35`（见 §17）。
- **警觉传播**：main 收到 `alerted` 后把 260px 内仍在 PATROL 的友军置为 ALERT（1.4× 时长），不再二次广播。

### 5.3 视觉反馈

- 前摇：瞄准线/扇形、枪口亮点随进度变大；`!` + 脉冲环；血条（巡逻辑不显示，警觉/追击/受击后显示，守夜人常显）；命中闪白 0.14 s 覆盖主体多边形；击破：扩散环 + 飞溅粒子 + `击破 +1` 浮字 + 震屏。

## 6. 物品与掉落（items.gd）

### 6.1 数据表

| id | 名称 | rarity | value | stack_max | grid | kind | 备注 |
| --- | --- | ---: | ---: | ---: | --- | --- | --- |
| `echo_chip` | 回响晶片 | 0 | 22 | 8 | 1×1 | currency | 撤离自动换回响点 |
| `medgel` | 急救凝胶 | 0 | 26 | 3 | 1×1 | consumable | 使用 +45 HP |
| `copper_coil` | 漆包铜线 | 0 | 36 | 5 | 1×1 | material | |
| `vacuum_tube` | 真空管 | 1 | 78 | 3 | 1×1 | material | |
| `cell_pack` | 镉镍电池组 | 1 | 88 | 2 | 1×1 | material | |
| `tape_reel` | 母带磁带 | 1 | 96 | 3 | 1×1 | material | |
| `scope_mini` | 便携示波器 | 2 | 168 | 1 | 2×1 | material | |
| `signal_core` | 蓝色信号芯 | 2 | 232 | 2 | 1×1 | material | |
| `master_plate` | 主控母盘 | 3 | 470 | 1 | 2×2 | material | |

稀有度颜色：普通 `#9aa6c4` / 精良 `#5fe3c0` / 稀有 `#ffb86b` / 绝密 `#ff7aa8`。

### 6.2 箱子掉落

每次 `roll_chest(rng, tier)` 抽 2–3 次，按权重选 id：权重 `[普通箱, 精英箱]` = 回响晶片 26/16、急救凝胶 15/10、漆包铜线 24/15、真空管 14/17、电池组 10/14、母带磁带 8/13、便携示波器 4/10、信号芯 2/8、主控母盘 1/5。数量：2–5 / 1–2 / 1–3 / 1–2 / 1 / 1–2 / 1 / 1 / 1。精英箱若最高稀有度 < 2 则追加 1 个蓝色信号芯。同 id 合并。确定性种子 = `index * 6151 + tier * 257 + 43`（index 从 0 → 传入 `index+1`）。

## 7. 背包（inventory.gd / backpack_panel.gd）

- 网格 6×4 = 24 格；条目 `{id, count, x, y}`；支持 1×1 / 2×1 / 2×2。
- 堆叠：先补已有未满堆叠，再按行优先找第一个能放下整个占位矩形的空位新开堆叠；超容量返回实际放入数。
- `add_loot` 返回 `{added: {id:count}, missed: [{id,count}], added_total, missed_total}`；箱子保留 `missed`。
- `use_at` 仅消耗品（+45 HP）；`drop_at`/`remove_at` 整组或部分移除。
- 面板：方向键/WASD 移动选中格、鼠标点击选中、`U/Enter` 使用、`X/Delete` 丢弃、`Tab/I/Esc` 关闭；右侧详情（大图标、名称、稀有度、占格、单价、持有/堆叠、描述、按钮）；底部已用格/携带价值/提示。
- 打开时 `get_tree().paused = true` 且隐藏准星；丢弃生成 `Pickup`（0.6 s 后可拾取，30px 内自动拾回；满包留地）。

## 8. 搜箱与撤离

### 8.1 搜箱

- 9 个箱子：A 播音室 2（1 精英）、B 器材库 3（1 精英）、C 电池仓 2、D 塔基机房 2（1 精英）。
- 玩家距箱 ≤68 px 且按住 E：`search_tick(delta, inventory)`；0.85 s；松手/走远/换目标 `cancel_search()`。
- 完成：`add_loot` 把能放下的放入背包；`first=true` → `rules.register_chest_search()`（第 2 箱激活撤离点）；空箱提示“空补给箱”；装不下提示“背包已满 · 箱内还剩 N 件”。
- 箱子有 StaticBody2D 碰撞（28×18，layer 1），可挡子弹/移动/视野。

### 8.2 撤离

- 升降台 `Rect2(1130, 1226, 200, 140)`（南侧）；未激活：锁图标 + “未激活 · 等待信号”；激活：薄荷青脉冲 + 扩散环 + 倒计时环。
- 玩家在圈内且激活：`rules.progress` 按帧累加；HUD 顶部（计时器下方）显示 “撤离中 x.x / 3.0 秒” 进度条；离开清零。
- 3 秒完成 → `_finish_run(true, "撤离成功")`；HUD 常驻提醒仅在已激活且不在圈内时显示。

### 8.3 结算转移（game_state.gd）

1. `transfer_loot(entries)`：回响晶片 → `credits += count × 22`；其它物品 `_add_to_warehouse`（同 id 先补堆叠直到 `stack_max`，每条目占 1 格，直到 `stash_capacity()`）；放不下部分按面值计入 `overflow_credits`；清空背包；`record_run(true)`；`save()`。
2. `lose_run(entries)`：返回 `{lost, lost_count, lost_value}`；`record_run(false)`；`save()`；不改仓库/回响点/升级。
3. `sell_warehouse()`：全部按单价换回响点并清空。

## 9. 持久化（game_state.gd）

| 升级 | 最大等级 | 效果 | 价格 |
| --- | ---: | --- | --- |
| `stash` 器材柜扩容 | 3 | +6 格/级（20→38） | 110 / 210 / 350 |
| `medgel` 急救凝胶配额 | 3 | 每局初始 +1（1→4） | 70 / 150 / 250 |
| `damage` 发射器校准 | 3 | 伤害 +3/级（17→26） | 130 / 230 / 370 |

存档路径 `user://afterwave_save.json`（版本 1）：

```json
{
  "version": 1,
  "credits": 750,
  "warehouse": [{"id": "tape_reel", "count": 2}, {"id": "scope_mini", "count": 1}],
  "upgrades": {"stash": 1, "medgel": 1, "damage": 0},
  "stats": {"runs": 7, "extractions": 5, "deaths": 2}
}
```

- 读取使用 `JSON.new().parse()`（避免坏档在控制台打印引擎 ERROR）；非字典/损坏 → `load_save()` false 并重置为空档。
- 校验：未知 id 丢弃、数量/堆叠截断、升级 0..3、仓库按容量截断；直接覆盖写（非原子）。

## 10. 地图（station_map.gd）

- 世界 2400×1500；可玩区域 `Rect2(120,120,2160,1260)`；外圈墙 80..2320 / 80..1420；相机 limits 80/80/2320/1420。
- 结构墙 **33** 块 + 掩体/家具 **20** 个（全部 StaticBody2D RectangleShape2D，layer 1）：
  - A 播音室 `Rect2(224,204,512,352)`：S 门 x430..510、E 门 y320..400；桌、书架；2 箱（1 精英）。
  - B 器材库 `Rect2(1564,204,592,372)`：W 门 y300..380、S 门 x1760..1840；3 个集装箱 + 木箱；3 箱（1 精英）。
  - C 电池仓 `Rect2(224,944,552,372)`：N 门 x430..510、E 门 y1080..1160；2 排电池架、立柱；2 箱。
  - D 塔基机房 `Rect2(1644,964,492,332)`：N 门 x1850..1930、W 门 y1080..1160、S 门 x1790..1870；天线基座、机柜 ×2；2 箱（1 精英）。
  - 中庭：发射塔基座 `Rect2(1110,640,140,110)`；4 段隔断墙 + 7 个木箱 + 花坛。
- 玩家出生 `(300, 760)`；撤离 `Rect2(1130,1226,200,140)`；6 个灯光锚点（`LAMPS`）。
- 3 种敌人共 8 只：猎犬 4 / 哨兵 3 / 守夜人 1，各自 2–4 个巡逻点（smoke 断言出生点、巡逻点、箱子、撤离中心全部无碰撞）。
- 静态美术全部 `_draw()` 程序化（地砖网格、大分区、色块、路径条、房间纹理与编号、墙体阴影/侧面/顶面/接缝、掩体 7 种样式、升降台警示斜纹、灯柱）。运行期由 `main._bake_map_visual()` 渲染到 2400×1500 的 SubViewport 并烘焙为单个 `ImageTexture`（Sprite2D）；headless 或失败时回退到实时绘制节点。

## 11. 渲染、暮色 shader 与性能

### 11.1 单 pass shader（shaders/dusk_overlay.gdshader）

> T-20261215-004 起默认光照切换为 `shaders/sdf_flashlight.gdshader`（见 §17），本 shader 保留并以 F2 A/B 切换。

CanvasLayer(3) 全屏 ColorRect，低于 UI 层(10)：

- 3 个最近灯池（`lamp0/1/2_uv`，半径 0.34，强度 0.72）+ 玩家径向光（0.03→0.30，0.62）+ 瞄准锥（dot 0.58→0.94，0.55）+ 激活撤离点光（0.30，0.5）。
- `darkness = 0.46` 蓝紫遮罩；暗角 0.30；缓慢上移的信号扫描带（0.035）+ 屏幕颗粒（0.028，暗处）；**无纹理采样**。
- 每帧 `main._update_lighting()` 用 `camera.get_screen_center_position()` 与 `vis = VIEW_SIZE / camera.zoom` 把世界坐标换算为 UV（zoom 1.25）。

### 11.2 绘制批处理

- 地图：1 个预烘焙 Sprite2D（替代 ~100+ 绘制命令）。
- HUD：20 Hz 重绘（`_accum >= 0.05`）；小地图直接由 `STRUCT_WALLS/COVERS` 缩放绘制；准星独立每帧节点。
- 背包/大厅/结算：仅输入、悬停、状态变化时重绘（大厅 `_process` 约 5 Hz 刷新信标脉冲）。
- 实体裁剪：敌人/箱子按距相机中心 880px 每 0.12 s 切换 `visible`（AI/物理照常）。
- 弹丸/粒子/FX：单节点数组池 `_draw`。

### 11.3 实测（1280×720，vsync off，Intel HD 6000，loadavg 5.24）

| 场景 | avg FPS | P50 ms | P95 ms | P99 ms | 1% low | draw calls |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 行动（8 敌，staged 交火 + 弹丸 + 暮色 shader + HUD） | **52.88** | 18.42 | **27.71** | 31.75 | 30.66 | avg 186.7 / max 217 |
| 行动大厅（简报/器材柜/升级/背景动画） | 80.16 | 7.80 | 32.43 | 33.97 | 27.86 | 402 |

- 目标 avg ≥ 30 FPS 且 P95 ≤ 33.33 ms → 通过。原始 JSON：[perf.json](perf.json)。
- 说明：共享 macOS 主机，外部负载会影响瞬时值（采样时 loadavg 5.24）；基地 draw calls 高（大量文字/面板），但帧时间充足。`static_memory` 182.3 MB，`node_count` 116。

## 12. 测试与工具

### 12.1 `tools/smoke_extraction.gd`（headless，286 项，0 failures）

覆盖：
1. **物品/掉落**：9 类字段/稀有度/占格/kind、消耗品治疗、货币、多格、颜色命名；同种子一致；普通箱结构；精英箱 39 样本保底。
2. **背包**：24 格、堆叠拆分、2×1/2×2、首格搜索、满包拒绝、部分 `add_loot`+missed、使用/不可使用/丢弃/部分移除/越界/未知 id。
3. **补给箱**：进度、取消、完成发放、first、再搜、空箱、满背包留箱、确定性。
4. **规则**：90s 激活、1.5s 进度、离开清零、重新累计 3s 成功、结束后不变、2 箱激活、300s 超时、force_progress。
5. **状态/存档**：基础值、价格、扣款升级、满级、容量/凝胶/伤害、未知升级、转移/货币/入库/溢出折现、读档一致、阵亡不动仓库、回收、坏档安全。
5b. **SDF/软阴影纯逻辑（T-20261215-004 新增 31 项）**：62 障碍（33 墙+20 掩体+9 箱）、k/步数/半角/射程 clamp、画质预设、SDF 384×240 网格/纹理/构建耗时、墙/掩体/箱内负距离与空地正距离、R8 量化步长、可见度（同点 1 / 开阔 1 / 穿墙 0 / 墙内起点 0 / 基座遮挡 0 / 擦角半影 0.142）、k=6/12/24 单调性、低画质 192×120 重建。
6. **整场景**：启动基地；真实鼠标点击回收/升级/部署；9 箱/8 敌/3 类/4 区；地图出生点/巡逻点合法性；真实 D/W 移动；Shift 冲刺；鼠标左键射击/后坐力；R 换弹/空弹自动换弹/备弹不足；hitscan 命中/闪白/STAGGER/粒子/击破/清理；隔墙视野遮挡；ALERT→CHASE；友军警觉传播；丢失视线回巡逻；哨兵弹丸命中与 HUD 红边；猎犬近战伤害与无敌帧；精英三连发定义+前摇；Tab/I 暂停与恢复、方向键选择、U 使用凝胶、X 丢弃→地面拾取→0.6s 自动拾回；真实按住 E 搜箱与提示；demo 搜第二箱激活撤离；站入 3 秒撤离→结算成功→读档一致；Enter 再次部署→阵亡结算→ESC 回基地；升级后再次部署携带 2 凝胶、伤害 20。
7. **SDF 手电/潜行集成（T-20261215-004 新增 45 项）**：默认 SDF 模式与 shader 绑定、旧 dusk shader 保留、默认 k/steps/cone 参数、F 键开关手电（HUD/shader/播报同步）、开灯 220px 可见 vs 关灯侦测 ×0.55 不可见、擦角半影（SDF vis<0.35）隐身且去 SDF 后可见、F2 A/B、F3 四态调试、参数上下限 clamp 与 uniform 同步、low/medium 画质重建与耗时、进入哨兵视线 seen/暴露条 ≥0.6 同步。

末行：`EXTRACTION_SMOKE_OK checks=286 failures=0`。

> 说明：T-20261215-004 同时在 smoke/autoplay 的 `_key`/`_mouse_left` 辅助函数补了 `Input.flush_buffered_events()`，消除 `Input.parse_input_event` 偶发晚一帧导致的既有 flaky（3 连跑 286/286）。

### 12.2 `tools/screenshot_extraction.gd`

1280×720 SubViewport（真实 GPU）9 张：01 基地、02 地图、03 搜箱、04/04b 交火、05 背包、06 撤离、07 成功结算、08 阵亡结算。末行 `EXTRACTION_SHOTS_OK count=9`。

### 12.3 `tools/autoplay_extraction.gd`

真实窗口 1280×720：点击部署 → 按住 E 搜 2 箱 → staged 交火 + 真实按住左键射杀 2 敌 → Tab 背包暂停/恢复 → 升降台 3 秒撤离 → 结算 → ESC 回基地 → 读档一致。20 项全过，`EXTRACTION_AUTOPLAY_OK`。

### 12.4 `tools/capture_extraction.gd`

`--fixed-fps 30`，300 帧（10 s）1280×720 JPEG → `/tmp/extraction_frames`：基地 → 移动 → 搜箱 → 交火 → 背包 → 撤离 → 结算成功。ffmpeg 编码 MP4（1.43 MB）+ GIF（6.19 MB）。输出 `EXTRACTION_VIDEO_FRAMES_OK frames=300`。

### 12.5 `tools/perf_extraction.gd`

vsync off、预热 2s、采样 10s、逐帧 `Time.get_ticks_usec()` 统计 avg/P50/P95/P99/1% low、draw calls、对象、节点、内存、loadavg → `docs/perf.json`。

## 13. 复用与新做

### 复用（仅抽象结构与验收思路；来自 `godot-fog-harbor` T-20261121-026 与 playbook GT-T01）
- 纯 RefCounted 逻辑层划分（`game_state / inventory / raid_rules / items`）与确定性掉落种子；
- demo API 驱动截图/视频/自动演示/测试的工具形态；SubViewport 预烘焙静态地图 + headless 回退；单 pass 全屏光照 shader 而非 Light2D 多 pass；系统 CJK `SystemFont` 方案；HUD 降频重绘 + 实体离屏裁剪；headless smoke + 真 GPU 截图 + 30fps 源帧采集 + 性能探针的验收套件结构。

### 新做（本项目原创）
- 游戏名/世界观/文案：**残响中继站 · Afterwave Relay**（第七中继站、回收员、回响点、器材柜、升降台、9 类电台/器材主题战利品、3 种守卫命名与描述）；
- 视觉系统：紫调暮色 + 薄荷青 + 奶油文字的色板、八角切角面板/按钮/网格、基地暮色塔台插画背景、结算双栏卡片、HUD 版式、小地图、9 个原创矢量图标、暮色 shader（无纹理采样，灯池 + 瞄准锥 + 扫描带 + 颗粒）、相机 zoom 1.25、玩家/敌人矢量造型（猎犬三角机甲、哨兵碟形天线、守夜人六边形重甲）；
- 地图：2400×1500 的 4 房 + 中庭 + 南侧升降台布局（33 墙 + 20 掩体 + 6 灯 + 4 搜刮区）；
- 数值与规则：300s / 90s / 2 箱 / 3s / 0.85s；9 物品表与权重；3 敌人参数、前摇/硬直/三连发、友军警觉传播 260px；3 升级价格与上限；20 格起始器材柜；
- 反馈层：后坐力位移 + 准星扩散、命中闪白、命中飞溅粒子（绯红+白点）、击破环+浮字、冲刺残影、受击红边、相机 trauma 震屏、撤离顶部倒计时面板。

`asset_ids=[]`（无外部资产）。`tech_refs=[GT-T01]`（流程/验收门禁）。

## 14. 已知风险 / 后续

- 共享主机负载会压低 FPS（T-20261214-002 采样 loadavg 5.24 → avg 52.88 / P95 27.71 ms；T-20261215-004 新增 SDF 手电后 loadavg 6.57 → avg 51.04 / P95 28.46 ms）。
- 无音频；无触控/手柄；系统字体依赖（Linux/Windows 需有 CJK 字体）。
- 默认光照为 `sdf_flashlight.gdshader`（屏幕空间 SDF 手电 + 软阴影，可遮挡；F2 可切回旧 `dusk_overlay` 伪光照）；灯池/撤离光仍不投影，只做衰减叠加。
- 敌人无寻路网格，凹角依赖侧向避障；只有一张手绘布局地图；SDF 距离场基于固定地图矩形，换图需重建（`demo_rebuild_sdf`）。
- 存档非原子写；坏档按空档启动（不丢文件但清数据）。
- 基地界面 draw calls 402（文字/面板多），帧率仍充足；后续可做文字缓存。

## 15. 模型实测记录（T-20261214-002）

- **模型路由依据**：worker 环境 `ANTHROPIC_BASE_URL=https://api.deepseek.com/anthropic`、`ANTHROPIC_DEFAULT_SONNET_MODEL=deepseek-flash[1m]`、`ANTHROPIC_DEFAULT_HAIKU_MODEL=deepseek-flash[1m]`；`task.json` 的 `model="deepseek-flash"`；`docs/model-evals/deepseek-latest.md` §5.1 说明 `deepseek-flash` 自 2026-12-14 起由 **DeepSeek-V4.1-Flash-1214** 提供服务（未钉版本 → 自动路由）。本次未改模型名。
- **耗时**：任务目录创建 2026-12-14 23:18 CST；首次读上下文 23:19:37；最终验收 23:40:03；文档落盘 23:42（约 **24 分钟** 墙钟）。
- **返工 / 失败计数（共 6 轮，无崩溃/无构建失败）**：
  1. 首次导入：`main.gd` 1 处 Parse Error（`p_uv` 为 Variant 推断）→ 显式类型标注；同轮 `hud.gd` 3 处 `cp/ep/pp` Variant 推断在首轮 smoke 编译时暴露 → 修复。
  2. 首轮 smoke（117 项 19 失败）：4 项由 `hud.gd` 编译失败连锁；5 项为本测试期望/构造错误（背包堆叠算术、满包构造、撤离测试顺序）；3 项产品/工具问题：命中敌人不产生飞溅粒子（补 hit burst）、`JSON.parse_string` 对坏档打印 ERROR（改 `JSON.new().parse()`）、headless `Input.parse_input_event` 鼠标坐标被窗口缩放 20× 导致点击失效（测试改用 `root.push_input(ev, true)` 本地逻辑坐标）。
  3. 首轮截图目检：镜头 1:1 角色偏小 → zoom 1.25 + shader UV 换算；背包打开时准星压在面板上 → 打开背包隐藏准星；撤离提示/播报/撤离圈文字重叠 → 撤离倒计时改到计时器下方 + 圈内收起常驻提示 + 简化圈内文字；结算“返回基地”误用主按钮样式（深字深底）→ 修正；staged 敌人站位落在中庭基座与隔断墙上 → 重排；搜索/战斗/撤离截图残留顶部播报 → 截图工具清空。
  4. 视频首版：300 帧结束时仍停在撤离倒计时（进度注入太晚）→ 改在 f=252 注入 2.5s，结果页从 ~f267 显示约 1.1s；GIF 首版 9.63 MB > 8 MB → 改 800 宽 / 10fps / 128 色 = 6.19 MB。
  5. smoke 退出泄漏警告：纯逻辑测试创建的 4 个 `Chest` Node2D 未 `free()` → 补 `free()`，输出 0 warning。
  6. 地图布局静态推演：修正了 3 处会擦墙/穿柱的巡逻路线与 1 个箱子位置，smoke 断言 9 箱/8 敌出生点、全部巡逻点、玩家出生点、撤离中心均无碰撞。
- **结论**：单轮从零建项目（代码约 4.6k 行 + 工具/文档）；首版可运行率为 0（2 个文件解析失败）→ 3 轮内到 210/210 smoke 与 0 ERROR；主要坑仍是 Godot 4.6 的 `:=` Variant 推断、headless 输入坐标缩放、以及无纹理全屏 shader 的可见尺寸换算，与模型能力无直接冲突。详见 `docs/iteration`（[迭代记录.md](迭代记录.md)）。

## 16. 变更记录

见 [迭代记录.md](迭代记录.md)；验收原始输出见 [verification.txt](verification.txt)；性能见 [perf.json](perf.json)。

## 17. T-20261215-004：2D SDF 手电筒 + 软阴影潜行视野

> 来源拆解见 [参考拆解.md](参考拆解.md)（视频 BV1EmCfztE8J / 课程页 stealth-soft-shadows，2026-12-15 访问）。

### 17.1 算法与实现

1. **距离场 `scripts/sdf_field.gd`（纯 RefCounted）**
   - 障碍 = `STRUCT_WALLS` 33 + `COVERS` 20 + `CHESTS` 9 个 28×18 矩形 = **62**；栅格中心落入矩形即标记障碍。
   - `build(res=384×240, world=2400×1500)`：对障碍/空地各做一次二维可分欧氏距离变换（Felzenszwalb-Huttenlocher，行→列），得到障碍外正距离、障碍内负距离（世界像素）；耗时 `build_ms` 记录（smoke 322ms / 独立 357ms / perf 采样 755ms，loadavg 6.57）。
   - 编码：RGBA8 `R = clamp(0.5 + d/(2·MAX_DIST),0,1)`（`MAX_DIST=256px`，量化步长 2.0px；G=|d|/MAX_DIST，B=墙内标记，A=255）；`ImageTexture` 线性过滤、clamp。
   - `sample(pos)` 双线性（与 GPU 一致）；`visibility(ro, light_pos, k=12, steps=32)` 与 shader 同构：起步 8px、`h<2px→0`、`res=min(res,k·h/t)`、`t += clamp(h·0.85, 3, maxDist-t)`。
   - 画质预设 `QUALITY`：low 192×120/16 步、medium 384×240/32 步（默认）、high 512×320/48 步；`clamp_k [2,48]`、`clamp_steps [8,64]`、`clamp_cone_half [0.15,1.2]`、`clamp_cone_range [120,900]`。

2. **Shader `shaders/sdf_flashlight.gdshader`（canvas_item 全屏叠加，单 pass）**
   - 每像素世界坐标 `p = view_center + (UV-0.5)*view_span`（`view_span=1280×720/zoom`）；墙内 `sdf_at(p)<=0` 直接无光。
   - 光锥：`spot_cone`: `smoothstep(cos(half), cos(half*0.52), dot(dir,aim))` × `1/(1+d²·2.6/range²)`，`half=0.60 rad`、`range=500px`；`flash_on=0` 时锥消失。
   - 软阴影：仅当 `cone>0.002 || halo>0.006` 才步进（`raymarch_vis`：`march_steps` 默认 32，上限 64；`t0=8px`、`ε=2px`、`最小步 3px`、`安全系数 0.85`；`res=min(res,k·h/t)`，默认 `k=12`，撞墙返回 0）。
   - 合成：近身光晕 `halo=exp(-plen/100)·(0.45·flash_on+0.10)·(1-smoothstep(120,200,plen))`；`beam=cone·vis`；`illum = 3 灯池(0.72) + beam·2.6 + halo·vis·1.6 + 撤离光`；`dark = darkness(0.70)·(1-clamp(illum))`；光色 `beam_color(1.0,0.86,0.64)`，暖色混合 + `wash=0.30·warm`；保留原暗角(0.30)/扫描带(0.035)/颗粒(0.028)。旧 `dusk_overlay` 以 `F2` A/B 保留，两套材质共用 `lighting_layer`。
   - 调试 `debug_mode`（F3 循环）：0 正常 / 1 SDF 距离场等值线（`cos(d·0.09)` 同心环 + 玩家标记）/ 2 360° 软阴影可见度（灰白=亮，暗=遮蔽，叠暖色光锥）/ 3 原始光锥与半影（`beam_color·(cone·2.15+halo)·vis`）。

3. **玩法结合**
   - `F` 开关手电（`player.flashlight_on`，默认开）；关闭后仅近身微弱光晕；`enemy.effective_detect_range() = detect×0.86×(0.55 if 关灯 else 1.0)`。
   - `enemy._can_see_player()` = 有效射程内 + 物理 LOS + `has_clear_sight()`：CPU `sdf_field.visibility(player, enemy, 12, 32) >= HIDE_THRESHOLD(0.35)`；半影擦角（如 vis=0.142）即隐身。`main` 在 `start_raid` 给每个敌人挂 `sdf_field`。
   - HUD 左上新增潜行面板：`手电 ● 开/○ 关 [F]`、`潜行 · 隐蔽/警戒/暴露` 与暴露条（`main._update_stealth` 每帧：`enemy.target_visible→1.0`，ALERT/CHASE/ATTACK→0.55，PATROL 在有效射程+LOS+sdf vis 内按距离 0.15–0.5；`move_toward(3.0/s)`）；debug 视图时顶部显示 `调试视图：… [F3]`。
   - `F2` A/B 光照模式；`F3` 调试视图（自动回到 SDF 模式）。

4. **demo/验收 API 新增**：`demo_toggle_flashlight/demo_set_flashlight/demo_get_flashlight`、`demo_toggle_lighting_mode/demo_set_lighting_mode/demo_get_lighting_mode`、`demo_cycle_debug/demo_set_debug/demo_get_debug_mode`、`demo_get_sdf_field/demo_get_sdf_build_ms/demo_rebuild_sdf`、`demo_set_sdf_params/demo_get_sdf_params`（clamp + uniform 同步）、`demo_set_quality`、`demo_get_stealth`。

### 17.2 关键参数（实测口径）

| 参数 | 值 |
| --- | --- |
| 距离场 | 384×240（low 192×120 / high 512×320）；`MAX_DIST=256px`；62 障碍；构建 ≈0.32–0.76s |
| 软阴影 | `k=12`（clamp 2–48）；`steps=32`（clamp 8–64）；`t0=8px` / `ε=2px` / `min_step=3px` / `safety=0.85` |
| 手电 | `half=0.60 rad`（34.4°，全张角 68.8°）；`range=500px`；`darkness=0.70` |
| 潜行 | 关灯侦测 ×0.55；半影隐身阈值 `vis<0.35`；暴露条 0–1 |
| 调试/AB | F3 四态；F2 切换 `sdf_flashlight` ↔ `dusk_overlay` |

### 17.3 性能（1280×720，vsync off，Intel HD Graphics 6000）

| 场景 | avg FPS | P50 ms | P95 ms | P99 ms | 1% low | draw calls | loadavg |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| 行动（staged 交火 + SDF 手电软阴影 32 步） | **51.04** | 18.54 | **28.46** | 36.82 | 25.93 | avg 200.2 / max 230 | 6.57 |
| 父任务基线（旧 dusk，无纹理步进） | 52.88 | 18.42 | 27.71 | 31.75 | 30.66 | avg 186.7 / max 217 | 5.24 |

- 结论：较父任务 avg −3.5%（51.04 vs 52.88），P95 +0.75ms（28.46 vs 27.71），仍满足 avg ≥30 FPS 且 P95 ≤33.33ms（loadavg 更高 6.57）；draw calls +13.5（HUD 潜行面板 + 手电镜头小圆）。
- 优化：光晕限制在 200px 内并带渐隐窗；仅光锥/光晕区域步进（`need_ray`）；`steps` 动态循环；距离场预计算纹理代替每步解析 SDF；低画质 16 步/192×120 可再降负载。
- 完整数据：[perf.json](perf.json)；原始日志：[verification.txt](verification.txt)。

### 17.4 工具与媒体

- `tools/smoke_extraction.gd`：286 项（新增 76 项）；`tools/screenshot_extraction.gd`：9 张（新光照下重拍）；`tools/autoplay_extraction.gd`：20 项。
- `tools/screenshot_stealth.gd`：12 张 1280×720（`docs/shots/stealth_01..12_*.png`：光束/墙角半影/关灯/SDF 调试/可见度调试/原始光锥/A-B 暮色/潜行暴露/潜行隐蔽/交火/k48 vs k6）。
- `tools/capture_stealth.gd`：300 帧 / 30fps / 10s → `docs/stealth_demo.mp4`（1.51 MB）+ `docs/stealth_demo.gif`（720 宽 / 10fps / 96 色 / 5.87 MB）。
- 回归修正：`smoke_extraction.gd`/`autoplay_extraction.gd` 的 `_key`/`_mouse_left` 后加 `Input.flush_buffered_events()`，消除 headless 输入事件晚一帧的偶发失败（不影响断言强度）。
