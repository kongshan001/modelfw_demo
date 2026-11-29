# 《拾烬行》· 一炉不熄

原创修仙竖屏 3 人小队自动战斗 **vertical slice** · T-20261128-003
（父任务：T-20261128-001 brief / T-20261128-002 美术·UI）

> **状态**：P0 可玩；**T-004 QA 结论 REJECT**（P1：战斗开始后 VFX 池停止推进，预警/命中特效冻结且永不过期；见 `docs/qa-T-20261128-004.md`）；T-005 美术复评 **REJECT 6.8/10**（P0 VFX 未修 + 4 项 P1；见 `docs/art-review-final-T-20261128-005.md`）；本文不自批。
> **引擎**：Godot 4.6 · GL Compatibility · 竖屏 1080×2400 设计 / 720×1600 已验证。
> **素材**：全部来自 T-002 原创程序化美术；字体为 OFL Noto 子集；仓库无参考游戏图片/UI/角色/品牌。
> **范围**：1 关 1-7「长明炉道」；3 角色；4 杂兵 + Boss；1 条 90s 时间轴；不做联网/聊天后端/1-8/养成。

## 1. 结果

| 模块 | 内容 |
| --- | --- |
| 战斗 | 3 名角色自动索敌/移动/普攻/技能/受击/死亡；4 杂兵（灰魇/蚀脉蛛/熔壳蜥/炭傀）+ Boss 噬脉傀·赤炉；4 波 + Boss（0/12/26/40/52s）；Boss 50% 召 2 灰魇 + 20% 攻速；90s 上限 |
| 操作 | 自动 ON/OFF；托管（强制自动 + 胜利 3s 连续再战 + 失败停）；×1/×2；返回山门；点卡手动施放（自动 OFF 时）；失焦暂停；F3 显示 FPS |
| 界面 | 顶部关卡/境界/战力/计时/Boss 血条；中部战斗；战报条；托管/自动/倍速/返回；三张牌位卡（头像/Lv/星级/HP/定位/技能冷却环/宗主印）；标题/胜利/失败/下一关占位 |
| 表现 | 8 组技能/受击/死亡/预警 VFX（对象池）；飘字池 8；血条/护盾条；目标环；Boss 预警；屏幕震动 ≤3px；草稿级无音频 |
| 数值 | 默认自动 5/5 胜，77.87–78.53s（x1，固定种子 20261128–20261132）；单局 45–90s；失败可超时/全灭 |
| 适配 | 1080×2400 设计；真实 720×1600 SubViewport（size_2d_override=1080×2400）截图；UI 审计 0 溢出、0 文本截断、按钮 ≥88×88 |
| 性能 | Intel HD 6000 / OpenGL 4.1：**720×1600 平均 113.5 FPS，P95 13.52ms，最低 41.6**；1080×2400 平均 75.6，P95 20.39ms，最低 28.4（单帧），draw calls ~188 |
| 稳定性 | headless / 真实 GPU 启动 0 ERROR；真实 GPU smoke 111 项全过，末行 `CULTIVATION_SMOKE_OK` |
| 证据 | 11 张竖屏截图（9×1080×2400 + 2×720×1600）、2 个 MP4（12s/13s）、1 个 GIF（13s）、5 份日志 |

## 效果展示

![01 gameplay 1080x2400](docs/shots/01_gameplay_1080x2400.png)

![01 title 1080x2400](docs/shots/01_title_1080x2400.png)

![02 battle w1 1080x2400](docs/shots/02_battle_w1_1080x2400.png)

![演示 GIF](docs/shots/battle_boss_13s.gif)

[完整视频（MP4）](docs/shots/battle_boss_13s.mp4)

## 2. 打开与操作

```bash
# 仓库根目录
godot --path godot-cultivation-autobattler
# 指定窗口尺寸（设计画布仍为 1080×2400）
godot --path godot-cultivation-autobattler --resolution 720x1600
godot --path godot-cultivation-autobattler --resolution 1080x2400
```

