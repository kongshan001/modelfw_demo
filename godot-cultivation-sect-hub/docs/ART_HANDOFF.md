# ART HANDOFF · 回焰坪 · T-20261129-008 → T-009/T-010

> 本文件给 game-engineer（后续工程任务）接入交互/数值/存档；也供 QA 与独立美术复评核对。
> **本 pass 不是可玩版本**：`preview.tscn` 无按钮、无 `action_id`、无状态；engineer 必须新建 `scenes/hub.tscn` / 玩法脚本 / `data/*.json`。

## 0. 文件所有权（并行时先声明）

| 所有者 | 文件 |
| --- | --- |
| artist（本 pass） | `assets/art/**`、`tools/art_gen/**`、`scenes/preview.tscn`、`scripts/preview.gd`、`scripts/hud.gd`、`tools/screenshot_preview.gd`、`tools/gif_preview.gd`、`tools/perf_preview.gd`、`tools/post_shots.py`、`docs/ART_MANIFEST.md`、`docs/ART_HANDOFF.md`、`docs/art/**`、`docs/CREDITS.md`、README 美术段 |
| engineer（后续任务） | `scenes/hub.tscn`、`scripts/hub*.gd`、`data/*.json`、`tools/qa_*.gd`、`docs/TECH.md`、`docs/迭代记录.md` 工程段 |
| 规则 | 不改对方文件；需要改美术资产时先在本线程说明（重跑 `tools/art_gen/build_assets.py` + `verify_assets.py`）。QA/美术总监只读评审，不改实现。 |

## 1. 场景锚点 / 层序

| 对象 | 脚底/中心（1080×2400） | 显示尺寸 | 资产 |
| --- | ---: | ---: | --- |
| 承烬殿 | (540, 790) | 620×420 | `build/bld_chengjin_idle.png` + `state_claim` + `state_l2` |
| 回春丹房 | (240, 1250) | 360×300 | `bld_danfang_idle.png` |
| 砺锋台 | (840, 1320) | 420×260 | `bld_lifeng_idle.png` |
| 青芜田 | (250, 1690) | 420×240 | `bld_qingwu_idle.png` |
| 归山渡 | (840, 1700) | 360×280 | `bld_guishan_idle.png` |
| 烬鲤池 | (540, 1360) 中心 | 560×300 | `bld_koipond.png` |
| 长明灯台 | (540, 1380) | 180×260 | `bld_lamp_base.png` + `vfx_flame_*.png` |
| 玩家执事 | (540, 1580) | 200×260 | `chars/player_idle_*.png` |
| 沈砚秋 | (360, 1040) | 200×260 | `chars/shen_idle_*.png` |
| 桑小满 | (270, 1460) | 200×260 | `chars/sang_idle_*.png` |
| 岑灼 | (860, 1435) | 200×260 | `chars/cen_idle_*.png` |
| 陶九 | (110, 1310) | 200×260 | `chars/tao_idle_*.png` |
| 顾砺 | **(965, 1530)** T-009 retry | 200×260 | `chars/gu_idle_*.png` |
| 陆青禾 | (350, 1710) | 200×260 | `chars/lu_idle_*.png` |
| 阿萤 | **(660, 1885)** T-009 retry | ~200×260 | `chars/ying_idle_*.png` |
| 柳渡 | **(955, 1890)** T-009 retry | 200×260 | `chars/liu_idle_*.png` |

- 角色资产 `400×520`，场景 `scale=0.5`；脚底在纹理 y=248/260 → Sprite 中心偏移 `y=-124`（`CHAR_CENTER_Y`）。Pivot 元数据 `(0.5, 0.962)`。
- **T-009 retry 站位修复**：顾砺 `(1010,1480)→(965,1530)`、阿萤 `(610,1840)→(660,1885)`、柳渡 `(1010,1840)→(955,1890)`。原顾/柳 200px 宽 sprite 在 x=1010 时右侧出 1080 边界 30px；阿萤名牌压“归山渡”匾。对照图 `docs/art/contact_retry_fix.png`。其余锚点不变。
- 层序（preview）：`Ground -30 / Pond -20 / Koi -18 / Water ripple -17 / Lingchao -16 / Shadows -14 / World YSort 0 / FX (add) 30 / Motes 40 / HUD CanvasLayer 3 / FPS 8`。
- 名牌：脚底上方 274px、148×38 纸牌、26px 墨字；`ui/ui_nameplate_paper.png` 9-slice。若 engineer 按 brief 加到 32px，需要重新排版避免遮脸/盖建筑。
- 建筑匾（仅承烬殿/归山渡）是 world Label，不是 UI；`承烬殿` 32px、`归山渡` 24px。其余三建筑靠剪影/道具识别，engineer 的 sheet 标题补名称。
- 接触阴影：建筑 `bld_*_shadow.png`（scale .5、中心在脚底+6）；角色 `fx/fx_shadow_char.png`；池/灯有单独 glow。

## 2. UI 规格（已做静态版；engineer 需补交互）

