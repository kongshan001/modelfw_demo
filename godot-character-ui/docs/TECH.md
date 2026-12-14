# TECH · 云璃 · 人物属性（T-20261214-005）

面向后续工程师 / 美术 / QA：布局常量、节点树、数据模型、状态机、动效参数、资产管线、复用/新做、验证方法。

## 1. 运行与渲染基线

| 项 | 值 |
| --- | --- |
| 引擎 | Godot 4.6 stable（GL Compatibility，Intel HD Graphics 6000 实测） |
| 逻辑分辨率 | 1280×720（项目默认窗口 override 1920×1080，`canvas_items` 拉伸，aspect keep） |
| 截图/视频 | 1920×1080 SubViewport + `size_2d_override=1280×720`（`tools/capture_character_ui.gd`） |
| 逻辑/视图分离 | `CharState`（RefCounted，纯数据/公式/方案）↔ `CharUI`（Control，绘制与交互）；headless smoke 直接驱动两者 |
| 字体 | `SystemFont`：PingFang SC（正文/粗体）；标题回退 Xingkai SC→STKaiti→Songti SC。未打包字体 |
| 输入 | 鼠标 + 键盘；触摸经 `emulate_mouse_from_touch` 映射 |
| 测试 | headless SceneTree smoke 132 项 → `CHARACTER_UI_SMOKE_OK checks=132` |

命令：

```bash
godot --path godot-character-ui                                  # 运行
godot --headless --path godot-character-ui --editor --quit       # 首次导入
godot --headless --path godot-character-ui --quit-after 600      # 600 帧 0 ERROR
godot --headless --path godot-character-ui -s tools/smoke_character_ui.gd
godot --path godot-character-ui -s tools/capture_character_ui.gd -- --shots
godot --path godot-character-ui --fixed-fps 30 -s tools/capture_character_ui.gd -- --video
godot --path godot-character-ui --resolution 1280x720 -s tools/perf_character_ui.gd
godot --headless --path godot-character-ui -s tools/dump_align_report.gd
python3 godot-character-ui/tools/gen_assets.py                   # 重新生成原创 PNG/SVG 资产
python3 godot-character-ui/tools/quantify_similarity.py          # 需本地参考帧（HTZ_REF_DIR）
```

## 2. 布局规格（1280×720）

**唯一来源：`scripts/ui_layout.gd`（`UILayout`）**。`RECTS` 为测量目标（1 位小数），`CIRCLES` 为圆心+直径；`place()/place_circle()` 取整到整数像素用于落位；F1 用未取整目标对比取整后的实时控件 → 偏差 0–1.45%。完整测量表/换算见 `docs/fidelity-1to1.md` §2–3；要点：

