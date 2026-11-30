# 回焰坪 · 资产清单 / ART MANIFEST

- 任务：T-20261129-008（game-artist）；T-20261130-009 retry（+7 图标、NPC 站位修正、hero）；**T-20261130-010 收尾验证（189/1022 + 渐隐修复）**
- 设计基准：1080×2400；世界资产 2× 输出，场景内 `scale=0.5`；UI 资产 1×，按设计像素使用。
- Pivot：世界建筑/道具/角色为脚底 `(0.5, 1.0)`（角色含 10px 底部透明，实际 pivot y=0.962）；地面/池/灯焰/UI 见下表。
- 许可：全部为本仓库 `tools/art_gen/` 程序化原创；字体 OFL 1.1（见 CREDITS）；未使用参考游戏素材/描图/图生图。
- 规格：PNG RGBA、sRGB、直通 alpha；无 JPG、无水印、无来源不明资产。

## 建筑 / 焦点

| file | size | anchor(1080) | use |
| --- | --- | --- | --- |
| `res://assets/art/build/bld_chengjin_idle.png` | 1240×840 | [540, 790] | 承烬殿 main hall (interactable in T-009) |
| `res://assets/art/build/bld_chengjin_state_claim.png` | 1240×840 | [540, 790] | gold 'claimable' ribbon overlay; label is a Godot Label |
| `res://assets/art/build/bld_chengjin_state_l2.png` | 1240×840 | [540, 790] | L2 upgraded roof lantern glow overlay |
| `res://assets/art/build/bld_chengjin_shadow.png` | 1240×240 | [540, 798] | contact shadow |
| `res://assets/art/build/bld_danfang_idle.png` | 720×600 | [240, 1250] | 回春丹房 alchemy hut |
| `res://assets/art/build/bld_danfang_shadow.png` | 720×190 | [240, 1258] | contact shadow |
| `res://assets/art/build/bld_lifeng_idle.png` | 840×520 | [840, 1320] | 砺锋台 training terrace |
| `res://assets/art/build/bld_lifeng_shadow.png` | 840×200 | [840, 1328] | contact shadow |
| `res://assets/art/build/bld_qingwu_idle.png` | 840×480 | [250, 1690] | 青芜田 herb terraces |
| `res://assets/art/build/bld_qingwu_shadow.png` | 840×200 | [250, 1698] | contact shadow |
| `res://assets/art/build/bld_guishan_idle.png` | 720×560 | [840, 1700] | 归山渡 stone gate + teleport array |
| `res://assets/art/build/bld_guishan_shadow.png` | 720×200 | [840, 1708] | contact shadow |
| `res://assets/art/build/bld_koipond.png` | 1120×600 | [540, 1360] | 烬鲤池 koi pond (ground feature) |
| `res://assets/art/build/bld_lamp_base.png` | 360×520 | [540, 1380] | 长明灯台 stone pedestal; flame is separate |
| `res://assets/art/build/bld_lamp_shadow.png` | 360×120 | [540, 1388] | contact shadow |

## 道具（脚底锚点，scale 0.5）

| file | size | use |
| --- | --- | --- |
| `res://assets/art/props/prop_bamboo.png` | 480×720 | bamboo |
| `res://assets/art/props/prop_broom.png` | 140×300 | broom |
| `res://assets/art/props/prop_firewood_basket.png` | 200×180 | firewood_basket |
| `res://assets/art/props/prop_fish_jar.png` | 160×188 | fish_jar |
| `res://assets/art/props/prop_flag.png` | 220×520 | flag |
| `res://assets/art/props/prop_grass_tuft.png` | 200×124 | grass_tuft |
| `res://assets/art/props/prop_herb_tray.png` | 320×148 | herb_tray |
| `res://assets/art/props/prop_hydrangea.png` | 360×280 | hydrangea |
| `res://assets/art/props/prop_incense_burner.png` | 240×300 | incense_burner |
| `res://assets/art/props/prop_lantern_string.png` | 660×220 | lantern_string |
| `res://assets/art/props/prop_notice_board.png` | 320×360 | notice_board |
| `res://assets/art/props/prop_railing.png` | 440×180 | railing |
| `res://assets/art/props/prop_rock.png` | 320×200 | rock |
| `res://assets/art/props/prop_signpost.png` | 240×380 | signpost |
| `res://assets/art/props/prop_steps.png` | 560×140 | steps |
| `res://assets/art/props/prop_stone_basin.png` | 280×184 | stone_basin |
| `res://assets/art/props/prop_stone_lantern.png` | 220×360 | stone_lantern |
| `res://assets/art/props/prop_tea_table.png` | 260×220 | tea_table |
| `res://assets/art/props/prop_tree_chunju.png` | 640×840 | tree_chunju |
| `res://assets/art/props/prop_vendor_cart.png` | 500×380 | vendor_cart |
| `res://assets/art/props/prop_water_vat.png` | 240×240 | water_vat |
| `res://assets/art/props/prop_wood_pile.png` | 300×192 | wood_pile |

## 角色（4 帧 idle + 头像）