- 默认窗口 540×1200（1080×2400 的 2× 下采样，便于笔记本观看）；竖屏锁定。
- 标题：点「下地宫 · 1-7」开始；默认自动 ON / 托管 OFF / ×1。
- 点「自动」关掉后，点角色卡释放技能（冷却好才生效；无合法目标/冷却中/倒地有 toast）。
- 点「托管」= 强制自动 + 胜利后 3s 倒计时再战；期间「返回山门」可取消连续再战。
- 点「×1/×2」切换战斗/计时/冷却速度；点「返回」立即回标题（MVP 无战斗内撤退确认）。
- 失焦自动暂停战斗与托管倒计时；按 F3 显示实时 FPS。
- 结算：再战 / 返回山门；「下一关 · 试玩版止步 1-7」为禁用占位，不可点。

## 3. 验证命令与结果

```bash
# 1) 启动无 ERROR（headless / 真实 GPU 各一次，日志已存）
godot --headless --path godot-cultivation-autobattler --quit-after 600
godot --path godot-cultivation-autobattler --quit-after 600

# 2) 验收 smoke（真实 GPU；末行必须为 CULTIVATION_SMOKE_OK）
godot --path godot-cultivation-autobattler -s tools/smoke_cultivation.gd

# 3) 自动数值跑测（5 局固定种子）
godot --headless --path godot-cultivation-autobattler -s tools/balance_sim.gd

# 4) 真实 GPU 性能（720×1600 / 1080×2400 offscreen SubViewport）
godot --path godot-cultivation-autobattler -s tools/perf_battle.gd

# 5) 重新生成截图 / 视频帧（可选）
godot --path godot-cultivation-autobattler -s tools/screenshot_battle.gd
godot --path godot-cultivation-autobattler -s tools/gif_battle.gd
```

实测（2026-11-28，Intel HD 6000 / OpenGL 4.1 / Godot 4.6）：

- `CULTIVATION_SMOKE_OK`，111 checks；覆盖索敌/移动/普攻/技能/灼烧/护盾/治疗/死亡/波次/Boss 50% 召唤/胜负/超时/全灭/托管/自动/倍速/重开/倒地卡/三卡/UI 状态/布局。
- 5/5 自动胜：77.87 / 77.87 / 78.53 / 78.53 / 77.87s。
- 720×1600：avg **113.5 FPS**、P95 **13.52ms**、min **41.6**、draw calls 188.3（max 207）。
- 1080×2400：avg **75.6 FPS**、P95 **20.39ms**、min **28.4**（单帧）、draw calls 186.6（max 199）。
- `docs/smoke_T-20261128-003.log`、`docs/balance_T-20261128-003.log`、`docs/perf_T-20261128-003.log`、`docs/console_{headless,gpu}_T-20261128-003.log`。

> 性能口径：真实 GPU 的 offscreen SubViewport，720/1080 视口内为 1080×2400 设计画布（与游戏 canvas_items 拉伸一致）；项目默认窗口 540×1200。draw calls 高于 brief 提案的 ≤80（~188），但帧率达标；见 §7。

## 4. 截图 / 视频（`docs/shots/`）

