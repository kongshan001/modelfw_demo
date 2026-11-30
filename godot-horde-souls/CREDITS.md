# CREDITS · 灰潮 · 断锋 / Ashen Tide

## 1. 运行时资产

| 资产 | 用途 | 来源 | 许可 / 署名 |
| --- | --- | --- | --- |
| `assets/shared/kaykit-knight/Knight.glb` | 玩家「断锋行者」、盾骸卫精英 | KayKit Character Pack · Kay Lousberg；经本仓库 `game-assets` 库 `kaykit-knight` 导入（canonical: `godot-garden/assets/models/kaykit/Knight.glb`） | **CC0-1.0**；保留原文件，未随包附带额外许可文本时以 KayKit 发布页 CC0 为准 |
| `assets/shared/kaykit-rogue-hooded/Rogue_Hooded.glb` | 重骸精英 | KayKit · Kay Lousberg；`game-assets` 库 `kaykit-rogue-hooded` | **CC0-1.0** |
| `assets/shared/kaykit-mage/Mage.glb` | 潮骸君王 Boss | KayKit · Kay Lousberg；`game-assets` 库 `kaykit-mage` | **CC0-1.0** |
| 字体 | 中文 HUD / Label3D | 运行时 `SystemFont`（PingFang SC / Hiragino / Noto Sans CJK / 微软雅黑回退） | 不随项目分发；发行版需自行提供 OFL/Apache 等可再分发中文字体 |

> 对 KayKit 模型只做材质 tint 与隐藏部分武器/披风网格；未改动网格/骨骼/动画。模型正面 +Z，玩家/敌人根节点旋转 π 对齐项目 forward(-Z)。

## 2. 原创资产与代码

- 场景：灰潮庭竞技场、断墙+连续隐形边界、北门、火盆/残火、巨剑、月轮、远景断塔、地面 shader（全部程序化）。
- 角色补充：玩家程序化大剑/圆盾，Boss 巨刃/王冠/光环，盾骸卫塔盾，重骸/潮骸/裂齿程序化网格；Boss/精英武器姿态。
- VFX：斩击弧、火花、地面环、翻滚残影、伤害数字、瞬时光源、预警环。
- UI：全部中文文案、版式、配色、图标/符号、血条、锁定标记、威胁/处决提示、陨落/胜利层。
- 玩法/数值/关卡布局/波次/检查点/自动验收机器人：本项目原创。
- 代码：Godot 4.6 GDScript；无第三方运行时库、无 CDN、无外部音频。

## 3. 参考与 IP 边界

- 参考视频：B 站 `BV1Gc1QzYESQ`《疯狂割草！但又是类魂？这真的是同一个游戏吗？》（UP：以子Ovo）。只做抽象机制拆解（割草+类魂双层、宽扇区、体力、闪避 timing、弹反/不可弹反、Boss 阶段、危险区、结算统计），**未复制**其角色、场景、UI、图标、字体、音频、数值、特效贴图或品牌。
- 参考游戏名「烬刃交辉 / 余烬之刃」及「巴风特·灾厄骤雨」等只出现在拆解文档的引用语境；本项目名称「灰潮 · 断锋 / Ashen Tide」、角色「断锋行者 / 潮骸君王·渊牙」、关卡「灰潮庭」均为原创。
- 参考视频抽帧/故事板仅在 `/tmp`，未提交到仓库、构建或宣传物料。
- 本作是任务明确要求的 **第三人称** 适配；参考为 2.5D 俯视，不声称 1:1。

## 4. 复用 / 技术引用

- `game-tech/GT-G01`：扁平数组 + MultiMesh + 固定节点数的群怪思路；未复制 Swarmforge 代码/资产。
- `game-tech/GT-S02`：KayKit GLB/动画名与骨骼注意事项；未使用 Mixamo 受限样例。
- `game-tech/GT-T01` / `docs/workflows/game-replication-playbook.md`：README 媒体、验收与交付流程。
- `godot-dream-parry`（本仓库自有项目）：弹反/翻滚时间窗与 HUD/工具链的**思路**参考；代码为本次新写。
- Godot Engine 4.6（MIT）；ffmpeg（LGPL/GPL，按构建）只用于 MP4/GIF 编码；Movie Maker 为 Godot 内置。

## 5. 许可矩阵

| 内容 | 许可 | 可再分发 | 备注 |
| --- | --- | --- | --- |
| KayKit Knight / Rogue_Hooded / Mage | CC0-1.0 | 是 | 署名 Kay Lousberg（非强制，本文件保留） |
| 本项目代码/场景/UI/VFX/文案 | 项目自有 | 随仓库 | 参考只做抽象研究 |
| Godot Engine | MIT | 是 | 引擎本身 |
| 系统字体 | 各系统条款 | 未随包分发 | 发行前替换为 OFL 字体 |
| 参考视频/帧 | 版权归原作者 | **否** | 只在 `/tmp`，不入库 |