| 区域 | 1280×720 |
| --- | --- |
| 外框 / 内框 | `(20,50) 1237×662` 圆角 16（深蓝 `#0d3a68→#082c52` + 内圈 `#17567a→#0b2855`）；内框 `(35,60) 1206×642` 圆角 10，4 段渐变 |
| 标题条 | 顶部 0–60 原创 header 贴图（2560×120，2×）；标题块 `(182,9) 204×39`，字号 42 行楷回退，白 + 6px 深蓝描边 + 阴影 |
| 关闭钮 | 圆心 `(1264.4,55.3)` d 53（青铜环 + 米色内盘 + 棕 X） |
| 左半区 | 红徽记圆心 (96.7,108.6) d 37.7；名字 (181.7,93.7) 117.6×29.9；副行 (181.7,129)（新增）；笔标 (329.5,108) d 33.8；等级 (388.3,88.5) 85.8×31.2；! (526.5,109.3) d 36.4；立绘区 (67.3,153.4) 473.6×363.7（角色 323×340 @ (143,155)）；时装 (464.6,184.6) 79.5×85.7；? (129.2,543.1) d 49.4；方案钮 0/1/2 (219.8/275.4/331.1, 530.1) 44.5×37.7；星徽 (453.4,543.1) d 57.2；帮派/称谓标签与输入条、刷新钮 (464.6,654.8) d 36.4 |
| 右半区 | 官职钮 `(615.9,91) 93.7×47.2`；官职值 `(747.8,103.7)`；名誉 `(1071.4,92.2)`；经验标签/条/升级/礼包 `(607.4,159)/(691.1,161.3) 350.5×21.9/(1067.1,147.5) 97.9×47.2/(1202,171.1) d 43.8`；活力行 y 210.8–214.3；分隔线 y 255.7；6 行中心 y=303.0/357.1/412.4/466.6/522.4/576.0，图标 x=627.2 d 23，左名列 x=649.9、左值列 x=732.2、右名列 x=984.8、右值列右对齐 x=1104.1；↑ `(1202,572.5) d 46.1`；重置 `(1008.1,622.3) 187.5×55.9` |
| 加点方案弹窗 | 卡片 `(48.2,71.4) 546.3×614`（暗蓝半透明 `rgba(41,60,106,.955)`，右上斜向淡蓝光泽 sheen 0.55）；X `(596,76) 49.7×50.7`；标题块 `(255.4,94.5) 124.9×27.6`（字 33 金 + 5px 描边）；页签 `(71, 138.2/202.8/268.4) 136.2×38/39.2`；饼图圆心 `(318.6,197.6)/(490.3,197.6)/(318.6,385.3)` d 100.2；取消/确认 `(105,608.3) 183.1×55.3` / `(353.3,608.3) 184.5×55.3` |
| 弹窗内部（推断） | 推荐卡 `(238,132) 166×176`、`(411,132) 164×176`、`(238,320) 166×186`；其他行 `(238, 148/240/332) 338×82`；自定义 5 行中心 y=238/312/386/460/534（标签 x=248、− x=322、值框 x=352 116×40、+ x=494、d 42）；比例行 y=160；预览框 `(238,560) 338×34` |
| 新增控件 | `sub_line (181.7,129)`；分配 + x=1134 / − x=1164（行 1–5，d 24，仅潜力>0/已分配>0 显示）；明细卡 `(606,600) 390×92` |

### 2.1 色板（`scripts/theme_kit.gd`）

| Token | 值 | 说明 |
| --- | --- | --- |
| FRAME_TOP / BOTTOM / RIM / RIM_DEEP | `#0d3a68` / `#082c52` / `#17567a` / `#0b2855` | 深蓝外框（两层渐变） |
| PANEL_TOP / MID / MID2 / BOTTOM | `#7baad3` / `#9cc3ec` / `#9cc3ec` / `#689bcd`（mid 0.155 / mid2 0.76） | 面板 4 段渐变 |
| POPUP_TOP / MID / BOTTOM | `rgba(41,60,106,.955)` / `rgba(38,57,103,.955)` / `rgba(34,53,99,.955)`（mid 0.45） | 弹窗底，gloss_color=(0.55,0.85,1.35)，sheen 0.55 |
| BLUE_TOP / BOTTOM / BORDER | `#5db0f3` / `#47a2ef` / `#1e4f9e`（gloss 0.72） | 蓝钮（官职/升级/使用/取消方案/其他/自定义） |
| GOLD_TOP / BOTTOM / BORDER / TEXT | `#e6c63a` / `#e5c02c` / `#9a6416` / `#5a380c`（gloss 0.5） | 金钮（确认方案/重置属性/重开/弹窗确定） |
| CYAN_TOP / BOTTOM / BORDER | `#6edde0` / `#2fc0bc` / `#1c8b9c` | 选中页签 / 选中方案钮 |
| IDLE_TOP / BOTTOM / BORDER | `#74a8d6` / `#4a88c8` / `#2a5f9f` | 未选中页签 |
| EXP_TOP / BOTTOM；VIGOR_TOP / BOTTOM | `#7ddcb2`→`#3cbe8e`；`#e08ff4`→`#c36eec` | 经验/活力条填充 |
| BAR_EMPTY_TOP / BOTTOM | `#7399d1` / `#668ec8` | 进度条空槽 |
| TEXT_LABEL / TEXT_VALUE / TEXT_INK | `#4a80c8` / `#3f6fb0` / `#2f5f9f` | 属性名 / 属性值 / 官职值 |
| PIE_YELLOW / TEAL / RED / ORANGE | `#f5cc6a` / `#19dca5` / `#de6c84` / `#eda163` | 饼图（力/敏/体/耐），魔力 `#5aaaf7` |
| 百分比文字 / 弹窗标题 | `#2adcf4` / `#f8d05a` | |
| TOOLTIP_BG / BORDER | `rgba(30,52,90,.95)` / `#e9c56a` | 悬停提示 |