> 深色墨漆 UI 是用户任务要求“暗色/高对比 UI 与场景分离”的结果；色板仍为 brief 的纸/墨/青玉/朱漆/暖金。**不要**换回白圆角卡/黄条/绿胶囊/8 红点图标农场。

### 坐标（1080×2400，CanvasLayer）

| 模块 | 位置 | 内容 |
| --- | --- | --- |
| 头像环 | (24, 92, 120×120) | 96 头像，`ui/ui_avatar_frame.png` |
| 境界 | (152, 96); 38px | `炼气七层`；副行 (154,148) 30px `拾烬宗 · 新任执事` |
| 灵石 | (500, 112, 260×76) | icon 52 + label 30 + value 34（000 千分位） |
| 香火 | (776, 112, 260×76) | 同上 |
| 战力 | (36, 216, 300×76) | 同上 |
| 灵潮 | (352, 216, 420×76) | icon 月+水波；`MM:SS` / `02:14:36` |
| 事务 | (918, 360, 132×132) | 卷轴+印；label 30；红点 20（右上） |
| 任务横幅 | (36, 1896, 1008×132) | 绳结 72@(60,1926)、文案 32@(152,1918)、箭头 44@(940,1940)、红点 (994,1906) |
| 聊天（收起） | (36, 1740, 456×132) | 标题 30、正文 30；无输入/未读 |
| 底部导航 | x=24+i×252, y=2052 | icon 72@(+84,2064)、label 36@(y=2172)、讨伐红点 (x+172,2058) |

### 9-slice 与字体

- `ui_panel_dark 128 (32)`、`ui_panel_inset 128 (28)`、`ui_chip_dark 128×64 (24,16)`、`ui_banner_quest 256×132 (40,32)`、`ui_chat_pill 256×132 (40,32)`、`ui_button_primary/secondary/disabled 256×96 (26)`、`ui_nameplate_paper 128×64 (26,16)`、`ui_progress_trough/fill 64×32 (14,10)`。
- 图标 128 显示 48–72；红点 40 显示 20；头像环 160 显示 120；nav underline 160×14。
- 字体：`NotoSansSC-Regular/Bold`、`NotoSerifSC-Bold/Black`，OFL；**T-009 retry 子集 702 字形**（`build_fonts.py`）。**新增文案必须重跑字体子集**，否则系统 fallback 会导致视觉不一致；本次新增 `返回/灯暖/青芜草/辟谷丹/鱼食/灵石袋/旧符纸` 等字形。
- **T-009 retry 新增图标**（`assets/art/ui/`，供背包/操作）：`icon_return`、`icon_lamp`、`icon_herb`（青芜草）、`icon_pill`（辟谷丹）、`icon_fish`（鱼食）、`icon_pouch`（灵石袋）、`icon_talisman`（旧符纸）；总计 22 UI 图标 + 4 导航。UI 全集见 `docs/art/ui_kit_board.png`。
- 全屏顶部/底部渐隐：`ui/ui_top_fade.png`（480h）、`ui/ui_bottom_fade.png`（480h）；它们不是卡片，engineer 可保留以维持 HUD 对比。

### 红点（最多 3 个，唯一语义=可领取）

1. 事务（有可领取行）
2. 讨伐（首通奖励未领）
3. 任务横幅（任务奖励可领）

- 20px、烬红 `#C84B31` + 纸色描边，≤1.2Hz 呼吸；无数字、无嵌套；领取后立即清；只打开不领取不清。
- 建筑可领取用**金绸 + 纸签“可领取”**，不是红点；NPC 状态用青玉任务环（engineer 实现）不是红点。
- 本 preview 恰好 3 个红点；engineer 不要把建筑/NPC/资源/聊天/仙友/背包/出城加红点。

### 交互合同

- engineer 必须给每个可见可点元素 `action_id`；禁用项 `disabled_reason` + toast；无死按钮。
- 顶部资源/头像/灵潮不是按钮，无按压态、无“+”。
- 同一时间 1 张 bottom sheet；关闭/遮罩/返回都可退；聊天打开 sheet 自动收起。
- 详细 action 表、数据字段、存档字段见 brief §4–§6、§10.6；本 pass 未实现任何一条。

## 3. 动画 / VFX 参数

| 资产 | 帧 | fps / 循环 | 用法 |
| --- | ---: | --- | --- |
| NPC / 玩家 | 4 | 5fps 循环；第 3 帧眨眼 | `chars/<id>_idle_01..04.png` |
| 灯焰 | 4 | 9fps 循环 | 灯台局部 (0,-150) |
| 盘香烟 | 8 | 5fps 循环 | 丹房烟囱 / 香炉 |
| 水波 | 6 | 每 4.5s 播 1.2s | 池面 |
| 灵潮环 | 6 | 每 12s 播 1.5s（t=10.5–12） | 池心；加法材质 |
| 领取星光 | 6 | 每 2.6s 播 0.9s | 金绸 |
| 余烬/落叶 | 6 帧精灵；preview 用确定式 `Motes` 一次 draw 40 个 | 连续 | 灯/丹房余烬、全场落叶 |
| 锦鲤 | 3 色×4 帧 | 6fps；沿椭圆路径 | 池内 7 条 |
| 升阶光柱 | 8 | 10fps 一次性 | engineer 升阶时使用；preview 未播 |

