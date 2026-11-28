# 美术资产清单与交接规格 · 《拾烬行》T-20261128-002

> 机器可读清单：`assets/art/atlas/manifest.json`。本文件给人看。
> 设计基准：1080×2400（9:20），安全区 1080×2340；适配 720×1600。
> 全部原创程序化生成；见 `CREDITS.md`。

## 1. 结论

- **3 名角色**：沈砚秋（剑修 · 护阵 · 宗主）、岑灼（符修 · 焚阵）、桑小满（药修 · 回春）；
  512×512 / 4 帧 idle + 4 帧 attack / 立绘 + 头像 + 卡面。
- **4 杂兵 + 1 Boss**：灰魇、蚀脉蛛、熔壳蜥、炭傀；噬脉傀·赤炉 768×768。
- **竖屏 HUD**：顶部关卡/境界/战力/计时/Boss 血条；底部战报、托管/自动/倍速/返回、三卡。
- **场景**：熄脉地宫·长明炉道，三层 1080×2400。
- **VFX**：8 组 × 8 帧（256px），含普攻/技能/受击/治疗/护盾/死亡/预警/引信。
- **图集**：战斗 2048²、UI 1024²；标准 PNG + JSON manifest。
- **预览**：`scenes/art_preview.tscn`（1080×2400 真实 GPU 截图 + 8 秒 GIF）。

## 2. 角色

| id | 名称 | 定位 | 轮廓记忆点 | 主色 | 技能色 | 帧 |
| --- | --- | --- | --- | --- | --- | --- |
| `shen` | 沈砚秋（宗主） | 剑修·护阵/前排 | 宽肩 + 高马尾 + 断剑 | 墨青 `#2D4A50` / 奶白 / 琥珀 | 薄荷 `#7FE6C3` | 512px × 4 idle + 4 attack |
| `cen` | 岑灼 | 符修·焚阵/远程 | 窄袖 + 悬浮符纸 + 铜铃 | 朱砂 `#D0432B` / 米白 / 金 | 朱砂橙 `#FF7A34` | 同上 |
| `sang` | 桑小满 | 药修·回春/辅助 | 双髻 + 圆药篓 + 短杖 | 苔绿 `#6E8B5A` / 奶白 / 淡金 | 薄荷 | 同上 |

- 文件：`assets/art/chars/{id}_idle_4.png`、`{id}_attack_4.png`（2048×512，横向 4 帧）。
- 立绘/卡面：`portrait_{id}_512.png`；头像：`avatar_{id}_256.png`；卡面 400：`card_{id}_400.png`。
- 脚底 pivot：`(0.5, 0.969)`；显示高度 220–238px（1080 基准）。
- 队长标：卡 1 左上 56×56 `ui_seal_captain.png`；战斗中 `ui_captain_banner.png`（48–56px）。
- 无半星：星级用整数琥珀火点 `ui_star_on/off.png`（24px）。

## 3. 敌人与 Boss

| id | 名称 | 定位 | 轮廓 | 帧 |
| --- | --- | --- | --- | --- |
| `gray_nightmare` | 灰魇 | 近战杂兵 | 无面烟尾 + 双爪 | 256px × 4 idle + 4 attack |
| `vein_spider` | 蚀脉蛛 | 远程 | 八足 + 腹纹 + 琥珀脉裂 | 同上 |
| `molten_lizard` | 熔壳蜥 | 重甲近战 | 宽体重甲 + 背刺 | 同上 |
| `charcoal_puppet` | 炭傀 | 自爆 | 桶身 + 引信火点 | 256px × 4 idle + 4 fuse |
| `chilu` | 噬脉傀·赤炉 | Boss | 炉腹灯芯 + 三烟囱骨刺 | 768px × idle 2 + cast 2 |

- 敌人显示高度 170–220px；Boss 420px（1080 基准）；pivot 0.953（敌人）/0.961（Boss）。
- 攻击预警：远程 0.4s、炭傀引信 1.2s、Boss 大招 1.8s，用 `warn_circle` / `fuse_pulse`
  VFX + 战报文案；颜色不是唯一区分手段（琥珀填充 + 白边 + 中心符文）。
