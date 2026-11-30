# CREDITS · 咯咯农场 · 鸡群出征

## 1. 项目原创

- 代码、玩法、数值、角色（5 种鸡 / 4 种魔物）、场景、UI、图标、文案、品牌名：本项目原创。
- 所有图像由 `scripts/chicken_art.gd` 在启动时用 Godot `Image` 程序化绘制；仓库内没有外部 PNG/JPG/GLB/音频/字体文件。
- `icon.svg` 为本项目原创矢量图标。
- 无第三方运行时库；仅使用 Godot 4.6 内置能力（GDScript、MultiMesh、CanvasItem、Image、SystemFont）。

## 2. 参考研究边界

- 参考视频：《我养了一窝鸡，你让我去打一群魔物？》，UP 主「以子OvO」，B 站 [BV1btsr6aEZS](https://www.bilibili.com/video/BV1btsr6aEZS)，时长 21:42，1920×1080/30fps，访问 2026-11-30 ~ 2026-12-01。
- 参考游戏：《全军出鸡》（视频中的实机）。本作**没有**使用其名称/Logo/角色/UI/数值/音频/素材作为品牌或资产。
- 只研究抽象机制（养鸡→编队→群战→资源→成长）、信息层级（顶部军队状态 / 中部战场 / 底部编队/资源）与视觉语言（暖色、粗描边、伤害数字）。
- 参考视频帧、截图、音频仅保存在 `/tmp/chicken_frames/`，**未提交进仓库、构建或宣传物料**。
- 本项目的截图/GIF/MP4 均为本项目真实运行画面。

## 3. 复用（仓库内技术）

| 来源 | 用途 | 复用内容 |
| --- | --- | --- |
| `game-tech/GT-G01`（godot-swarm-autobattler） | 大规模单位 | 扁平 `Packed*Array`、固定步长、MultiMesh 单位渲染、对象池/事件思路 |
| `game-tech/GT-G02`（godot-legion-td） | RTS+TD+rogue | 波次/核心血量/胜负/重开、每单位 Node 会爆的教训 |
| `game-tech/GT-G03`（godot-cultivation-autobattler） | auto-battler | `RefCounted` 逻辑/视图分离、事件总线、固定种子、capture 模式 |
| `godot-slot-defense/tools` | 工具模式 | 截图/性能探针的 `SubViewport` + `frame_post_draw` 模式 |
| `godot-cultivation-autobattler/tools` | 工具模式 | smoke/平衡/自动局工具结构 |

没有复制以上项目的角色/UI/美术/数值/文案；只复用结构与经验。没有使用 `game-assets/` 的 GLB 资产（本项目为 2D 程序化美术）。

## 4. 字体 / 音频

- 字体：运行时使用 OS `SystemFont`（PingFang SC / Hiragino Sans GB / Noto Sans CJK SC / Microsoft YaHei / WenQuanYi Micro Hei / Noto Sans SC）。**没有随包分发字体文件**；截图中的 CJK 字形由本机系统字体渲染。
- 音频：本切片未包含音频（任务未要求）；没有使用参考视频/原游戏音频。
- 若后续发布：建议切换到 OFL 字体子集并随包保留许可证，同时复测 draw calls（见 `docs/TECH.md` §6、§9）。

## 5. 工具 / 生成方式

| 工具 | 用途 | 许可/说明 |
| --- | --- | --- |
| Godot 4.6 stable | 引擎/渲染/GDScript | MIT |
| yt-dlp（本机 2026.08.19） | 参考视频匿名流下载 | 公共工具；仅研究 |
| ffmpeg / ffprobe | 抽帧、MP4/GIF 编码、视频帧采样 | LGPL/GPL（按构建） |
| Python/Pillow | 参考帧颜色采样（仅研究，不进入构建） | BSD/MIT |

## 6. 媒体

- `docs/shots/*.png`：8 张 1280×720 真实 GPU 截图 + `09_autoplay_victory.png`（真实全流程结算）。
- `docs/media/chicken_demo.mp4`：10s，1280×720/15fps，由 `tools/video_chicken.gd` 采集的 150 帧编码。
- `docs/media/chicken_demo.gif`：10s，800×450/10fps，由 MP4 转码。
- 生成命令与指标见 `README.md`、`docs/TECH.md`。

## 7. 声明

本项目为 T-20261130-015 的可玩 vertical slice；不代表参考游戏/原视频作者的观点，也不含其素材。若需商用/外发，请按仓库规范补独立 QA、美术复评、字体子集与许可清单。
