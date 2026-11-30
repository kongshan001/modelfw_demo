# GT-G03 · 修仙 auto-battler + 宗门 Hub：逻辑/视图分离与竖屏 UI

- 领域：gameplay · auto-battler / 场景 Hub
- 引擎/版本：Godot 4.6 stable · GL Compatibility · 720×1600 / 1080×2400（9:19.5）
- 来源任务：
  - auto-battler：T-20261128-001（designer brief）→ T-20261128-002（artist）→ T-20261128-003（engineer）→ T-20261128-004（QA，REJECT）→ T-20261128-005（AD 复评，REJECT 6.8/10）
  - 宗门 Hub：T-20261129-007（brief）→ T-20261129-008（美术/UI pass）→ T-20261129-009（可玩实现）→ T-20261129-010（QA）→ T-20261129-011（美术复评）
- 状态：**auto-battler 可玩，QA/AD REJECT；Hub 美术/UI pass 已交付，不是可玩版本**
- 适用：竖屏 auto-battler/放置战斗；需要自动+手动+托管+倍速、3 人小队/Boss/波次/三选一、逻辑/视图分离、111 项 smoke + 122 项 QA；或 2.5D 宗门 Hub 的场景/UI/VFX 预览。
- 不适用：需要联网/抽卡/养成/多关卡/音频的项目（本切片明确不做）；Hub 的交互/数值/存档尚未实现（T-009）。

## 1. 问题

竖屏 auto-battler 容易把战斗逻辑写进 Node/UI，导致无法 headless 平衡、无法复用截图/视频规则、无法稳定回归；美术/UI pass 又容易做成“静态好看但不可玩”。需要：`BattleSim`（RefCounted，无 Node）承载规则 + 独立视图；Hub 用 2.5D 原创资产 + 明确 UI 合同，把“可领取/红点/无死按钮”写成规格。

## 2. 方案 / 公式 / 参数

### 2.1 auto-battler 架构

- `BattleSim`（`RefCounted`，无 Node）：实体/冷却/波次/投射物/火地/事件；固定 `1/60` 步进；5 局平衡、111 项 smoke、截图/视频共用同一套规则。
- 数据表全 JSON、可热改：
  - `units.json`：allies[]/enemies[]/boss；字段含 `max_hp/atk/armor_pct/attack_interval_sec/range_m/move_speed_mps/skill_id/formation_norm/display_h/pivot_y/portrait...`。
  - `skills.json`：`cooldown_sec/cast_sec/range_m/target_rule/auto_policy/effects/vfx/icon`；MVP 仅 `greedy_on_cd`。
  - `waves.json`：5 波 0/12/26/40/52s；`at_sec/telegraph_sec/spawns[{enemy_id,count,slots_norm,interval_sec}]/boss`。
  - `stage_1_7.json`：`time_limit_sec=90`、seed=20261128、展示战力 12,480/9,760；`ui_text.json` 固定中文文案。
  - 坐标：设计像素，1m=60px；战斗区 x 70–1010，我方 y 950–1780、敌方 y 470–1770；阵位按屏幕比例 `formation_norm`（沈 42%/68.3%、岑 58%/70.2%、桑 50%/72.1%）。
- 规则：我方找最近敌人（10m 索敌≈620px）；蜘蛛保持 4–6.5m、0.4s 前摇、900px/s 弹道；炭傀 1.2m 内 1.2s 引信、2.2m/260 爆炸；Boss 8500 HP/180 ATK/1.667s/15% 护甲；熔核坠 1.8s 预警/520+火地、脉爆 1.2s/320+击退、50% 炉心裂召 2 灰魇+攻速 +20%。
- 技能：烬壁 CD12/护盾900(4s)+嘲讽2.5s+减伤30%(3s)；流火符 CD9/3m 内最多 3 敌各 420+灼烧 60/s×3s；回春引 CD14/最低 HP+700/满血转 350 护盾。
- 自动/手动/托管：默认自动 ON（CD 好即贪心释放）；手动点卡返回 0–4 状态 + toast；托管强制自动 ON、胜利后 3s 自动再战；倍速 ×1/×2 只缩放 sim 时间/冷却/波次，不缩放 UI/VFX/托管倒计时。
- 重开：`sim.reset()` 清空实体/计时/冷却/波次/投射物/火地/事件；保留自动/托管/倍速；种子递增。

### 2.2 auto-battler 性能与验收