- 受击/死亡：`hit_spark` + `death_ember`；我方倒地由引擎去色 + 1.5s 淡出（brief §3.3）。

## 4. 场景

- 三层：`bg_back.png`（不透明墙+地面）、`bg_mid.png`（炉环/吊链/火盆）、`bg_fg.png`（灰烬/前景/暗角）；
  合图 `bg_full_1080x2400.png`。
- 顶部 520px / 底部 700px 已压暗，保证 HUD 与三卡对比度；地面中央炉印刻意低透明度，避免遮挡单位。
- 主色：炭黑玄武岩 + 琥珀地裂 + 薄荷灵火；无紫色/洋红大面积。

## 5. UI 组件

| 组件 | 文件 | 显示尺寸 / 说明 |
| --- | --- | --- |
| Logo | `ui/ui_logo_1024x512.png` | 1024×512；「拾烬行 / 一炉不熄」+ 拾烬宗印 |
| 面板 9-slice | `ui/ui_panel_ink.png` | 512²，margin 56 |
| 战报条 | `ui/ui_report_strip.png` | 1000×200，显示 984×100 |
| 卡框 | `ui/ui_card_frame_{shen,cen,sang}.png` | 600×520（显示 300×260）；牌位造型，非白色圆角卡 |
| 头像框 | `ui/ui_portrait_frame.png` | 320²；透明中心；**显示时先画框、后画头像** |
| 宗主印 | `ui/ui_seal_captain.png` | 256²（显示 56） |
| 境界 chip | `ui/ui_chip_realm.png` / `ui_chip_enemy.png` | 320×96 / 320×96；显示 186–236×56 |
| 关卡牌 | `ui/ui_plaque_stage.png` | 360×160；显示 320×142 |
| 队长旗 | `ui/ui_captain_banner.png` | 192²；显示 48–56 |
| 按钮 | `ui/ui_button_{trust,auto}_{on,off}.png`、`speed_1/2`、`back` | 260×188；显示最小 88×88（返回 88×88） |
| 血条 | `ui/ui_hp_{ally,enemy,boss}_{frame,fill}.png` | 120×12 / 96×10 / 520×18；菱形/三角缺口不只靠颜色 |
| 计时 | `ui/ui_timer_{frame,fill,danger}.png` | 600×44 → 显示 300×20；炉火刻度，非黄条 |
| 星级 | `ui/ui_star_{on,off}.png` | 96→24 |
| 冷却环 | `ui/ui_cd_ring.png` | 128 |
| 图标 | `ui/icons/*.png` | 26 个 128×128：战力/计时/护阵/符/药/星级/托管/自动/倍速/返回/剑/火/盾/预警/Boss/HP/攻击/宗主/暂停/波次/阶段/胜利/失败/目标/护甲/射程 |
| 结算 | `ui/ui_overlay_victory.png` / `ui_overlay_defeat.png` | 900×420；引擎叠加按钮 |

## 6. 布局（1080×2400 基准，供 engineer 锚点化）

- 顶部安全区 96；HUD 96–330：
  - 左头像 96 @ (48,96)；境界 chip (160,96) 190×56；战力 (160,160)。
  - 中关卡牌 (380,80) 320×142；计时 gauge (390,238) 300×22；计时文字 32–36px。
  - Boss 名 y≈304；Boss 血条 (280,336) 520×18。
- 战斗区 330–1830：我方脚底 y≈1690–1782；敌 1120–1294；Boss 958。
- 战报 1840–1940（984×100）；操作 1950–2038；三卡 2050–2310（300×260，间距 28，x=62/390/718）。
- 卡片信息：头像 102–106、名字 30、定位 21、Lv 24、五星火点 20、HP 条 160×14、
  技能图标 50–58 + 冷却环、技能名/冷却 18–20、宗主印 50–56。
- Home Indicator 2310–2340 不压。

## 7. VFX