| id | frames | size | avatar |
| --- | --- | --- | --- |
| `shen` 沈砚秋 | `chars/shen_idle_01..04.png` | 400×520 ×4 | `avatars/avatar_shen_256.png` |
| `cen` 岑灼 | `chars/cen_idle_01..04.png` | 400×520 ×4 | `avatars/avatar_cen_256.png` |
| `sang` 桑小满 | `chars/sang_idle_01..04.png` | 400×520 ×4 | `avatars/avatar_sang_256.png` |
| `lu` 陆青禾 | `chars/lu_idle_01..04.png` | 400×520 ×4 | `avatars/avatar_lu_256.png` |
| `gu` 顾砺 | `chars/gu_idle_01..04.png` | 400×520 ×4 | `avatars/avatar_gu_256.png` |
| `ying` 阿萤 | `chars/ying_idle_01..04.png` | 400×520 ×4 | `avatars/avatar_ying_256.png` |
| `tao` 陶九 | `chars/tao_idle_01..04.png` | 400×520 ×4 | `avatars/avatar_tao_256.png` |
| `liu` 柳渡 | `chars/liu_idle_01..04.png` | 400×520 ×4 | `avatars/avatar_liu_256.png` |
| `player` 执事 | `chars/player_idle_01..04.png` | 400×520 ×4 | `avatars/avatar_player_256.png` |

## VFX

| file | size | anim | use |
| --- | --- | --- | --- |
| `res://assets/art/fx/fx_glow_jade.png` | 256×256 | - | VFX / glow / shadow |
| `res://assets/art/fx/fx_glow_paper.png` | 256×256 | - | VFX / glow / shadow |
| `res://assets/art/fx/fx_glow_warm.png` | 256×256 | - | VFX / glow / shadow |
| `res://assets/art/fx/fx_shadow_char.png` | 240×96 | - | VFX / glow / shadow |
| `res://assets/art/fx/fx_shadow_prop.png` | 320×120 | - | VFX / glow / shadow |
| `res://assets/art/fx/koi_gold_**.png` | 128×96 | swim_4f@6fps | VFX / glow / shadow |
| `res://assets/art/fx/koi_ink_**.png` | 128×96 | swim_4f@6fps | VFX / glow / shadow |
| `res://assets/art/fx/koi_white_**.png` | 128×96 | swim_4f@6fps | VFX / glow / shadow |
| `res://assets/art/fx/vfx_ascend_**.png` | 256×512 | ascend_8f@10fps | VFX / glow / shadow |
| `res://assets/art/fx/vfx_ember_**.png` | 64×64 | ember_6f@10fps | VFX / glow / shadow |
| `res://assets/art/fx/vfx_flame_**.png` | 128×128 | flame_4f@10fps | VFX / glow / shadow |
| `res://assets/art/fx/vfx_leaf_**.png` | 64×64 | leaf_6f@8fps | VFX / glow / shadow |
| `res://assets/art/fx/vfx_lingchao_**.png` | 512×512 | lingchao_6f@8fps | VFX / glow / shadow |
| `res://assets/art/fx/vfx_ripple_**.png` | 256×256 | ripple_6f@12fps | VFX / glow / shadow |
| `res://assets/art/fx/vfx_smoke_**.png` | 128×128 | smoke_8f@8fps | VFX / glow / shadow |
| `res://assets/art/fx/vfx_sparkle_**.png` | 128×128 | sparkle_6f@12fps | VFX / glow / shadow |

## UI

