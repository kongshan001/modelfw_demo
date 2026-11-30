# CREDITS / 资产与许可 · 暮苔隘口 / Emberwatch

## 项目

- 任务：T-20261130-013（B 站参考视频复刻 · Game Engineer）。
- 代码、数据表、塔/敌人/Boss 设计、场景、路径、UI、图标、中文文案、音效、项目名 `暮苔隘口 / Emberwatch` 均为本任务原创。
- 引擎：Godot Engine 4.6 stable（MIT License）；仓库不包含引擎二进制，运行需自行安装 Godot 4.6。
- 无第三方 GDScript 插件或运行时库。

## 资产声明

- **未使用任何外部 2D/3D 模型、贴图、音频、动画或字体文件。**
- 岛屿、石砖路、圆台、塔、敌人、门、出生门、树木、岩石、断墙、手推车、火盆、UI 图标、接触影均由 `scripts/td_art.gd` / `td_ui.gd` 在运行时生成。
- 运行时只有 2 张程序化贴图：
  - 32×32 软光（火花/光晕/火焰，`td_art.gd::soft_texture()`）；
  - 320×180 暗角（`td_ui.gd::_build_vignette()`）。
- 音效由 `scripts/td_audio.gd` 在运行时合成（22050Hz / 16-bit / 单声道 WAV），没有音频文件入库。
- 字体通过 Godot `SystemFont` 引用系统字体（PingFang SC / Noto Sans CJK SC / Hiragino Sans GB / Microsoft YaHei / SF Mono / Menlo / Consolas），不随仓库分发字体文件。
- `assets` 目录不存在；`find` 校验没有 PNG/JPG/WAV/OGG/GLB/TTF 运行资产。

## 复用（仓库内，允许）

仅复用抽象结构与代码模式，并在本项目中重写/裁剪：

- [`game-tech/GT-G02`](../game-tech/SOLUTIONS/gameplay/G02-legionfall-rts-td-rogue.md)（Legionfall，T-20261127-017→023）：固定建造点、塔升级/出售、波次/经济/漏怪、smoke/probe/perf 结构；本作裁剪为纯塔防 + 预置圆台 + 4 塔。
- [`game-tech/GT-G01`](../game-tech/SOLUTIONS/gameplay/G01-swarm-3000-units.md)（Swarmforge，T-20261126-017/025/026/033）：MultiMesh 批处理、对象池、静态几何合并的思路；本作火盆/余烬使用 2 个 MultiMesh，弹丸/VFX 使用对象池。
- [`godot-island-defense/scripts/camera_rig.gd`](../godot-island-defense/scripts/camera_rig.gd)：平移/缩放/震屏/屏幕→地面的相机结构；本作改为透视、52° pitch、34–68m 距离。
- [`godot-island-defense/scripts/projectile.gd`](../godot-island-defense/scripts/projectile.gd)：抛物线弹丸插值；本作加对象池/AOE/来源塔统计。
- [`godot-island-defense/scripts/models.gd`](../godot-island-defense/scripts/models.gd)：低模原语 + 顶点色合并 + 烘焙法线的思路；本作重写为 `td_art.gd`。
- [`godot-legion-td/scripts/legion_tower.gd`](../godot-legion-td/scripts/legion_tower.gd)：按路径进度/核心距离打分的索敌概念；本作抽象成 first/closest/strongest。
- [`godot-slot-defense`](../godot-slot-defense/docs/TECH.md)：对象池/VFX 池、合成音效、`debug_tick` 驱动 smoke 的做法（结构参考）。

**没有**复制上述项目的素材/角色/UI/名称；只复用可再实现的模式，本项目所有几何、配色、文案、音效重新生成。

## 参考研究 / IP 边界

- B 站：`BV1oa1SzYEEe` / 《Fable5.2制作的仅1M的3D塔防游戏》 / 短链 `https://b23.tv/ZBPSup0`，时长 1019.1s，1920×936，访问 2026-11-30。
- 用途：只研究「3D 斜俯视、环形石路、圆台建造位、4 塔、波次/金币/生命、建造面板信息层级、暖冷对比+强光晕」的抽象机制与节奏。
- **未使用**参考视频/原游戏的角色、骷髅/亡灵/死灵法师造型、塔/基地/地图/UI 版式、英文文案、音频、商标或任何素材；参考帧只放 `/tmp`，未入库。
- 本项目名称、塔名、敌名、Boss 名、UI 文案、数值、地图布局、配色、VFX、音效均由本项目设计。

## 工具链

- 截图/视频：Godot 4.6 SubViewport + `ViewportTexture.get_image()`。
- 参考拆解：`yt-dlp`（匿名流/854×416 全片）+ `ffmpeg`（单帧远程 seek、抽帧、contact sheet、H.264/GIF）。
- 测试：Godot headless + 自写 smoke/balance/autoplay/perf 脚本。
- 编码：ffmpeg（H.264 / GIF palettegen）。

## 证据与 staged 说明

- `docs/shots/01…08` 是真实 GPU 1280×720 渲染，但战斗/塔/敌人由 debug API 摆位；截图前清空 VFX 池，避免冻结的建造环。
- `docs/shots/06_victory.png`、`07_defeat.png` 的模态时间/击杀/金币填入了 autoplay 的代表值（5:26/114 kills/0 leaks；4:48/88 kills/7 leaks），不是当次摆拍的真实统计；真实整局数字见 `docs/TECH.md` §7。
- `09_autoplay_final.png` 是真实 GPU autoplay 完成时的截图；autoplay 日志 339.9s / 116 kills / 0 leaks / 0 ERROR。
- 视频 10s 是真实 GPU 帧序列（300 帧/30fps），用 debug tick 做了 10s 蒙太奇；不是性能基准。

## 许可摘要

- 本项目代码与程序化美术为原创工作，用于内部 Demo 展示；随仓库代码共享。
- Godot Engine 按其 MIT 许可使用；系统字体按其平台许可使用，未复制进仓库。
- 若对外发布：请内置可再分发的 OFL CJK 字体，并继续遵守不复制第三方 IP 的原则。