| 文件 | 内容 |
| --- | --- |
| `01_title_1080x2400.png` | 标题、原创 Logo、下地宫、手动点卡提示 |
| `02_battle_w1_1080x2400.png` | 第 1 波灰魇 ×3、自动战斗、飘字 |
| `03_battle_w3_1080x2400.png` | 第 3 波熔壳蜥/炭傀/灰魇、治疗/灼烧/预警 |
| `04_boss_wake_1080x2400.png` | Boss 登场、顶部 Boss 血条、完整剪影 |
| `05_boss_telegraph_1080x2400.png` | Boss「熔核坠」1.8s 预警 + 团战 |
| `06_victory_1080x2400.png` | 胜利结算：通关时间、炉火时计、存活、再战/返回山门 |
| `07_defeat_1080x2400.png` | 超时失败 + 下一关占位（Boss 仍在场） |
| `08_manual_cast_1080x2400.png` | 自动 OFF、手动点岑灼卡释放流火符、冷却 9s |
| `09_battle_w3_720x1600.png` | 真实 720×1600 第 3 波（无溢出/无截断） |
| `10_boss_wake_720x1600.png` | 真实 720×1600 Boss 登场 |
| `11_trust_result_1080x2400.png` | 托管 ON 的胜利：3s 自动再战倒计时 |
| `battle_intro_12s.mp4` | x1 12s：自动 OFF → 手动点卡（540×1200） |
| `battle_boss_13s.mp4` | x2 13s：Boss 登场 → 50% 召唤 → 胜利（540×1200） |
| `battle_boss_13s.gif` | 同 Boss 段 GIF（432×960，4.2MB） |

T-002 的美术预览截图/GIF（`01_gameplay_*`、`06_art_board_*`、`art_preview_8s.*`）仍在同目录，仅作美术 pass 证据。

> 证据口径：截图/GIF 使用固定种子 + 脚本时间点或调试触发（用于稳定取景），不代表每局都在同一秒数结束；自动胜率/时长以 §3 的 5 局日志与 T-004 QA 为准。`battle_boss_13s.mp4` 是连续实际战斗到胜利（t≈78.4s）；手动点卡由 capture 脚本在目标进入 7m 时触发，画面不显示鼠标指针。

## 5. 目录与所有权

```
data/                    units / skills / waves / stage / ui_text（全部可热改）
scenes/battle.tscn       P0 主场景（标题+战斗+结算）
scripts/battle_sim.gd    无渲染确定性模拟（RefCounted）
scripts/battle.gd        视图/HUD/输入/标题/结算/对象池/capture hooks
tools/smoke_cultivation.gd   验收 smoke（111 checks）
tools/balance_sim.gd         5 局自动跑测
tools/perf_battle.gd         真实 GPU FPS/draw calls
tools/screenshot_battle.gd   1080/720 截图
tools/gif_battle.gd          2 段视频帧
assets/art/…             T-002 原创美术（未改动方向）
assets/fonts/…           OFL Noto 子集（T-003 扩到 531 字形）
docs/                    ART_MANIFEST、TECH、迭代记录、证据日志、shots
```

- **engineer（T-003）**：`scenes/`、`scripts/`、`data/`、`tools/`、README/TECH/迭代记录/证据日志、字体的文案子集扩充。未改 T-002 美术方向。
- **artist（T-002）**：`assets/art/`、原 ART_MANIFEST、美术截图；本 pass 未重画。
- **QA（T-004）**：独立验收；本 README 与截图不作为放行依据。
- **美术总监（T-005）**：独立复评；本 pass 未自我批准风格。

## 6. 数值与规则（摘要）

- 时间轴：W1 0s / W2 12s / W3 26s / W4 40s / Boss 52s；每波 1.0s（Boss 1.2s）地面预警。
- 我方：沈砚秋（护阵/前排）HP 4200、ATK 150、护甲 15%、CD 12s 烬壁；岑灼（符修/远程）HP 2600、ATK 260、CD 9s 流火符；桑小满（药修/辅助）HP 3000、ATK 115、CD 14s 回春引。
- 敌方：灰魇 450/55、蚀脉蛛 600/80（4–6.5m 风筝 + 0.4s 前摇弹道）、熔壳蜥 1800/120/20% 护甲、炭傀 500/1.2s 引信 260 AoE；Boss **8500**/180/15% 护甲，熔核坠 520 + 4s 80/s 火地，脉爆 320 + 击退，50% 召 2 灰魇 + 20% 攻速。
- 伤害：单类型灵伤，护甲百分比减伤，灼烧无视护甲，±5% 种子随机，无暴击；治疗/护盾/嘲讽/减伤按 brief。
- **相对 brief 的数值调整（为满足 5/5、55–85s）**：三名角色 ATK 由 120/210/90 调为 150/260/115；Boss HP 由 10000 调为 8500。其余 HP/攻速/波次/CD 保持 brief。详见 `docs/TECH.md` §8 与 `docs/balance_T-20261128-003.log`。
- 设计取舍：桑小满的普攻为灵矢伤害，回春引负责治疗（brief §3.3 的“优先治疗”以技能目标体现），以保持 brief §7.2 的 ~50 HPS 目标；受击采用火花+飘字+血条同步，未做 0.15s 硬直/0.08s 闪白。