## 3. 节点树

```text
Main (Control, scripts/main.gd)  [数据 CharState + UI CharUI；_unhandled_key_input → ui.handle_key]
└── CharUI (Control 1280×720, scripts/ui/char_ui.gd)
    ├── bg TextureRect (assets/bg/scene_bg.png) + dim ColorRect(.28)
    ├── stage (Control, pivot 640,375；开场/关闭缩放淡入淡出)
    │   ├── frame / rim / inner (GradientRect；外框/内圈高光/4 段面板)
    │   ├── chrome (DrawProxy → _draw_chrome：header 贴图、标题、水印莲花、分隔线、角饰、卷轴/阁楼)
    │   ├── title marker、close_btn (RoundButton BRONZE_CLOSE)、tag_btn (TagPlaque 外观商城+流苏)
    │   ├── left_canvas (DrawProxy → _draw_left_canvas：底座光环、红徽记、笔标、星徽)
    │   ├── name_label / sub_line / pencil marker / level_label / bang_btn
    │   ├── char_area（char_glow + char_tex(yunli.svg) + FashionBadge）
    │   ├── help_btn、scheme_btns[0..2] (GlossButton)、emblem marker
    │   ├── clan_label/pill/value、title_label/pill/value、refresh_btn
    │   ├── rank_btn、rank_value、fame_label、exp_label、exp_bar (GradientBar)、lvl_btn、gift_btn
    │   ├── vigor_label、vigor_bar、use_btn
    │   ├── 6×(icon TextureRect + 左名/左值/右名/右值 Label(带 box meta) + 左右 hit Control)
    │   ├── alloc_plus[5] / alloc_minus[5] (RoundButton 24px，默认隐藏)
    │   ├── up_arrow (RoundButton ↑)、detail_proxy (DrawProxy → _draw_detail_card)、reset_btn
    ├── fx (FxLayer：4 角星粒子 + 扩散环)
    ├── add_dialog (AddPointDialog：dim/card/_canvas/_ribbon_canvas/_content/X/3 tabs/3 PieChart/OtherRow×3/custom panel/2 buttons)
    ├── reset_dialog (ResetDialog)、info_dialog (InfoDialog)
    ├── tooltip (DrawProxy)、toast (DrawProxy)
    ├── reopen_root（暗幕 + 「打开人物属性」金钮 + 提示）
    ├── fps_label (F3)
    └── overlay (AlignOverlay, z=90)
```

绘制层序：`stage` 内部按 `add_child` 顺序（frame→rim→inner→chrome→left_canvas→控件）；弹窗/提示条在 `stage` 之后；`overlay` 最后。

## 4. 数据模型（`scripts/char_state.gd`）

