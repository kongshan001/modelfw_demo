# CREDITS · 灰潮 · 断锋 / Ashen Tide

## 1. 运行时资产

| 资产 | 用途 | 来源 | 许可 / 署名 |
| --- | --- | --- | --- |
| `assets/shared/kaykit-knight/Knight.glb` | 玩家「断锋行者」、盾骸卫精英 | KayKit Character Pack · Kay Lousberg；经本仓库 `game-assets` 库 `kaykit-knight` 导入（canonical: `godot-garden/assets/models/kaykit/Knight.glb`） | **CC0-1.0**；保留原文件，未随包附带额外许可文本时以 KayKit 发布页 CC0 为准 |
| `assets/shared/kaykit-rogue-hooded/Rogue_Hooded.glb` | 重骸精英 | KayKit · Kay Lousberg；`game-assets` 库 `kaykit-rogue-hooded` | **CC0-1.0** |
| `assets/shared/kaykit-mage/Mage.glb` | 潮骸君王 Boss | KayKit · Kay Lousberg；`game-assets` 库 `kaykit-mage` | **CC0-1.0** |
| `assets/ui/fonts/noto_sans_sc_500.ttf` / `_700.ttf` | 中文 HUD 正文/数字 | Google Fonts · Noto Sans SC，经 `text=` 字形子集化（项目用字） | **SIL OFL 1.1**；`assets/ui/fonts/OFL.txt`；The Noto Project Authors |
| `assets/ui/fonts/noto_serif_sc_700.ttf` | 标题/横幅 | Google Fonts · Noto Serif SC 子集 | **SIL OFL 1.1**；同上 |
| `game-assets/fonts/noto-sans-sc-hud/` / `noto-serif-sc-title/` | 字体库镜像（可复用） | 同上，随 OFL 文本 | **SIL OFL 1.1**；MANIFEST `asset_count=15` |
| `assets/ui/hud_icons.png` / `panel_glass.png` | 12 个 40×40 图标 + 9-patch 面板 | 本项目原创，`tools/gen_ui_assets.py` 生成 | 项目自有；未描摹参考 UI/图标 |
| `shaders/hs_character.gdshader` | KayKit 贴图→项目色板重映射 + rim/flash | 本项目原创 shader | 项目自有；贴图仍来自 KayKit CC0 |

> 对 KayKit 模型保留贴图/骨骼/动画，材质改为项目 `hs_character.gdshader` 的亮度重映射色板，并隐藏部分武器/披风网格；未改动网格/骨骼/动画。模型正面 +Z，玩家/敌人根节点旋转 π 对齐项目 forward(-Z)。

## 2. 原创资产与代码

- 场景：灰潮庭竞技场、断墙+连续隐形边界、北门、火盆/残火、巨剑、月轮、远景断塔、地面 shader（全部程序化）。
- 角色补充：玩家程序化大剑/圆盾/骨白胸甲布/0.9m 背旗/余烬青腰带；盾骸卫 3.4m 楔形塔盾/盔缨/肩甲/眼缝；重骸 7.8m 巨械/驼背/骨胸甲/肩刺；Boss 珊瑚冠/锚形巨剑/破布下摆/骨面具/王火；潮骸/裂齿程序化网格与骨白破形件；Boss/精英武器姿态。全部原创程序化部件，挂在 KayKit 骨架上。
- VFX：斩击弧、火花、地面环、翻滚残影、伤害数字、瞬时光源、预警环。
- UI：全部中文文案、版式、配色、9-patch 面板、12 个图标/符号、Player/Boss/敌人血条、键帽、锁定标记、威胁/处决提示、陨落/胜利层；图标/面板由 `tools/gen_ui_assets.py` 程序化生成（原创）。
- 玩法/数值/关卡布局/波次/检查点/自动验收机器人：本项目原创。
- 代码：Godot 4.6 GDScript；无第三方运行时库、无 CDN、无外部音频。

## 3. 参考与 IP 边界

- 参考视频：B 站 `BV1Gc1QzYESQ`《疯狂割草！但又是类魂？这真的是同一个游戏吗？》（UP：以子Ovo）。只做抽象机制拆解（割草+类魂双层、宽扇区、体力、闪避 timing、弹反/不可弹反、Boss 阶段、危险区、结算统计），**未复制**其角色、场景、UI、图标、字体、音频、数值、特效贴图或品牌。
- 参考游戏名「烬刃交辉 / 余烬之刃」及「巴风特·灾厄骤雨」等只出现在拆解文档的引用语境；本项目名称「灰潮 · 断锋 / Ashen Tide」、角色「断锋行者 / 潮骸君王·渊牙」、关卡「灰潮庭」均为原创。
- 参考视频抽帧/故事板仅在 `/tmp`，未提交到仓库、构建或宣传物料。
- 本作默认 **2.5D 斜俯视**（T-20261201-004），保留第三人称终结镜头；参考为 2.5D 俯视，不声称 1:1。

## 4. 复用 / 技术引用

- `game-tech/GT-G01`：扁平数组 + MultiMesh + 固定节点数的群怪思路；未复制 Swarmforge 代码/资产。
- `game-tech/GT-S02`：KayKit GLB/动画名与骨骼注意事项；未使用 Mixamo 受限样例。
- `game-tech/GT-T01` / `docs/workflows/game-replication-playbook.md`：README 媒体、验收与交付流程。
- `godot-dream-parry`（本仓库自有项目）：弹反/翻滚时间窗与 HUD/工具链的**思路**参考；代码为本次新写。
- Godot Engine 4.6（MIT）；ffmpeg（LGPL/GPL，按构建）只用于 MP4/GIF 编码；Movie Maker 为 Godot 内置。

## 5. 许可矩阵

| 内容 | 许可 | 可再分发 | 备注 |
| --- | --- | --- | --- |
| KayKit Knight / Rogue_Hooded / Mage | CC0-1.0 | 是 | 署名 Kay Lousberg（非强制，本文件保留）；贴图保留，材质重映射 |
| 本项目代码/场景/UI/VFX/文案/程序化部件 | 项目自有 | 随仓库 | 参考只做抽象研究；无参考素材 |
| Noto Sans SC / Noto Serif SC 子集 | SIL OFL 1.1 | 是 | 随包 `assets/ui/fonts/OFL.txt`；子集化后仍保留许可 |
| Godot Engine | MIT | 是 | 引擎本身 |
| ffmpeg | LGPL/GPL（按构建） | 仅构建工具 | 不随包分发 |
| 参考视频/帧 | 版权归原作者 | **否** | 只在 `/tmp`，不入库 |