| id | 用途 | 帧 | fps | 锚点 | 备注 |
| --- | --- | --- | --- | --- | --- |
| `sword_arc` | 沈砚秋普攻/烬壁剑气 | 8 | 24 | 中心 | 薄荷新月 + 火花 |
| `talisman_fire` | 流火符 | 8 | 20 | 中心 | 符纸旋转 + 朱砂/琥珀火舌 |
| `heal_petals` | 回春引 | 8 | 16 | 脚底 | 薄荷花瓣上升 + 地面环 |
| `shield_hex` | 烬壁护盾 | 8 | 20 | 中心 | 琥珀六角印 + 顶点符文 |
| `hit_spark` | 受击 | 8 | 30 | 中心 | 白/琥珀星芒 |
| `death_ember` | 敌方死亡 | 8 | 20 | 脚底 | 余烬爆散 + 上浮火星 |
| `warn_circle` | 地面预警 | 8 | 10 | 地面中心 | 琥珀填充 + 白边 + 符文，≥0.8s |
| `fuse_pulse` | 炭傀引信 | 8 | 12 | 脚底 | 红橙脉冲环 + 火星 |

- 每帧 256×256，横向 8 帧 strip 2048×256；合图 `vfx_atlas_2048.png`（8×8）。
- 材质：`assets/materials/vfx_additive.tres`（CanvasItemMaterial, blend_mode=ADD）用于剑弧/符火/治疗等；
  `warn_circle`/`fuse_pulse` 用 `ui_mix.tres`（MIX）保证白边/颜色正确。
- 单层 alpha ≤0.75（引擎 modulate）；同屏 additive ≤3；对象池：每效果预热 6，同屏最多 6，总粒子预算 ≤200。
- 飘字（引擎文字）：普攻白 46 / 技能橙 54 / 治疗薄荷 40 / 我方受击红 40，同屏 ≤8，0.55s 上浮 48px。

## 8. 图集

- `atlas_battle_2048.png`：2048²，256 cell；行 0–2 三名角色 idle/attack 各 4 帧；行 3–6 四敌；
  行 7 头像（3 角色 + Boss）。
- `atlas_ui_1024.png`：1024²；左上 2×2 头像 256；右上图标 128；下方 Boss 头像/宗主印/星/旗/冷却环。
- `manifest.json` 含 region 矩形、pivot、显示高度、9-slice margin、VFX fps、色板、性能注记。
- 引擎接入建议：`AtlasTexture` + `Sprite2D.centered=false`，`offset=(-cell/2, -cell*pivot_y)`，脚底 pivot。

## 9. 已知缺口 / handoff

| 项 | 状态 | 交给 |
| --- | --- | --- |
| 720×1600 真机锚点适配 | 本 pass 只做 1080 设计与 720 等比缩放证据；真实 UI 锚点/安全区由实现完成 | game-engineer（T-003） |
| 战斗逻辑/索敌/技能/托管/倍速 | 未实现（本 pass 仅静态+程序摆动预览） | game-engineer（T-003） |
| 帧率/性能实测 | 未测；资产预算已给；需真实 GPU 720p ≥30 FPS | engineer / game-qa-lead（T-004） |
| 攻击预警/受击/死亡在实战中的时序 | VFX 资产已交付；时序需按 brief §3/§4 接入 | engineer + QA |
| 音频 | P1，未做 | T-003/P1 |
| 风格独立复评 | 未自我批准；需美术总监独立复评 | game-art-director（T-005） |
| 商标/法务 | 未检索；demo 代号 | owner |

## 10. 设计自检

- 25% 缩略：`docs/shots/05_gameplay_25pct_270x600.png`
- 纯黑剪影：`docs/shots/07_silhouette_and_25pct.png`
- 1080×2400 / 1080×2340 / 720×1600：`docs/shots/01–04`
- 全资产板：`docs/shots/06_art_board_1080x2400.png`
- 8 秒 GIF/MP4：`docs/shots/art_preview_8s.gif` / `.mp4`
