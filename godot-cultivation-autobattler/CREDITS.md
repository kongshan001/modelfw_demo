# CREDITS · 《拾烬行》（T-20261128-002 美术 / T-20261128-003 工程）

本目录所有图像资产均为**原创程序化生成**，由本仓库 `tools/art_gen/` 中的
Pillow + NumPy 脚本从基本图形、渐变与噪声生成；没有使用、描摹、图生图或
拼贴任何参考游戏/第三方游戏的图片、UI、角色、Logo、字体或音频。

- 设计输入：`docs/design/cultivation-autobattler-brief.md`（T-20261128-001，Game Designer）
- 实现：T-20261128-002，game-artist worker（2026-11-28）
- 世界/角色/Boss/文案：拾烬宗、长明炉、蚀灵、沈砚秋、岑灼、桑小满、噬脉傀·赤炉
  等均为本项目原创命名与造型；发布前需由 owner 完成商标检索。
- 参考截图：仅用于抽象信息层级分析，**未**复制进仓库、构建或宣传物料。

## 字体（OFL 1.1）

| 字体 | 来源 | 文件 | 许可 |
| --- | --- | --- | --- |
| Noto Sans SC Regular / Bold | Google Fonts（The Noto Project Authors） | `assets/fonts/NotoSansSC-*.otf`（约 162 KB，480 字形子集） | `assets/fonts/OFL-NotoSansSC.txt` |
| Noto Serif SC Bold / Black | Google Fonts（The Noto Project Authors） | `assets/fonts/NotoSerifSC-*.otf`（约 221–230 KB，480 字形子集） | `assets/fonts/OFL-NotoSerifSC.txt` |

字体子集由 `tools/art_gen/build_fonts.py` 从上游可变字体实例化并裁剪；新增
文案需要重跑该脚本（否则 Godot 回退到系统 CJK 字体）。字体仅用于本项目
美术/UI 排版，未修改字形设计。

## 工具

- Python 3.13 + Pillow 12.2 + NumPy（程序化绘制）
- fontTools（Noto 可变字体实例化/子集化）
- Godot 4.6（`art_preview.tscn` 合成、真实 GPU 截图）
- ffmpeg（GIF/MP4 编码）

## 资产来源审计

| 目录 | 内容 | 生成器 |
| --- | --- | --- |
| `assets/art/chars/` | 3 角色 512px 战斗帧/头像/立绘 | `chibi.py`、`build_assets.py` |
| `assets/art/enemies/` | 4 蚀灵 256px | `enemies.py` |
| `assets/art/boss/` | 噬脉傀·赤炉 768px + 头像 | `enemies.py` |
| `assets/art/bg/` | 1080×2400 三层场景 | `bg.py` |
| `assets/art/ui/` | 面板/卡框/按钮/图标/Logo/结算 | `ui.py` |
| `assets/art/vfx/` | 8 组 × 8 帧 256px | `vfx.py` |
| `assets/art/atlas/` | 2048 战斗图集、1024 UI 图集、manifest | `build_assets.py` |

完整尺寸/帧数/锚点/9-slice 见 `assets/art/atlas/manifest.json` 与
`docs/ART_MANIFEST.md`。若发现任何资产无法追溯到本仓库生成器，不得进入构建。

## T-20261128-003 · 可玩 vertical slice（工程接入）

- **角色**：game-engineer worker；只做玩法/数据/UI 接线/验收工具/证据。
- **不新增图像资产**：角色/敌人/Boss/场景/UI/VFX/图集全部沿用 T-002（生成器与来源见上文）。
  未使用、描摹、图生图或拼贴参考游戏素材。
- **字体**：沿用 OFL Noto Sans/Serif SC 子集（The Noto Project Authors，OFL 1.1）；
  T-003 因新增运行时文案，在 `tools/art_gen/build_fonts.py` 增加补充字符并重跑子集，
  当前 531 字形；许可文件未变（`assets/fonts/OFL-*.txt`）。
- **代码与数据**：`scripts/battle_sim.gd`、`scripts/battle.gd`、`data/*.json`、`scenes/battle.tscn`、
  `tools/*.gd` 均为本项目原创；无第三方运行时依赖。
- **工具**：Godot 4.6（headless + 真实 GPU）、ffmpeg（MP4/GIF 编码）、fontTools（字体子集）、
  Pillow（截图裁剪/尺寸检查）；未使用参考游戏资产。
- **音频**：无（P1）。
- **参考图**：仍仅用于抽象信息层级分析；仓库/构建/证据中无参考游戏图片。
- **许可/商标**：发布前由 owner 完成商标检索；本 pass 不改变 T-002 的原创声明。

