# CREDITS · 云璃 · 人物属性（T-20261214-005）

## 原创资产（本项目所有，随仓库分发）

| 资产 | 路径 | 生成方式 | 许可 |
| --- | --- | --- | --- |
| 角色立绘「云璃」 | `assets/char/yunli.svg`（760×800 SVG，手写矢量） | 本次任务原创绘制（蓝发双马尾、金月云发饰、云纹法袍、团扇、云灵） | 项目原创 |
| 背景场景 | `assets/bg/scene_bg.png`（2560×1440） | `tools/gen_assets.py`（PIL/numpy 程序化：天空渐变、远山、阁楼剪影、桃树、灯笼、云） | 项目原创 |
| 标题条 / 水印莲花 / 阁楼 / 卷轴 / 光晕 | `assets/ui/header_strip.png`、`watermark_lotus.png`、`pavilion.png`、`scroll_deco.png`、`glow.png` | `tools/gen_assets.py` | 项目原创 |
| 属性图标 ×6 + 应用图标 | `assets/icons/stat_{hp,mp,atk,def,spd,spi,xin}.svg`（48×48） | `tools/gen_assets.py` 输出 SVG 模板（圆角菱形渐变 + 白色符号） | 项目原创 |
| UI 其余视觉（面板/弹窗/按钮/条/饼图/圆钮/角饰/粒子/提示条） | `scripts/ui/*.gd` `_draw()` + `shaders/rounded_gradient.gdshader` | GDScript 实时绘制 | 项目原创（代码） |
| 文案（角色名、门派、帮派、称谓、官职、说明弹窗、提示条） | 各脚本与数据 | 本次任务原创 | 项目原创 |

**沿用的非创作性内容**：参考界面中的通用功能标签（人物属性/加点方案/推荐/其他/自定义/取消方案/确认方案/预览方案/可分配比例/官职/名誉/经验/活力/升级/使用/重置属性/帮派/称谓/时装/外观商城/气血/魔法/攻击/防御/速度/灵力/体质/魔力/力量/耐力/敏捷/潜力/使用中）与数值（95 级、五维 136/105/678/105/203、战斗属性 2541/2313/1563/832/433/637、经验 6155324/11897021、活力 1910/1930、名誉 800、推荐组合 9力1敏/10力/1体8力1耐及 36.1%/27.6%/6.9%、悬停提示「1点魔力增加0.7点灵力」）。这些是游戏机制中的通用术语与事实性数值，不构成受版权保护的表达。

## 复用（本仓库内，非第三方）

| 来源 | 复用内容 | 说明 |
| --- | --- | --- |
| `godot-inventory-ui/`（T-20261121-014/015/017） | 测量驱动 1:1 方法、F1 对齐覆盖层结构、2 段圆角渐变 shader 与 `GradientRect` 模式、`ThemeKit`/按钮类组织方式、SubViewport 截图/录屏脚本结构 | 仅复用思路/代码结构；shader 扩为 4 段；目标表、全部 UI 代码、美术、文案均为本项目新做，未复制其美术/图标/文案/数据 |

## 字体

- 运行时使用系统字体回退：`PingFang SC`（正文/粗体）、`Xingkai SC → STKaiti → Kaiti SC → Songti SC → STSong`（标题）。**未打包/分发任何字体文件**。跨平台发布请自带 OFL 字体（如 Noto Sans SC / Noto Serif SC）并随附许可。

## 工具

| 工具 | 版本 | 用途 | 许可 |
| --- | --- | --- | --- |
| Godot Engine | 4.6 stable（GL Compatibility） | 运行时、截图、视频帧、性能探针、headless smoke | MIT |
| Python 3 + Pillow + NumPy | Pillow 12.2.0 | 程序化资产生成、参考帧测量、ΔE 量化 | PSF / HPND / BSD |
| ffmpeg / ffprobe | 8.0.1 | MP4 编码、GIF 转换、时长核验 | LGPL/GPL（按构建） |

## 参考（仅研究，未入库、未复制）

- 《幻唐志：逍遥外传》（多益网络）游戏内界面截图：官方手游资讯 `https://htzsy.duoyi.com/news/news_27889.shtm`、7723 攻略 `https://www.7723.cn/strategy/404422.html`、官方 `https://htz.duoyi.com/news/news_29339.shtm`。仅用于本地布局/配色/信息层级测量与风格研究；截图本体存放于 `~/Documents/private-assets/htz-char-refs/`（仓库外），**不在本仓库、不进构建、不随包分发**。
- 未使用任何参考游戏的 Logo、角色立绘、图标、UI 切图或受版权保护的文案；「幻唐志」「神武」未作为产品名、标题或品牌出现。
- 参考帧逐张清单（URL、访问日期 2026-12-15、分辨率、用途）见 `docs/复刻来源与效果对照.md` 与本地 `~/Documents/private-assets/htz-char-refs/README.md`。
