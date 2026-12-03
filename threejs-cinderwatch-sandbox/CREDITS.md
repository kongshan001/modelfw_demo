# Credits / 署名与许可

## 本项目

- **名称 / 主题 / 世界观**：微光沙盘 · Glimmer Diorama（原创）。
- **代码**：`index.html`、`src/*.js`、`tools/*` 为净室原创；未从 Cinderwatch 或其他仓库复制源文件。
- **美术**：所有地形、地层、路径、塔、敌人、灯塔、装饰、粒子、图标、UI 均由代码程序化生成；无外部图片/纹理/模型/字体/音频文件。
- **文案**：地图名、塔名、敌名、UI 文本、AI 日志均为原创中文。
- **测试工具**：`tools/smoke_sim.mjs`（Node）、`tools/verify_and_capture.py`（Playwright）由本项目编写。

## 运行时依赖

### three.js r180

- 文件：`vendor/three.module.js`、`vendor/three.core.js`
- 许可：MIT，Copyright © 2010–2025 Three.js Authors
- 许可见 `vendor/LICENSE-three.txt`；版本与仓库内 `foliage-forge/vendor/`、`threejs-face-illusions/vendor/` 一致（sha256 相同）。

## 参考项目 / 视频（仅研究）

### Cinderwatch

- 作者：Kevin Ngo（kevintngo）
- Demo：https://kevintngo.github.io/cinderwatch/
- 源码：https://github.com/kevintngo/cinderwatch
- 许可：MIT License，Copyright (c) 2026 kevintngo
- 本项目如何使用：仅通过公开 README、MIT 许可与 B 站拆解视频研究“单 HTML + Three.js + 微缩沙盘 + 低分辨率抖动 + AI 指挥官”的**抽象机制与视觉语言**。**没有下载或复用其源代码、模型、贴图、音效、地图、路径、塔/怪物设计、名称/品牌或 UI 文案**。本项目的名称、三张地图、四种塔、四种敌人、调色板、程序化模型、UI 与 AI 均为独立实现。
- 原项目 MIT 声明如下（**仅适用于 Cinderwatch 原项目**）：

```
MIT License

Copyright (c) 2026 kevintngo

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

### B 站拆解视频

- 《单个 HTML 跑 3D 塔防！Three.js 程序化像素沙盘拆解｜Cinderwatc》
- UP：RepinSky · BV1h3yBzsEH6 · https://b23.tv/n775q0O
- 仅用于机制/视觉语言研究；未使用视频画面、音频、字幕或素材作为项目资产。参考帧只存本地 `/tmp/ref_cinderwatch/`，未入库。

## 前序项目复用

- `web-html-tower-defense/`（Emberhold，T-20261126-022）：复用了塔防循环/AI 的**概念与参数**（4 塔×3 级、出售 65%、0.55s AI 决策、HP 缩放公式、AI 优先级）；未复制代码文件。
- `godot-emberhold-3d/`（T-20261126-029）：复用逻辑/视图分离、低分辨率 3D、程序化低模、接触阴影与性能取舍的经验；未复制 GDScript。
- `game-tech`：GT-R05、GT-R14、GT-S03、GT-G01、GT-G02 的概念参考；见 `docs/TECH.md` §2。

## 测试/采集工具（非运行时）

- Playwright + Chromium：Apache-2.0 / BSD-style，仅用于验收、截图与逐帧采集。
- FFmpeg / ffprobe：用于 MP4/GIF 编码与时长校验（本机构建许可取决于安装）。
- Python 3 / Pillow（仅分析时使用，不随项目分发）。
- 系统字体栈：PingFang SC / Microsoft YaHei / Noto Sans CJK / monospace 等；字体不随项目分发。

## 原创边界

未复用任何 Cinderwatch 代码；如果未来需要复用其 MIT 代码，必须在本文件新增文件级署名并保留 MIT 许可全文。参考帧、视频、音频均未入库。