- 初始值（与参考帧一致）：`level=95`，`base=[136,105,678,105,203]`，`potential=0`，`allocated=[0,0,0,0,0]`，`exp=6155324/11897021`，`vigor=1910/1930`，`rank=正六品灵羽卫`，`fame=800`，`clan=青岚阁`，`title=云璃仙子`，`sect=灵汐谷`。
- 战斗属性公式（扁平项由初始值反解）：
  - 气血 = 1181 + 体质×10；魔法 = 1578 + 魔力×7；攻击 = round(1088.4 + 力量×0.7)；防御 = round(674.5 + 耐力×1.5)；
  - 速度 = round(199.0 + 敏捷×0.7 + (体质+力量+耐力)×0.1)；灵力 = round(268.2 + 魔力×0.7 + 体质×0.1 + 力量×0.4 + 耐力×0.1)；
  - 战力 = round(气血×0.8 + 魔法×0.3 + 攻击×3 + 防御×2 + 速度×1.5 + 灵力×1.2)（原创展示值）。
- 加点方案：`schemes_rec`（9力1敏 36.1% / 10力 27.6% / 1体8力1耐 6.9%）、`schemes_other`（8力2敏 5.2% / 1体7力2耐 4.4% / 2体6力2耐 2.1%，演示数据）、`custom_ratio`（默认 10力）、`active_scheme_id`、`slot_scheme_ids=[9力1敏,10力,1体7力2耐]`、`active_slot`。
- 方法：`add_point(i)/remove_point(i)/can_alloc/can_dealloc/reset_allocated()/level_up()/use_vigor(cost=10)/apply_scheme(id)/switch_slot(slot)/set_custom_ratio/scheme_by_id/ratio_label/ratio_preview/tooltip_for`；任何变更 `changed` 信号 → `CharUI.refresh()`。
- 语义：方案 = 未来每 10 点潜力的自动分配比例（对应参考自定义页「可分配比例 10」）；当前加点用 +/− 消耗/返还潜力；升级 = 等级+1、五维各+1、潜力+5、`exp -= exp_max`、`exp_max ×1.05`；重置 = 返还全部已分配点（不消耗道具，提示条说明）。

## 5. 交互与键盘

| 输入 | 行为 |
| --- | --- |
| 悬停属性名/图标/值（左右 12 行 hit 区） | `show_tooltip(key)`：深蓝金边提示，120ms 淡入；位置=行上方、越界钳制；移出隐藏 |
| 点击「潜力」行 / `P` / `A` | 打开加点方案（推荐页）；模态：底层全部操作被拦截 |
| 弹窗内 页签点击 / `1` `2` `3` / `Tab` / `Shift+Tab` | 推荐 / 其他 / 自定义；内容 0.14s 淡入；推荐饼图 0.42s 扫掠 |
| 弹窗内 `Enter` | 确认方案（自定义合计≠10 时拒绝并抖动卡片） |
| 弹窗内 `Esc` / X / 取消方案 | 关闭不改状态（自定义页左钮=预览方案切换） |
| 方案钮 `0/1/2` | 切换当前方案（`switch_slot`）+ 提示条 + 粒子 |
| 升级 / `L` | `level_up()` + 提示条 + 粒子 + 等级闪白 + 分配钮出现 |
| +/− 小钮 | `add_point/remove_point`；数值标签金色闪烁 0.45s；潜力>0 时潜力/潜力标签变橙 |
| 重置属性 / `R` | 确认框（显示可返还点数）→ 确认返还 + 提示条 + 粒子 |
| 使用 / `U` | 活力 −10 + 提示条 + 粒子；不足则提示 |
| ↑ / `Tab` | 属性明细卡（当前方案、已分配/剩余潜力、每 5 点预览） |
| 刷新圆钮 | 称谓 3 项循环（云璃仙子→灵汐传人→青云客） |
| 官职 / 外观商城竖牌 / 时装 / 礼包 / ! | 原创说明弹窗（InfoDialog），`Esc/Enter/X/关闭` 关闭 |
| 关闭钮 / `Esc` | 关闭面板（缩放 1→0.94 + 淡出 0.17s）→ 重开态；`Enter`/`P`/按钮重开（0.965→1，0.2s） |
| `F1` / `F3` | 对齐覆盖层 / FPS+dc 文本 |

