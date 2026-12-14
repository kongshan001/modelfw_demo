# CREDITS · 赤绫行（Crimson Ribbon）

## 原创内容（本项目全部资产）

除下方「引擎 / 字体」外，本切片中的全部内容均为任务 `T-20261215-003` 原创：

- 标题《赤绫行 / Crimson Ribbon》、主角「绯影」、敌人「青岩傀 / 灯符灵 / 玄岩傀」、区域名「岚山·秋 / 镜湖·月 / 暮寺·落霞」及全部 HUD 文案。
- 全部程序化/矢量美术（无外部图片文件）：主角造型与配色、红绫围巾、青刃、两种石傀、纸灯符灵、三主题背景（云海/山脊/楼阁/红枫/满月/落日/湖面反光/飘叶）、平台/石灯/岩石、月牙斩击弧、火花、冲击星、扩散环、残影、冲击帧速度线、HUD 样式与 `icon.svg`。
- 全部 GDScript 代码（`scripts/`）、`project.godot`、Movie Maker 录像场景、验收工具（`tools/`）与文档。
- 动画：`side_pose.gd` 关键姿势表 + FK + 程序化补间（原创）；特效与背景由运行时几何生成。

## 参考视频（仅研究，不含任何素材/音频/帧）

- 《gpt6.3制作的2D横版动作演示，丝滑无比》，UP 秋月白开水，Bilibili `BV1gcC2z3Ej8`，2026-12-13，45.80 s。
- 仅用于拆解**抽象动作节奏与视觉语言**（连段/挑空/浮空连打/月牙弧/蓄力终结/冲击帧/残影/主题色氛围）。
- **未下载/再分发**其画面、音频、BGM、角色、场景或文案到仓库；参考帧只存在本地 `/tmp/side_action_ref/`，未入库。
- 视频音频（含标签关联曲目）未做分析与复刻。

## 引擎 / 字体 / 运行时

- **Godot Engine 4.6 stable**（MIT License，<https://godotengine.org>）；仓库不包含引擎二进制。
- 中文 HUD 使用 `SystemFont` 向操作系统请求：`PingFang SC / Hiragino Sans GB / Noto Sans CJK SC / Microsoft YaHei / sans-serif`；**未分发字体文件**，跨平台发行请自行嵌入合规中文字体。
- 无第三方运行时库、无外部 CDN、无音频文件、无贴图/模型/字体文件。

## 工具（研究/构建期使用）

| 工具 | 用途 | 许可/说明 |
| --- | --- | --- |
| `yt-dlp` | 下载参考视频到本地 `/tmp` 供拆解 | Unlicense（公共工具，仅本地研究） |
| `ffmpeg` / `ffprobe` | 抽帧、contact sheet、MP4/GIF 编码 | 系统自带（GPL/LGPL 构建） |
| `Pillow`（Python） | 参考帧主色采样、contact sheet 拼图 | HPND |
| Godot Movie Maker | 离线 30 fps 录像（`docs/video/side_action.avi`，gitignore） | Godot 内置 |

## 许可总结

- 本项目源码与原创资产：随本仓库发布（`modelfw_demo` / `game_task`）。
- 未使用 CC0/CC-BY/商业素材；`asset_ids = []`。
- 参考视频的版权/商标归原作者所有，不在本项目许可范围内；本项目与参考视频作者无关联。
