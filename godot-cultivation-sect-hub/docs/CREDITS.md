# CREDITS · 《拾烬行 · 回焰坪》原创修仙宗门 Hub 美术/UI pass

- 任务：T-20261129-008（game-artist）+ T-20261130-009 retry + **T-20261130-010 收尾验证**；父线程 T-20261129-007（brief）。
- 日期：2026-11-29 / 30。
- 范围：`godot-cultivation-sect-hub/` 的美术/UI/场景/VFX 预览资产与 `preview.tscn`。**不含玩法/交互/数值**（T-009 engineer）。

## 原创声明

本目录中的全部图像资产（背景、建筑、道具、角色、头像、UI、VFX）均由本仓库
`tools/art_gen/` 中的 Python 脚本（Pillow + NumPy + fontTools）从基本图形、渐变、
噪声与手工坐标生成。**没有**使用、描摹、图生图、拼接或取色任何参考游戏/第三方
游戏的截图、角色、建筑、水池、UI、图标、Logo、BGM、音效或字体。

本 pass 未使用 Tripo / Blender / 任何外部 3D 或 2D 模型库。原 brief 建议“3 渲 2”，
本 pass 按任务允许的“原创低模或 2D 等轴素材”选择了 2D 手绘式 2.5D 资产（不跑
运行时 3D）；pivot、锚点、尺寸、9-slice 均已写入 `docs/ART_MANIFEST.md` 与
`assets/art/asset_manifest.json`。若后续改走 3 渲 2，必须重新做美术复评与 manifest。

参考图（用户 2026-11-29 附图）只用于人工抽象分析信息层级（顶部资源 / 中心水池 /
四周建筑 / 右侧活动 / 底部导航 / 任务横幅 / 聊天）；**未进入仓库、构建、宣传物料，
未喂给任何模型，未作为调色板或描图底稿**。

## 角色 / 世界 / 命名

沿用 T-20261128 项目已原创的《拾烬行》IP：

| 名称 | 来源 |
| --- | --- |
| 拾烬行、拾烬宗、沈砚秋、岑灼、桑小满 | T-20261128 项目原创 |
| 回焰坪、承烬殿、回春丹房、砺锋台、青芜田、归山渡、烬鲤池、长明灯台 | 本线程新增原创或新组合 |
| 陆青禾、顾砺、阿萤、陶九、柳渡、新任执事 | 本线程新增原创 |
| 长明灯 / 锦鲤 / 丹房 / 灵田 / 山门 / 灵石 / 香火 / 炼气 / 讨伐 / 仙友 / 背包 / 出城 | 修仙品类通用词 |

发布前由 owner 完成商标与角色名检索；未检索前只作 demo 代号。

## 字体（SIL OFL 1.1）

| 字体 | 来源 | 输出 | 许可 |
| --- | --- | --- | --- |
| Noto Sans SC Regular / Bold | Google Fonts（The Noto Project Authors） | `assets/fonts/NotoSansSC-*.otf`（约 152–153 KB，**702 字形子集**） | `assets/fonts/OFL-NotoSansSC.txt` |
| Noto Serif SC Bold / Black | Google Fonts（The Noto Project Authors） | `assets/fonts/NotoSerifSC-*.otf`（约 211 KB，**702 字形子集**） | `assets/fonts/OFL-NotoSerifSC.txt` |

字体子集由 `tools/art_gen/build_fonts.py` 从上游可变字体实例化并裁剪；T-009 retry 从
410 扩到 702 字形，新增文案需重跑该脚本（否则 Godot 会回退到系统 CJK 字体）。字体仅用于
本项目排版，未修改字形。

## 工具与资产来源审计

| 目录 | 内容 | 生成器 |
| --- | --- | --- |
| `assets/art/bg/` | 1080×2400 晨光石坪/远山雾 | `ground.py` |
| `assets/art/build/` | 5 建筑 + 池 + 灯台 + 接触阴影 + 金绸/L2 overlay | `buildings.py` |
| `assets/art/props/` | 22 件道具（树/竹/石灯/旗/炉/水缸/茶桌/货担/草把等） | `props.py` |
| `assets/art/chars/` | 9 角色 ×4 idle 帧（400×520） | `characters.py` |
| `assets/art/avatars/` | 9 ×256 圆形头像 | `characters.py` |
| `assets/art/fx/` | 灯焰/水波/灵潮/烟/余烬/落叶/星光/升阶/锦鲤/glow/阴影 | `vfx.py` |
| `assets/art/ui/` | 9-slice/图标/头像环/红点/进度/顶部/底部渐隐 | `ui.py` |
| `assets/art/asset_manifest.json` | **189** 个条目的尺寸/pivot/动画/许可/来源 | `build_assets.py` |
| `docs/art/ui_kit_board.png` | UI 状态板 | `ui.py` |

- 完整尺寸/锚点/动画帧率见 `docs/ART_MANIFEST.md`。
- 质量门禁：`python3 tools/art_gen/verify_assets.py` 必须输出 `ASSETS_VERIFY_OK files=189 checks=1022`。
- 任何无法追溯到 `tools/art_gen/` 的图像不得进入构建。
- 参考游戏/第三方素材未进入本目录；仓库中没有 `.jpg` 图像资产。
- T-20261130-010 未新增/替换第三方资产、未调用图生图/外部生成服务；仅修正 `ui.py` 中顶部/底部渐隐的 alpha 方向并重建 2 个 PNG（`ui_top_fade.png` / `ui_bottom_fade.png`，尺寸不变）。

## 证据与工具

- Godot 4.6 GL Compatibility（真实 GPU：Intel HD Graphics 6000 / OpenGL 4.1）。
- Pillow 12 + NumPy（程序化绘制/后处理）、fontTools（字体子集）、ffmpeg（GIF/MP4）。
- 截图/GIF/MP4/日志：`docs/shots/`；UI 状态板与 contact sheets：`docs/art/`。
- T-010 证据：`docs/art/contact_fade_fix.png`（渐隐 before/after）、`docs/shots/perf_preview.log`、`docs/shots/headless_preview.log`。
- Skills（T-010 实际读取）：`gamedev-router`（选路）→ `create-game-assets`（资产清单/校验/许可）+ `game-ui-ux`（HUD 对比/安全区/可读性）。未调用图像生成 Skill 或外部生成服务。

## 边界

- 未改其他项目；未改 `scenes/`/`scripts/`/`data/` 的玩法层（除本项目的 `preview.tscn`、`scripts/preview.gd`、`scripts/hud.gd` 美术预览）。
- T-010 只改 `tools/art_gen/ui.py` 的渐隐方向、2 个派生 PNG、`scripts/hud.gd` 副标题颜色/描边，以及 README/CREDITS/ART_MANIFEST/ART_HANDOFF/ART_SELFCHECK/迭代记录与证据；未写玩法逻辑。
- 本 pass 不做 QA 验收、不做独立美术复评；由 `game-qa-lead` 与 `game-art-director` 独立完成。
