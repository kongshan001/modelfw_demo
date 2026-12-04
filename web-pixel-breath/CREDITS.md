# CREDITS · 像素呼吸实验室

## 1. 本项目原创

| 内容 | 作者/来源 | 许可 |
| --- | --- | --- |
| 代码（HTML/CSS/ES modules/验收脚本） | 本项目（T-20261204-006） | 项目自有；复用请注明来源 |
| 像素角色「灯笼驿使 · 阿烬」：狐耳、金色短发/侧发、呆毛、青绿花饰、朱红围巾、青绿短袍、蓬松狐尾、黄铜短剑 | 本项目程序化绘制 | 原创 |
| 场景「暮色驿站」：月、星、远山、枯树、残破石拱、灯笼、法阵、石台、浮尘/萤火 | 本项目程序化绘制 | 原创 |
| UI 版式、中文文案、3×5 像素字体 | 本项目 | 原创 |
| 截图、GIF、MP4 | Playwright/ffmpeg 录制本项目页面 | 本项目 |

无第三方图片、模型、字体、音频、纹理；无 CDN。

## 2. 参考视频（仅机制研究）

- 标题：**如何一张静态像素图自然动起来｜PixelBreath**
- 平台/链接：[B 站 BV1Z51CzDEo1](https://www.bilibili.com/video/BV1Z51CzDEo1)（短链 `https://b23.tv/3W30cKe`）
- UP 主：**FGtiancai**；时长 79.183 s；1920×1080 / 30 fps；无字幕轨道（yt-dlp 实测）。
- 用途：拆解弹簧跟随、多节链、尾巴伪 3D、摆姿/挥刀惯性、时间码节奏。
- 边界：参考帧只存在 `/tmp/ref_pixelbreath/`，**未入库、未再分发、未用于品牌/宣传**；未复制视频中的黑发女仆、鲨鱼尾、巨大剪刀、示例角色（含同人）、UI、Logo、音频。

## 3. 开源实现（机制/参数研究，Apache-2.0）

- 仓库：[`FGTCA/PixelBreath`](https://github.com/FGTCA/PixelBreath)
- 研究 commit：**`e27ad508b5b6caa839f1ee81a7937d9ff5c70656`**（v0.2.1，2026-12-04）
- 许可：**Apache License 2.0**；`NOTICE`：Copyright 2026 PixelBreath contributors；第三方组件见 `THIRD_PARTY.txt`。
- 研究文件（只读，位于 `/tmp/pixelbreath-src/`，未入库）：
  - `tools/sprite_rig.py`：`phys_params()` / `spring_follow()` / `phys_part_frames_uncached()` / 伪 3D / 整像素迟滞
  - `tools/segui/index.html`：`splitChain()` / 软硬/depth/lag 滑杆 / 摆姿跟随
  - `LICENSE` / `NOTICE`
- **未复制/修改/再分发其源代码、示例角色、UI、媒体**；仅将数学公式与参数语义（阻尼弹簧、软硬曲线、深度 1/4 周期、切层死区）改写为实时 JS。参数曲线来源已在本文件与 `TECH.md` 标注。
- 如果你复用本项目代码，请一并保留本节署名与 Apache-2.0 来源链接。

## 4. 开发工具（不进入页面运行时）

| 工具 | 许可 | 用途 |
| --- | --- | --- |
| Playwright / Chromium | Apache-2.0 / BSD 系 | 交互验收、截图、录屏、console/网络检查 |
| ffmpeg / ffprobe | LGPL/GPL（按构建） | MP4/GIF 转码、探针 |
| Python http.server | PSF | 本地静态服务器 |
| yt-dlp | Unlicense | 参考视频下载到 `/tmp`（仅研究） |

页面运行时**没有**第三方脚本、CDN、字体或网络请求。

## 5. 署名建议（复用本 demo 时）

```text
本项目的实时像素软体方案参考了 web-pixel-breath（T-20261204-006）
与 PixelBreath（FGTCA/PixelBreath，commit e27ad508，Apache-2.0）的
弹簧/链/伪 3D 机制，代码与美术为重新实现；未复制参考素材/示例角色/UI。
```
