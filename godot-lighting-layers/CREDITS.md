# CREDITS · 十层光影 · 河谷光照对照（Godot 版）

## 原创声明

- 代码、几何、材质、Shader、UI 布局/文案、角色「小旅人」、吊灯、河谷/桥/瀑布/树/草/花/水均为本项目原创，运行时程序化生成。
- 没有使用任何第三方模型、贴图、字体文件、音频或 CDN 资源；没有 addons。
- 本项目的场景/角色与 three.js 父版同源但为 Godot 重写；不复制父版代码/素材，也不复制参考视频的角色/场景/材质/UI/品牌/水印。

## 引擎与工具

| 组件 | 许可 / 说明 |
| --- | --- |
| Godot Engine 4.6 | MIT；https://godotengine.org/ |
| macOS 系统字体（PingFang SC / Hiragino Sans GB / Heiti SC / Microsoft YaHei / Noto Sans CJK SC） | 运行时光栅化回退；字体文件不随项目分发 |
| ffmpeg | 仅用于 MP4/GIF 编码，不是运行时依赖 |
| yt-dlp | 父任务参考研究工具，不进入本项目 |
| Pillow / NumPy | 仅用于截图差异分析（tools/image_diff.py） |

## 参考与 IP 边界

- 参考：B 站 **BV1wKkCz7EGF**《AI做游戏  3D画面怎么做出高级感》（UP 做游戏的花生，2026-12-03，90.7 s）。
- 只借鉴：十层分解、层顺序、三处观察点、分屏对比方法、低模+暖冷对比的视觉语言。
- 不复制：参考的角色/护目镜/花生形态、场景布局、材质贴图、UI 版式/图标/字体组合、品牌名/水印、参考帧/音频/文案。
- 参考帧只存父任务 `/tmp/ref_lighting_layers/`，未进入本仓库/本项目。
- 本项目与父版 `threejs-lighting-layers/` 同属 T-20261204-004 线程；父版 three.js MIT 许可，本项目未 vendor 其代码。

## 证据与媒体

- 截图/视频来自真实 GPU（Intel HD Graphics 6000 / OpenGL 4.1 / GL Compatibility），不是 mockup。
- `media/lighting-layers-godot-10s.mp4` / `.gif` 由本项目的 Movie Maker 录屏 + ffmpeg 编码；片段为全关 → 十层逐开 → 隐藏 UI → 三机位。
- 性能/差异原始数据：`docs/perf.json`、`shots/diff-report.json`。
