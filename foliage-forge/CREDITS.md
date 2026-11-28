# Credits / 许可与署名

## three.js（MIT）

- three.js r180 · Copyright © 2010–2025 three.js authors · MIT License
- 本地 vendored 文件：
  - `vendor/three.module.js`, `vendor/three.core.js`
  - `vendor/addons/controls/OrbitControls.js`
  - `vendor/addons/exporters/GLTFExporter.js`
  - `vendor/addons/geometries/ConvexGeometry.js`
  - `vendor/addons/math/ConvexHull.js`
- 完整 MIT 文本：`vendor/LICENSE-three.txt`。
- 用途：渲染、相机交互、GLB 导出、岩石凸包。没有修改上游源码。

## 参考与原创边界

- 功能参考：B 站视频 **BV1Q614zfEKt**《一键生成风格化植物——Ai游戏的好伙伴V2.0》，以及 `koerye/foliage-mass-prototype` 的公开功能描述。
- `koerye/foliage-mass-prototype` 使用 **Non-Commercial Software License（仅非商业）**。本项目**没有**下载、复用、改写或再分发其代码、模型、贴图、预设、UI 素材或品牌。
- 本仓库的生成算法、几何、色板、预设命名（春榉 / 赤枫 / 垂柳 / 青玉竹 / 芦雪 / 金穗芒 / 绣球 / 野莓 / 金铃 / 苔岩 / 雪冠石 / 裂岩）、界面与文档均为原创。
- 无第三方图片、音频、字体、模型或纹理资产；页面使用系统字体。

## 开发 / 验收工具（不随运行时发布）

- Godot Engine 4.6 stable（GL Compatibility）— 导入预览与截图。
- Blender 4.2.9 LTS — GLB 导入交叉检查。
- Playwright 1.61 + Chromium — 自动化验收、截图、视频录制。
- ffmpeg 8.0 / ffprobe — MP4 / GIF 转码与媒体检查。
- Python 3 内置 `http.server` — 本地静态服务。
