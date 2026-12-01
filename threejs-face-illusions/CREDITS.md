# CREDITS / 来源与许可

## 本项目

- 代码、几何、Canvas 贴图、角色（小岩龙面具、鹿角纸偶）、UI、中文文案、配色、演示脚本：**原创**，2026。
- 没有引入第三方模型、贴图、音频、字体或商业资产；`game-assets/` 的 `asset_ids` 为空。
- 所有面部/肖像贴图由运行时 Canvas 2D 生成，无外部图片请求。

## three.js

- **three.js r180**，MIT License。
- 本地 `vendor/three.module.js`、`vendor/three.core.js`、`vendor/LICENSE-three.txt`；从仓库既有 `threejs-water-clouds/vendor/` 复制，未使用 CDN、未在运行时联请求。
- 上游：<https://threejs.org/>

## 参考视频（仅机制研究）

- B 站 **BV14j1QzpEF9**：《小恐龙的眼神永远追着你？其实是大脑在自动修正视觉信息，这就是空心脸错觉和蒙娜丽莎效应》，UP：快看；画面水印：新华智见；19 s，360×640；访问 2026-12-01。
- 仅用于提取抽象的知觉机制（凹面被读成凸起、反向运动视差、固定瞳孔与视线容差）；**没有复制/再分发**视频中的展品（蓝色恐龙头、绿色剪纸恐龙、`LEGEND HEROES PARK` 展台字样）、角色、画面、文案、UP/水印/品牌。
- 参考帧只存 `/tmp/illusion_ref/`，未入库、未进构建、未进宣传物料。
- 视频标题/简介只用于事实标注与引用；本项目标题、UI 文案与讲解均为原创。

## 复用（game-tech）

- `GT-S03` Foliage Forge：three.js r180 本地 vendor、净室程序化资产、无 CDN/无外部请求、http.server + Playwright 验收模式。
- `GT-R14` 玻璃烟雾：three.js WebGL2 真实 GPU 性能与截图口径。
- `GT-T01`：任务/README/媒体/QA 交付流程。
- 详细映射见 `TECH.md` §2、`docs/原理拆解.md` §8。

## 开发/验收工具（不随运行时发布）

- Playwright 1.61.1 + Chromium（headful 真实 GPU）
- ffmpeg / ffprobe（H.264 MP4、调色板 GIF）
- Python `http.server`（本地静态服务）
- yt-dlp（尝试下载失败后改用公开 API + curl 降级；未在本项目运行时使用）
- 系统字体（PingFang SC / Songti SC / Noto Sans SC 等），无外部字体文件