## 6. 动效参数

| 动效 | 实现 | 时长 / 曲线 |
| --- | --- | --- |
| 开面板 | stage scale 0.965→1 + alpha 0→1（pivot 640,375） | 200ms Cubic EaseOut |
| 关面板 | stage scale 1→0.94 + alpha 1→0 → 重开态淡入 | 170/160ms + 150ms |
| 弹窗打开 | card scale 0.94→1 + alpha 0→1；饼图扫掠（延迟 0/40/80ms） | 200ms Cubic EaseOut；扫掠 420ms |
| 弹窗页签切换 | content alpha 0→1；按钮 kind 即时切换 | 140ms |
| 饼图选中 | 金环 + 扩散环（`_pulse` 衰减） | ~0.38s |
| 确认被拒 | 卡片 x 抖动 +8/−6/回位 | 40/50/50ms |
| 角色呼吸 | `char_tex.y = 2 + sin(t×1.7)×3`；光晕 alpha 0.52±0.10 | 持续，周期 ≈3.7s |
| 底座光环 | 12 个光点绕椭圆旋转（`_t×0.15`） | 持续 |
| tooltip | alpha 0.25→1 / 隐藏 | 120ms Sine |
| toast | 淡入 / 停留 / 淡出 | 120ms / 1.65s / 250ms |
| 数值闪烁 | modulate → (1.25,0.95,0.55) → 白 | 450ms Sine |
| 粒子 | FxLayer：n 个 4 角星（生命 0.45–0.85s，重力 60）+ 扩散环（0.38s） | 升级 26+10 粒；方案/重置 18–20 粒 |
| 悬停 | 按钮提亮（top +14%、bottom +12%）+ 外发光 alpha 0.30（不缩放，保持 F1 几何稳定） | 即时 |
| 升级等级闪白 | 等级标签 modulate → (1.3,1.0,0.55) → 白 | 500ms |

## 7. 资产管线（全部原创）

- `tools/gen_assets.py`（PIL + numpy，随机种子 20261215）：
  - `assets/bg/scene_bg.png` 2560×1440：原创白天庭院（天空渐变、日晕、三层远山、雾带、石板广场、三座重檐阁楼剪影、桃树、灯笼、云）；
  - `assets/ui/header_strip.png` 2560×120：深蓝标题条（屋檐剪影、雾、金色星点、底边亮线）；
  - `assets/ui/watermark_lotus.png` 640×640：白描莲花 + 水波（16% 透明叠在属性区右侧）；
  - `assets/ui/pavilion.png` 320×280：右下金色重檐小阁楼；`assets/ui/scroll_deco.png` 200×340：左下竹轴卷轴 + 红幡 + 流苏；`assets/ui/glow.png` 256×256；
  - `assets/icons/stat_{hp,mp,atk,def,spd,spi,xin}.svg` 48×48：圆角菱形渐变底 + 白色符号（心/滴/箭/盾/电/四芒星）。
- `assets/char/yunli.svg`（手写 760×800）：原创 Q 版角色「云璃」——蓝发高马尾+双马尾、青色飘带、金月云发饰、云纹法袍（蓝/白/金）、玉坠腰带、团扇、云灵伙伴；Godot SVG 导入（默认 1× 线性过滤）；显示 323×340（KEEP_ASPECT_CENTERED）。
- UI 其余（面板/弹窗/按钮/进度条/饼图/圆钮/角饰/水印线/提示条/粒子）全部由 GDScript `_draw()` + `shaders/rounded_gradient.gdshader` 实时绘制，无位图切图。
- 质量策略：线性过滤、无像素风；图标/角色矢量，标题条/背景/装饰 2× 位图。

## 8. 复用 / 新做（诚实清单）

