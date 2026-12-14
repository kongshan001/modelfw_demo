# 云璃 · 人物属性 — Godot 4.6 1:1 界面复刻 Demo

> T-20261214-005 · Godot 4.6 stable（GL Compatibility）· 1280×720 逻辑 / 1920×1080 截图 · 全原创资产
>
> 以《幻唐志：逍遥外传》手游「人物属性」界面与「加点方案」弹窗为参考，用 Godot 做 1:1 布局/配色/字号/信息层级/交互语言的复刻。角色、背景、图标、文案与产品名（「云璃 · 人物属性」）均为原创；参考截图只存本地，不入库。

## 效果展示

![总览：人物属性主界面（1920×1080）](docs/media/screenshots/01_overview_1920x1080.png)

![加点方案 · 推荐页（三饼图 + 使用中）](docs/media/screenshots/03_addpoint_rec_1920x1080.png)

![F1 对齐检查覆盖层（金虚线=参考目标，青框=当前实现）](docs/media/screenshots/09_alignment_overlay_1920x1080.png)

![10s 实机演示](docs/media/character_ui_demo.gif)

10s 实机视频（1920×1080 / 30fps / 10.0s）：[`docs/media/character_ui_demo.mp4`](docs/media/character_ui_demo.mp4)

更多截图（15 张，1920×1080）：`docs/media/screenshots/` —— 悬停提示（`02`，与参考同文案「1点魔力增加0.7点灵力」）、推荐选中（`04`）、自定义含预览（`05`）、其他页（`06`）、升级加点联动（`07`）、属性明细卡（`08`）、弹窗 F1 覆盖层（`10`）、重置确认（`11`）、重置后（`12`）、官职弹窗（`13`）、关闭态（`14`）、重开（`15`）。

## 量化结果（实测，见 `docs/similarity_report.json` / `docs/perf.json`）

| 维度 | 指标 | 实测 | 门槛 |
| --- | --- | --- | --- |
| 几何 | F1 最大偏差（主界面 62 条 + 弹窗 11 条计入） | **1.449%**（弹窗标题块）；主界面 1.186%；均值 0.36% | ≤3% ✅ |
| 色彩 | 22 个关键色样 ΔE76 | 22/22 ≤5；均值 **2.02**，最大 **4.97**（ΔE2000 最大 3.75） | ΔE ≤5 ✅ |
| 参考元素覆盖 | 参考可见 UI 元素 | **26/26** 全部实现；7 项原创替代/新增/推断单列（保守口径 26/33 = 78.79%） | 列出不可测项 ✅ |
| 相似度综合 | 0.40·几何 + 0.30·色彩 + 0.20·覆盖 + 0.10·交互 | **95.18** | ≥95 ✅ |
| 交互回归 | headless smoke | **132/132**，`CHARACTER_UI_SMOKE_OK` | ≥60 ✅ |
| 稳定性 | headless 600 帧 | 0 ERROR / 0 WARNING | 0 ERROR ✅ |
| 性能 1280×720 | Intel HD Graphics 6000，vsync off，fresh 进程，60 帧预热 + 8s | 主界面 **82.73 FPS / P95 18.03 ms**；弹窗 66.77 / P95 21.68 ms；加点刷新 79.05 / P95 17.12 ms；dc 295–402；1% low 21.8–22.2（长尾） | avg ≥30、P95 ≤33.3 ✅ |

## 运行

```bash
godot --path godot-character-ui                                    # 打开即人物属性窗口（1920×1080 窗口，1280×720 逻辑）
godot --headless --path godot-character-ui -s tools/smoke_character_ui.gd
godot --headless --path godot-character-ui --quit-after 600
godot --path godot-character-ui -s tools/capture_character_ui.gd -- --shots
godot --path godot-character-ui --fixed-fps 30 -s tools/capture_character_ui.gd -- --video
godot --path godot-character-ui --resolution 1280x720 -s tools/perf_character_ui.gd
godot --headless --path godot-character-ui -s tools/dump_align_report.gd
python3 godot-character-ui/tools/quantify_similarity.py            # 需要本地参考帧（HTZ_REF_DIR，默认 ~/Documents/private-assets/htz-char-refs）
```

## 界面与交互