| file | size | 9-slice | use |
| --- | --- | --- | --- |
| `res://assets/art/ui/ui_panel_dark.png` | 128×128 | [32, 32] | 9-slice dark lacquer panel |
| `res://assets/art/ui/ui_panel_inset.png` | 128×128 | [28, 28] | 9-slice inset panel |
| `res://assets/art/ui/ui_nameplate_paper.png` | 128×128 | [26, 16] | world nameplate paper 9-slice |
| `res://assets/art/ui/ui_chip_dark.png` | 128×128 | [24, 16] | resource chip 9-slice |
| `res://assets/art/ui/ui_chip_plain.png` | 128×128 | [24, 16] | plain chip 9-slice |
| `res://assets/art/ui/ui_banner_quest.png` | 256×256 | [40, 32] | quest banner 9-slice |
| `res://assets/art/ui/ui_chat_pill.png` | 256×256 | [40, 32] | chat pill 9-slice |
| `res://assets/art/ui/ui_button_primary.png` | 256×256 | [26, 26] | primary button 9-slice |
| `res://assets/art/ui/ui_button_secondary.png` | 256×256 | [26, 26] | secondary button 9-slice |
| `res://assets/art/ui/ui_button_disabled.png` | 256×256 | [26, 26] | disabled button 9-slice |
| `res://assets/art/ui/ui_nav_underline.png` | 160×160 | [0, 0] | selected nav underline |
| `res://assets/art/ui/ui_avatar_frame.png` | 160×160 | [0, 0] | avatar ring |
| `res://assets/art/ui/ui_progress_trough.png` | 64×64 | [14, 10] | progress trough 9-slice |
| `res://assets/art/ui/ui_progress_fill.png` | 64×64 | [14, 10] | progress fill 9-slice |
| `res://assets/art/ui/ui_red_dot.png` | 40×40 | [0, 0] | red dot 20px display |
| `res://assets/art/ui/ui_top_fade.png` | 1080×480 | [0, 0] | full-width top HUD fade (not a card); alpha 118→0 top-to-bottom (T-010) |
| `res://assets/art/ui/ui_bottom_fade.png` | 1080×480 | [0, 0] | full-width bottom nav fade (not a card); alpha 0→118 top-to-bottom (T-010) |
| `res://assets/art/ui/icon_lingshi.png` | 128×128 | - | icon 128 display 48-72: 灵石 (jade ore) |
| `res://assets/art/ui/icon_xianghuo.png` | 128×128 | - | icon 128 display 48-72: 香火 (censer + ember) |
| `res://assets/art/ui/icon_power.png` | 128×128 | - | icon 128 display 48-72: 战力 (sword + seal) |
| `res://assets/art/ui/icon_lingchao.png` | 128×128 | - | icon 128 display 48-72: 灵潮 (moon + waves) |
| `res://assets/art/ui/icon_affairs.png` | 128×128 | - | icon 128 display 48-72: 事务 (scroll + seal) |
| `res://assets/art/ui/icon_questknot.png` | 128×128 | - | icon 128 display 48-72: quest knot |
| `res://assets/art/ui/nav_taofa.png` | 128×128 | - | icon 128 display 48-72: 讨伐 nav (gate + crossed swords) |
| `res://assets/art/ui/nav_xianyou.png` | 128×128 | - | icon 128 display 48-72: 仙友 nav (two friends + tea) |
| `res://assets/art/ui/nav_beibao.png` | 128×128 | - | icon 128 display 48-72: 背包 nav (cloth bundle) |
| `res://assets/art/ui/nav_chucheng.png` | 128×128 | - | icon 128 display 48-72: 出城 nav (pass + arrow) |
| `res://assets/art/ui/icon_claim.png` | 96×96 | - | icon 128 display 48-72: claimable ribbon |
| `res://assets/art/ui/icon_lock.png` | 80×80 | - | icon 128 display 48-72: locked |
| `res://assets/art/ui/icon_time.png` | 80×80 | - | icon 128 display 48-72: timer |
| `res://assets/art/ui/icon_close.png` | 96×96 | - | icon 128 display 48-72: close |
| `res://assets/art/ui/icon_arrow.png` | 64×64 | - | icon 128 display 48-72: chevron |
| `res://assets/art/ui/icon_herb.png` | 128×128 | - | icon 128 display 48-72: 青芜草 bag item (tied stalks) |
| `res://assets/art/ui/icon_pill.png` | 128×128 | - | icon 128 display 48-72: 辟谷丹 bag item (gourd + pills) |
| `res://assets/art/ui/icon_fish.png` | 128×128 | - | icon 128 display 48-72: 鱼食 bag item (koi + pellets) |
| `res://assets/art/ui/icon_pouch.png` | 128×128 | - | icon 128 display 48-72: 灵石袋 bag item (cloth pouch + jade ore) |
| `res://assets/art/ui/icon_talisman.png` | 128×128 | - | icon 128 display 48-72: 旧符纸 bag item (aged talisman + seal) |
| `res://assets/art/ui/icon_return.png` | 128×128 | - | icon 128 display 48-72: 返回 sheet back action (circular arrow) |
| `res://assets/art/ui/icon_lamp.png` | 128×128 | - | icon 128 display 48-72: 灯暖 long-life lamp buff |

## 校验状态（T-20261130-010 收尾）

- `python3 tools/art_gen/verify_assets.py` → **`ASSETS_VERIFY_OK files=189 checks=1022`**（文件存在、尺寸、RGBA/alpha、帧数、字体许可、证据文件）。
- 本篇 92 条具体 `res://assets/...` 路径全部存在且尺寸与表一致；11 条 VFX 行使用 `**` 通配，共 67 个帧文件由脚本逐帧校验。
- Pivot 分布：30 条世界脚底 `(0.5,1.0)`（建筑/道具）；36 条角色 `(0.5,0.962)`（9×4，底部 10px 透明）；83 条中心 `(0.5,0.5)`（阴影/glow/锦鲤/特效）；40 条 UI/背景 `(0,0)`。
- T-010 仅修正 `ui_top_fade.png` / `ui_bottom_fade.png` 的 alpha 方向（尺寸不变 1080×480）：顶部 118→0、底部 0→118；资产数仍 189，未重画。
- 重建/修改 PNG 后必须 `godot --path . --headless --import` 再截图，否则 `.godot/imported` 可能继续使用旧纹理。
- 未交付项（NPC 侧走、全建筑 claim overlay、7 条独立鲤鱼、45+ 完整 UI、音频）见 `README.md` §5.1，不在本 manifest 中冒充已交付。

## 自动校验

- `python3 tools/art_gen/verify_assets.py` 校验：文件存在、尺寸与 manifest 一致、alpha 通道、命名、帧数、字体许可。
- 任何无法追溯到 `tools/art_gen/` 的图像不得进入构建。