## 7. 已知缺口 / 风险（不隐藏）

1. **T-004 QA / T-005 美术复评均已做且 REJECT**：QA 阻塞 VFX 池生命周期；美术复评 6.8/10，P0/P1 见 `docs/art-review-final-T-20261128-005.md`；本文不自批。
2. **1080×2400 的单帧最低 28.4 FPS**：平均 75.6、P95 20.39ms 达标，但存在一次慢帧；720 最低 41.6。draw calls ~188 高于 brief 提案 ≤80。
3. **音频 P1 未做**；聊天/1-8/×3/养成/排行榜均未做；没有手动暂停按钮（只有失焦暂停）。
4. **9:19.5（1080×2340）** 未单独截图：项目用 `stretch/aspect=keep`，会以 ≤14px 留边完整显示，不裁切；720×1600 与 1080×2400 已做真实视口证据。
5. **下一关** 是禁用占位，不可点击；返回山门/返回按钮为 MVP 直接放弃本局，无二次确认。
6. **结算图** 使用 `ui_panel_ink` 9-slice + 代码排版，没有使用 T-002 的 `ui_overlay_victory/defeat.png`，因为后两者已烘焙“通关 01:12”固定文字；图标/字体仍来自 T-002/OFL。
7. **字体子集** 已扩到 531 字形；新增中文文案必须重跑 `tools/art_gen/build_fonts.py`，否则会回退系统字体。
8. **H2 手动收益**（比自动快 ≥3s）未做 5 人测试；“押阵”差异目前只验证了操作语义与冷却/目标合法性，未验证人类 timing 收益。
9. **标题 Logo 的深色矩形底** 为 T-002 资产自带；未在 T-003 重绘。
10. **受击硬直/闪白** 未实现（见 §6 设计取舍）；如需 brief 的逐帧规格，由美术/QA 复评后补。

11. **T-005 美术复评（2026-11-28）**：**REJECT 6.8/10**；P0 VFX 未修；P1 单位叠压/名牌碰撞、沈/Boss/炭傀明度不足、hit_spark 过大且非余烬语言、标题 Logo 硬矩形底。证据 `docs/art_review_T-20261128-005/`；像素级 IP 近似 NOT ASSESSED（参考图附件缺失）。

## 8. 下一步

- **T-004 QA（2026-11-28 完成）**：**REJECT**；核心循环/托管/倍速/三卡/布局/性能/smoke/许可通过，但 VFX 池生命周期缺陷（P1）阻塞。证据与复现：`docs/qa-T-20261128-004.md`、`docs/qa_T-20261128-004/vfx_probe.log`。修复后按该报告 §7 复测。
- **T-005 美术总监（2026-11-28 完成）**：**REJECT 6.8/10**；P0 VFX 未修；P1 四项（叠压/明度/星爆/Logo）。修 P0+P1 后复审，预计 7.5–7.8。报告 `docs/art-review-final-T-20261128-005.md`。
- **P1**（另排）：音频（1 BGM + 4 SFX）、真实 1-8、本地假聊天、战斗内暂停/撤退、低特效开关。
- **owner**：商标检索；参考图/品牌边界复核。

---

*T-20261128-003 · game-engineer worker · 2026-11-28*
*输入：`docs/design/cultivation-autobattler-brief.md`（T-001）、T-002 美术资产与 manifest。*