- 性能预算（brief §7.5）：CPUParticles2D ≤120、≤3 发射器；一次性 VFX 结束即停；同屏 additive ≤3 层；闪烁 ≤3Hz。Preview 没有用 CPUParticles2D：用 `Motes`（一个 CanvasItem，确定性绘制落叶/余烬/水光）+ `AnimatedSprite2D`，GIF 可逐帧复现。engineer 可沿用该做法或换粒子，但要保持 ≤120。
- 本 preview 真实 GPU 实测（Intel HD 6000 / OpenGL 4.1，T-20261130-010 复跑构图，3 次采样）：720×1600 avg **71.6–134.6 FPS / P95 11.56–29.16 ms**；1080×2400 avg **70.8–95.2 FPS / P95 16.91–25.56 ms**；draw calls **130–131**。130+ 高于 brief 的 ≤100 目标 → engineer 建议图集/合并静态道具和名牌（不需要重画）。所有采样 P95 均 <33.3ms（≥30 FPS）；采样期间本机有其他 worker（load avg 最高 10.4），单帧 min 可能跌破 30，正式 QA 需空闲机复测。
- T-010 修复了 `ui_top_fade.png` / `ui_bottom_fade.png` 的 alpha 方向（原 y=520 有全宽硬边），并把 HUD 副标题 `拾烬宗 · 新任执事` 改为 JADE_HI + 2px 墨色描边（原 JADE 无描边与天空对比约 1.7:1）。截图/复评请用修复后的 `docs/shots/*` 与 `docs/art/hub_hero_1080x2400.png`；旧截图不要再引用。UI 坐标/9-slice/红点规则不变。

## 4. 资产清单 / 重新生成

- `assets/art/asset_manifest.json`：**189 条**（T-009 retry），含 `size_px`、`pivot`、`anim`、`license`、`source`、`layer_hint`、UI 9-slice margins。
- `docs/ART_MANIFEST.md`：人类可读版。
- 重新生成：`python3 tools/art_gen/build_assets.py`（先 `build_fonts.py`）；校验：`python3 tools/art_gen/verify_assets.py` → 末行 `ASSETS_VERIFY_OK`。
- 修改资产后必须 `godot --path . --headless --import` 刷新 `.godot/imported`，再跑 `tools/screenshot_preview.gd` / `gif_preview.gd` 更新证据；不要用旧截图交付。T-010 曾因跳过该步导致渐隐修复在截图里“没生效”。

## 5. 已知问题 / 与 brief 的偏差（诚实交底）

1. **2D vs 3 渲 2**：交付是 2D 手绘式 2.5D，不是 Blender 3 渲 2；任务允许“原创低模或 2D 等轴素材”。若必须 3 渲 2，需要另开 3D 管线并重做 manifest/复评。
2. **深色 UI**：brief §7.2 给了宣纸浅色面板；用户本任务要求“暗色/高对比 UI 与场景分离”，故 HUD 为墨漆底纸色字。没有白卡/黄条/绿胶囊。
3. **建筑文字**：只有承烬殿/归山渡有匾额字；丹房/砺锋台/青芜田靠剪影+道具+面板名称。engineer 的 sheet 标题补名称即可。
4. **NPC 名牌 26px**（brief 建议 32）：在 1080 仍清晰，720 约 17px；为减少遮脸采用 26。若美术总监/QA 要求 32，需要重新排位（尤其 桑/陆/阿萤/柳）。T-009 retry 已把阿萤/柳渡移出匾额与右缘冲突。
5. **拥挤/遮挡**：丹房被树/陶九部分遮挡（圆炉/药柜可辨）；砺锋台被岑/顾部分遮挡；这是单屏 8 NPC + 5 建筑的取舍。可调 NPC 锚点，但需同时调名牌。顾砺已从 x=1010 内收到 965，右侧不再裁切。
6. **claim 标签 26px**：在 1080 可读，720 较小；金绸本身是形状线索。
7. **draw calls 130–131** > 100；见 §3。
8. **未做**：任何交互/数值/存档/sheet 内容/聊天展开/导航选中态/音效/环境弟子/第二 Hub；UI board 只展示状态与 9-slice，不是可点页面。
9. **未自批**：本 pass 通过与否由独立美术复评决定；QA 验交互与回归，不用本预览冒充。

## 6. 给 engineer 的最小接入顺序（建议）

1. 原样复用 `assets/art/` 与锚点；新建 `scenes/hub.tscn`，保留 `preview.gd` 的层序/锚点/角色脚底偏移。
2. 先把 5 建筑 + 8 NPC + 池/灯放好，加 Y-Sort；名牌改为 data-driven（`ui_text.json`）。
3. 再按 brief §5 接入 action_id/sheet/状态/存档；每个按钮必须改状态或给禁用原因。
4. 用真实 GPU 在 1080/720/1080×2340 复跑截图与 30fps；draw calls 尽量降到 ≤100（图集/合并）。
5. 保留 3 个红点语义；不要加 8 图标活动农场/首充/商城。