- 720×1600（canvas 1080×2400）：**113.5 FPS / P95 13.52ms / min 41.6 / dc 188.3/207**。
- 1080×2400：**75.6 FPS / P95 20.39ms / min 28.4（单帧）/ dc 186.6/199**。
- 方法：Boss 阶段、60 帧预热、8s 墙钟采样；sim 1/60；vsync off、`Engine.max_fps=0`（仅工具）。
- `CULTIVATION_SMOKE_OK` 111 checks；QA 122 checks（真实 GUI/实时托管/暂停/重开）；5/5 胜 77.87–78.53s；0 ERROR/WARNING。
- QA REJECT 的 P1：`QA-P1-VFX-01` 标题→战斗/重开后 `_clear_battle_view()` 清空 `vfx_active`，`_play_vfx()` 不回填，`_tick_view()` 只遍历 `vfx_active`，所有 VFX 冻结首帧；复现 `tools/qa_probe_vfx.gd`（`after_title_enter_vfx_active=0`，2s 后 warn `t=0.0/active=true/visible=true`）。
- AD 6.8/10 REJECT：P0 VFX 未修；P1 单位叠压/名牌碰撞、ΔL* 沈 +10.7/Boss +7.8/炭傀 +0.7、命中星爆 172×104/272px、标题 Logo 硬矩形底；已过：三主角剪影 IoU 0.630–0.742、UI 文本 5.1–16.6:1、按钮 ≥88×88、720 无溢出。

### 2.3 宗门 Hub 美术/UI pass（T-20261129-008）

> 注意：`godot-cultivation-sect-hub/` 当前在工作区中**未跟踪**；T-20261129-009（可玩实现）仍 **queued**。本节路径/数字来自工作区文档，归档前需 T-009 提交。可链接的 brief 是 `docs/design/cultivation-sect-hub-brief.md`（T-20261129-007）。

- 1080×2400 设计 / 720×1600 / 1080×2340；Godot 4.6 GL Compatibility；2D 手绘式 2.5D 资产（不是运行时 3D，也不是 Tripo/Blender）。
- 场景：清晨回焰坪；远山雾、石坪、两段台阶、火盆/夯土/苔痕、暖光；5 建筑 + 烬鲤池 + 长明灯台 + 22 件道具；9 角色 ×4 帧 idle + 9 ×256 头像。
- UI：顶部恰好 5 项（境界/灵石/香火/战力/灵潮）、右侧仅 1 个“事务”、1 条任务横幅、4 个等权底部导航、可收起聊天；全屏红点恰好 3 个且只标“可领取”；深色墨漆高对比 UI；9-slice + 128px 图标 + 字体 OFL 子集（410 字形）。
- 交互合同：每个可见可点元素必须 `action_id`；禁用项 `disabled_reason` + toast；无死按钮；顶部资源/头像/灵潮不是按钮。
- 资产：`tools/art_gen/` Pillow+NumPy 程序化；`ASSETS_VERIFY_OK files=182 checks=987`；无 JPG/参考素材；字体 OFL。
- 性能（工作区记录）：720×1600 **133.1 FPS / 7.51ms / P95 11.56ms**；1080×2400 **95.3 FPS / 10.49ms / P95 16.54ms**；draw calls 130；headless 预览 0 error。
- 已知偏差：brief 建议 3渲2，本 pass 选择 2D 手绘 2.5D（可直接 Y-Sort，不跑运行时 3D）；名牌 26px（brief 32px）需 T-009 重排；draw calls 130 → 建议图集降到 ≤100。

### 2.4 复用建议

- auto-battler：先写 `BattleSim` + JSON 数据 + 111 smoke，再做视图/UI；手动/托管/倍速/胜负/重开都要进 smoke；QA 用独立探针抓运行期对象池 bug。
- Hub：先写 brief/UI 合同/红点规则，再画资产；每个可点元素 `action_id`；美术 pass 不冒充可玩；QA/复评独立。

## 3. 参考实现

| 文件 | 作用 |
| --- | --- |
| [`godot-cultivation-autobattler/scripts/battle_sim.gd`](../../../godot-cultivation-autobattler/scripts/battle_sim.gd) | 无 Node 战斗模拟、实体/技能/波次/投射物/事件 |
| [`godot-cultivation-autobattler/scripts/battle.gd`](../../../godot-cultivation-autobattler/scripts/battle.gd) | 视图/UI/VFX/输入接线 |
| [`godot-cultivation-autobattler/data/`](../../../godot-cultivation-autobattler/data) | units/skills/waves/stage/ui_text JSON |
| [`godot-cultivation-autobattler/tools/smoke_cultivation.gd`](../../../godot-cultivation-autobattler/tools/smoke_cultivation.gd) | 111 checks |
| [`godot-cultivation-autobattler/tools/qa_acceptance.gd`](../../../godot-cultivation-autobattler/tools/qa_acceptance.gd) / [`qa_probe_vfx.gd`](../../../godot-cultivation-autobattler/tools/qa_probe_vfx.gd) | 122 checks / VFX 池探针 |
| [`godot-cultivation-autobattler/tools/perf_battle.gd`](../../../godot-cultivation-autobattler/tools/perf_battle.gd) | 720/1080 性能 |
| [`godot-cultivation-autobattler/docs/TECH.md`](../../../godot-cultivation-autobattler/docs/TECH.md) | §2–§14 架构/规则/性能/QA/复评 |
| [`godot-cultivation-autobattler/docs/qa-T-20261128-004.md`](../../../godot-cultivation-autobattler/docs/qa-T-20261128-004.md) | QA REJECT / VFX P1 |
| [`godot-cultivation-autobattler/docs/art-review-final-T-20261128-005.md`](../../../godot-cultivation-autobattler/docs/art-review-final-T-20261128-005.md) | 6.8/10 REJECT |
| [`docs/design/cultivation-sect-hub-brief.md`](../../../docs/design/cultivation-sect-hub-brief.md) | Hub brief（T-20261129-007） |