- **人物属性主界面**：标题「人物属性」+ 青铜关闭钮；左侧「外观商城」竖牌；原创角色「云璃」展示位（呼吸/光环）、红色徽记、名字/等级/详情、时装徽章、帮助、方案 0/1/2、星徽、帮派/称谓与刷新；右侧官职+名誉、经验条（绿）+升级+礼包、活力条（品红）+使用、六项战斗属性 × 五维+潜力（菱形图标、参考同值 2541/2313/1563/832/433/637 · 136/105/678/105/203 · 潜力 0）、↑ 明细、重置属性。
- **悬停提示**：悬停 12 个属性名/图标 → 深蓝金边提示（灵力 = 参考原文「1点魔力增加0.7点灵力」）。
- **加点方案弹窗**（点击潜力行 / `P`）：页签 **推荐 / 其他 / 自定义**（点击或 `1/2/3`/`Tab`）；推荐 = 3 个占比饼图（9力1敏 36.1% 使用中 / 10力 27.6% / 1体8力1耐 6.9%，扫掠动画、点击选中）；其他 = 方案列表；自定义 = 可分配比例 10 + 五行 −/值/+ 步进器 + 预览方案 + 合计=10 校验；取消方案 / 确认方案 / X / `Esc` / `Enter`。
- **升级与加点联动**：`升级`/`L` → Lv+1、五维 +1、潜力 +5、经验重置并需求 ×1.05，潜力行旁出现 +/− 小圆钮；+ 消耗 1 潜力加属性，− 返还；六项战斗属性按公开规则实时重算并闪烁；潜力 0 时 + 禁用。
- **重置属性**：确认框显示可返还点数 → 确认全部返还并恢复五维（不消耗道具）。
- **其他**：`使用`/`U` 活力 −10；刷新圆钮循环 3 个原创称谓；官职/外观商城/时装/礼包/`!` 打开原创说明弹窗；关闭（缩放淡出）→ 重开态（`Enter`/按钮重开）；`F3` 帧率；`F1` **对齐检查覆盖层**。

## 文档

- [`docs/fidelity-1to1.md`](docs/fidelity-1to1.md)：参考测量表、归一化、F1 误差表、字号校准、ΔE 色板、例外项、相似度公式、交互回归清单
- [`docs/复刻来源与效果对照.md`](docs/复刻来源与效果对照.md)：来源 URL/访问日期/分辨率、原界面、我们的实现、差异对照、许可边界
- [`docs/TECH.md`](docs/TECH.md)：布局常量、节点树、数据模型、状态机、动效参数、资产管线、复用/新做、性能
- [`docs/迭代记录.md`](docs/迭代记录.md)：R0–R5 每轮改动、缺陷与修复、调色记录
- [`CREDITS.md`](CREDITS.md)：原创资产、复用、字体、工具、参考边界
- 原始数据：`docs/align_report.json`、`docs/similarity_report.json`、`docs/perf.json`

## 目录

```text
godot-character-ui/
├── project.godot  scenes/main.tscn
├── scripts/ (char_state, theme_kit, ui_layout, gradient_rect, main) + ui/ (char_ui, add_point_dialog, align_overlay, …)
├── shaders/rounded_gradient.gdshader      # 4 段圆角渐变（复用 inventory 2 段版并扩展）
├── assets/char/yunli.svg  assets/bg/  assets/ui/  assets/icons/   # 全部原创
├── tools/ (gen_assets.py, smoke_character_ui.gd, capture_character_ui.gd, perf_character_ui.gd, dump_align_report.gd, quantify_similarity.py, preview_svg.gd)
└── docs/ (fidelity-1to1.md, TECH.md, 迭代记录.md, 复刻来源与效果对照.md, *.json, media/)
```

## 边界与限制

- 参考帧只在本地 `~/Documents/private-assets/htz-char-refs/`，**不入库**；仓库内只有测量数值、hex 与原创资产。
- 未找到官方 1920×1080 角色属性界面截图（最高清 902×625）；16:9 适配为分轴归一化 + 圆形保持正圆（详见 fidelity §8）。
- 角色立绘/背景/图标造型/说明文案为原创替代；「其他」页签内容、自定义页行距、重置与信息弹窗为推断或新增；外观商城/称谓/官职为占位说明。未实现存档/音效/联网。
- 系统 CJK 字体回退（PingFang SC / 行楷回退）；跨平台发布建议自带 OFL 字体。
- 性能 1% low 在 22 FPS 左右（P99 30.8–31.3 ms 尾部），avg/P95 均达标；如需进一步压低可缓存文本绘制。