| 项 | 类型 | 来源/说明 |
| --- | --- | --- |
| 测量驱动 1:1 方法、归一化映射、F1 覆盖层结构（金色虚线=目标 / 青色=实现 / 品红=新增、anchor 模式、`report()` 结构） | 复用（思路/结构） | `godot-inventory-ui/docs/fidelity-1to1.md`、`scripts/ui/align_overlay.gd`（T-20261121-015）；本项目的目标表、条目、绘制均为新写 |
| `rounded_gradient.gdshader` + `GradientRect` | 复用并扩展 | 来自 `godot-inventory-ui`（2 段）；新增 `mid2_color/mid2_pos` 4 段与 `gloss_color` 参与 sheen（弹窗淡蓝光泽） |
| `ThemeKit` / `GlossButton` / `RoundButton` / `GradientBar` / `PieChart` / `DrawProxy` / `FxLayer` | 新写 | 参考 `godot-inventory-ui` 的 `theme_kit.gd`/`ui_button.gd` 的组织方式，代码为新写（按钮去缩放悬停、圆钮 _draw 渐变盘、条形渐变带、饼图扇区动画等） |
| `CharState`、`CharUI`、`AddPointDialog`（含 OtherRow）、`ResetDialog`、`InfoDialog`、`AlignOverlay` | 新写 | 全部本任务新写 |
| 角色立绘、背景、标题条、阁楼、卷轴、莲花、图标、装饰 | 新做（原创） | 不复制任何参考图像/图标/角色 |
| `tools/gen_assets.py`、`tools/capture_character_ui.gd`、`tools/perf_character_ui.gd`、`tools/dump_align_report.gd`、`tools/quantify_similarity.py`、`tools/smoke_character_ui.gd`、`tools/preview_svg.gd` | 新写 | capture 参考了 inventory 的 SubViewport 截图/逐帧 JPEG 录屏结构 |
| `tech_refs` | — | `docs/workflows/game-replication-playbook.md`（1:1 分层口径、证据三层、媒体/门禁）；`godot-inventory-ui/docs/fidelity-1to1.md` + `docs/TECH.md`（测量驱动 1:1 / F1 / 原创资产管线）；`game-tech/INDEX.md` 无 UI 类条目（最接近 GT-T01 流程），未引用渲染方案；`game-assets/MANIFEST.json` asset_ids = `[]`（无复用共享资产） |
| 新增可沉淀经验 | 候选 | 「4 段圆角渐变 + 按区域中位数回调节奏（ΔE 采样→调色→复测）」；「Label 最小行高导致 F1 尺寸偏差 → box 包装 + 整数落位」；可后续抽为 `game-tech` 条目 |

## 9. 验证与性能

- **Smoke**（`tools/smoke_character_ui.gd`，132 项）：覆盖 boot/默认数值、F1 主界面与弹窗（≥60/≥11 条、max ≤3%）、tooltip（文案/越界/显隐）、加点方案三页签（饼图/其他行/自定义步进器/合计校验/预览/确认/取消）、模态拦截、方案快捷钮、升级与 +/− 联动公式、明细卡、重置（取消/确认/0 点提示）、5 个信息弹窗、使用活力、称谓循环、关闭/重开、Esc 层级、交互后 F1 复测。
- **headless 600 帧**：0 ERROR / 0 WARNING。
- **性能**（`docs/perf.json`；1280×720 窗口、vsync off、`Engine.max_fps=0`、fresh 进程、60 帧预热、8s 采样，Intel HD Graphics 6000 / i7-5650U）：