Hub 工程路径（未跟踪，待 T-009 提交）：`godot-cultivation-sect-hub/docs/ART_HANDOFF.md`、`docs/ART_MANIFEST.md`、`docs/迭代记录.md`、`README.md`。

## 4. 性能与证据【事实】

| 项目 | 视口 | avg FPS | P95 | 最低 | draw calls | 来源 |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| auto-battler | 720×1600（canvas 1080×2400） | **113.5** | 13.52ms | 41.6 | 188.3/207 | T-20261128-003 / TECH §9 |
| auto-battler | 1080×2400 | **75.6** | 20.39ms | 28.4（单帧） | 186.6/199 | 同上 |
| Hub 美术预览 | 720×1600 | 133.1 | 11.56ms | — | 130 | T-20261129-008 工作区记录（未跟踪） |
| Hub 美术预览 | 1080×2400 | 95.3 | 16.54ms | — | 130 | 同上 |

- auto-battler：111 smoke / 122 QA；5/5 胜 77.87–78.53s；0 ERROR/WARNING；QA/AD 均 REJECT（VFX P1/P0 未修）。
- Hub：`ASSETS_VERIFY_OK files=182 checks=987`；headless 预览 0 error/exception；真实 GPU 截图/GIF/MP4；不是可玩版本。
- 注意：Hub 数字来自未跟踪工作区，归档前以 T-009 提交为准。

## 5. 坑 / 限制

1. **逻辑/视图不分离**：战斗规则写进 Node/UI 后无法 headless 平衡/复用；`BattleSim` 是正例。
2. **对象池运行期 bug**：静态资产检查 120 项通过，QA 的 VFX 池探针才发现每次开局 VFX 冻结；必须有运行期探针。
3. **数值合并调整**：ATK 150/260/115 + Boss HP 8500 是一次合并调整，未按单变量；复测要回到单变量。
4. **性能好≠视觉过**：720 113.5 FPS 仍被 AD 6.8 REJECT；P0 未修不签样。
5. **竖屏布局**：720×1600 是 1080×2400 的精确 2/3；9:19.5 未截图，`aspect=keep` 预期 ≤14px 留边。
6. **Hub 不是可玩版**：`preview.tscn` 无按钮/无 `action_id`/无状态；T-009 必须新建 `hub.tscn`/玩法脚本/`data/*.json`。
7. **Hub 名牌/拥挤**：26px 名牌、8 NPC + 22 道具容易遮建筑；需要重排/删重复道具。
8. **UI draw calls**：auto-battler ~188、Hub 130，均高于某些 brief 提案；需要 UI 图集/文字批处理。
9. **Hub 未跟踪**：不要把工作区数字当已归档证据；T-009 提交后再同步 `game-tech` 链接。

## 6. 复用 checklist

- [ ] 先写 `BattleSim`（RefCounted，无 Node）+ JSON 数据表；固定 1/60。
- [ ] 自动/手动/托管/倍速/胜负/重开/种子全部进 smoke；5 局平衡固定种子。
- [ ] QA 用独立探针抓对象池/UI/VFX 生命周期，不只静态检查。
- [ ] 数值调参按单变量；记录每步 5 局结果。
- [ ] 竖屏按 720×1600 / 1080×2400 / 9:19.5 三档验证；布局 0 越界/0 截断。
- [ ] Hub 先写 brief/UI 合同/红点规则；每个可点元素 `action_id`；美术 pass 不冒充可玩。
- [ ] UI 资产用 9-slice + 图集 + OFL 字体子集；新增文案重跑子集。
- [ ] 性能/视觉/QA 独立签字；P0 未修不签样。

## 7. 许可 / 来源

- 玩法/数值/角色/场景/UI/VFX：本项目原创（拾烬行 IP，项目自有）；参考视频只研究抽象机制/视觉语言，未复制角色/UI/素材/品牌。
- 字体：Noto Sans SC / Noto Serif SC **OFL**；子集 410 字形；随包保留许可。
- auto-battler 美术由 `tools/art_gen/` 程序化生成；Hub 美术由 `tools/art_gen/` Pillow+NumPy 生成；无 AI 图像模型/外部素材（项目 `CREDITS.md` / `ART_MANIFEST.md`）。
- Godot 4.6 MIT；无第三方运行库。
- 复用结构/参数时，在目标项目 `CREDITS.md` 注明 `game-tech/GT-G03` 与 T-20261128-003 / T-20261129-008；Hub 以 T-009 提交为准。
