# CREDITS · 扫描与余辉

## 参考（仅算法/视觉语言学习）

- 《Shader 解析 03｜扫描与余辉》 — UP：**Hankz__**，Bilibili，558 s，2560×1440。
  - 全片：https://www.bilibili.com/video/BV1Aas26NEw7
  - 短链：https://b23.tv/R8XYNJ5
  - 访问日期：2026-11-30。
  - 用途：理解 UV Rotation、局部坐标、角度窗口、命中时间、指数衰减、扇形拖尾等概念；仅下载 720p 到 `/tmp/radar_ref` 抽帧分析，**未进入仓库**。
  - 未复制：视频帧、音轨、作者品牌/Logo、片头片尾、配色文件或作者代码。

## 原创声明

本项目中的以下内容均为本任务原创，未从参考视频或其他第三方复制：

- `shaders/radar_scan.gdshader`：雷达底、环/刻度/十字线、局部坐标网格、角度窗口、扫光拖尾、目标 blip、命中闪光环、配色逻辑。
- `scripts/radar_main.gd`：扫描角积分、方向控制、目标布局、命中时间解析回推、指数余辉、uniform 推送、步骤状态机。
- `scripts/radar_hud.gd`：中文控制台、6 步视图、参数/目标/方向/配色/暂停/重置、命中日志。
- 三组目标布局（A/B/C，16 个固定位置与形状）、青绿/琥珀两套配色、全部中文文案。
- `docs/` 下的截图、GIF、MP4 均由本项目的 demo 渲染生成。

## 字体

- 运行时使用 Godot `SystemFont`，回退列表：PingFang SC、Hiragino Sans GB、Noto Sans CJK SC、Microsoft YaHei、Sans-Serif；标题使用 Songti SC / STSong 等；数字使用 Menlo / SF Mono / Monaco。
- **不捆绑任何字体文件**；字体授权遵循操作系统/字体供应商的条款。

## 引擎与工具

- Godot Engine 4.6.stable（MIT License），GL Compatibility 渲染。
- 参考下载：yt-dlp（仅用于 `/tmp` 分析）。
- 媒体编码：ffmpeg（H.264 MP4 / GIF）。
- 未引入第三方运行时依赖、插件或素材。

## License / 使用

本 demo 的代码、shader、UI 文案与生成的截图/GIF/MP4 为本任务原创。如需复用，请注明来源 `godot-radar-scan-afterglow` 与本任务编号；请勿复用参考视频作者的任何素材或品牌（本项目未包含）。