| 场景 | 帧数 | avg FPS | P50 ms | P95 ms | P99 ms | 1% low FPS | draw calls |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 主界面 idle | 662 | 82.73 | 11.42 | 18.03 | 30.77 | 22.16 | 295 |
| 加点方案弹窗（推荐） | 535 | 66.77 | 14.26 | 21.68 | 31.28 | 21.75 | 402 |
| 分配刷新压测（12+/12− 轮换） | 475 | 79.05 | 12.32 | 17.12 | 21.53 | 34.63 | 335 |

  预算（avg ≥30 FPS、P95 ≤33.3 ms）：**PASS**。1% low 在 idle/弹窗场景为 21.8–22.2 FPS（P99 30.8–31.3 ms 的尾部尖峰，来自共享主机调度）；如需压低可减少 `_draw()` 文本即时绘制（缓存为纹理）或把 12 个数值标签合并绘制。
- **相似度**（`docs/similarity_report.json`）：几何 98.55（max 1.449%）、色板 100（22/22 ΔE76≤5，mean 2.02）、覆盖 78.79（26/33，保守口径）、交互 100 → 综合 **95.18**（目标 ≥95，PASS）。

## 10. 媒体生成

```bash
godot --path godot-character-ui -s tools/capture_character_ui.gd -- --shots           # 15 张 1920x1080 PNG
godot --path godot-character-ui --fixed-fps 30 -s tools/capture_character_ui.gd -- --video   # 300 帧 JPEG → /tmp/char_ui_frames
ffmpeg -y -framerate 30 -i /tmp/char_ui_frames/frame_%04d.jpg -c:v libx264 -pix_fmt yuv420p -crf 20 -preset medium -movflags +faststart docs/media/character_ui_demo.mp4
ffmpeg -y -i docs/media/character_ui_demo.mp4 -vf "fps=12,scale=880:-1:flags=lanczos,split[s0][s1];[s0]palettegen=max_colors=160[p];[s1][p]paletteuse=dither=bayer:bayer_scale=4" docs/media/character_ui_demo.gif
```

视频脚本（10s/300 帧）：悬停 tooltip → 打开加点方案（推荐）→ 切换饼图选择 → 其他页 → 自定义页（−/+ 调整比例、预览）→ 确认 → 升级（+5 潜力）→ 连续加点 → 重置确认 → 确认返还 → 关闭 → 重开。

## 11. 已知限制 / 后续

- 参考最高清 902×625（非 1080p）；16:9 适配采用分轴归一化 + 圆形保持正圆（见 fidelity §8）。
- 系统 CJK 字体回退（PingFang SC / 行楷回退）；跨平台需自带 OFL 字体。
- 「其他」页签内容、自定义页行距、重置/信息弹窗为推断或新增；外观商城/称谓/官职为原创占位。
- draw calls 295–402（2D legacy GL 逐 draw 调用计数），在预算内但可进一步合批。
- 触摸双击不适用；所有交互为单击/悬停 + 键盘。
- 未做存档/音效/联网。

## 12. 文件清单

```text
godot-character-ui/
├── project.godot  scenes/main.tscn  CREDITS.md  README.md
├── shaders/rounded_gradient.gdshader
├── scripts/main.gd  char_state.gd  theme_kit.gd  ui_layout.gd  gradient_rect.gd
│   └── ui/ char_ui.gd  add_point_dialog.gd  align_overlay.gd  draw_proxy.gd
│           fx_layer.gd  gloss_button.gd  gradient_bar.gd  info_dialog.gd
│           pie_chart.gd  reset_dialog.gd  round_button.gd
├── assets/char/yunli.svg  assets/bg/scene_bg.png
│   assets/ui/{header_strip,watermark_lotus,pavilion,scroll_deco,glow}.png
│   assets/icons/stat_{hp,mp,atk,def,spd,spi,xin}.svg
├── tools/ gen_assets.py  capture_character_ui.gd  smoke_character_ui.gd
│          perf_character_ui.gd  dump_align_report.gd  quantify_similarity.py  preview_svg.gd
└── docs/ fidelity-1to1.md  TECH.md  迭代记录.md  复刻来源与效果对照.md
          perf.json  align_report.json  similarity_report.json
          media/character_ui_demo.{mp4,gif}  media/screenshots/*.png（15 张）
```
