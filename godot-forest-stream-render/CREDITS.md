# Credits / 资产与版权

## 本项目资产

- **几何**：地形、溪流、河床、焦散 ribbon、木桥、树/树干/树冠、草、石头、蘑菇、倒木、火堆、画面上缘树冠、只投影叶隙面 —— 全部在运行时由 `scripts/world_builder.gd` / `scripts/mesh_lib.gd` 程序化生成，无外部模型。
- **材质与着色**：全部为原创 `shaders/*.gdshader` 与运行时参数；无外部贴图。
- **UI**：代码构建，无外部 UI 资源。
- **音效**：无。
- **字体**：使用 Godot `SystemFont` 调用本机系统字体（PingFang SC / Hiragino / Microsoft YaHei / Noto Sans CJK 等）；不打包、不分发字体文件。

## 第三方运行时

- 引擎：Godot Engine 4.6 stable（MIT），项目只依赖引擎。
- 未引入第三方 GDScript 插件、运行时库、着色器库、模型或贴图。
- `game-assets/` 中的既有 CC0/原创资产未用于本项目。

## 参考视频（仅视觉研究）

- 标题：《AI生成好看的3D场景》
- 平台/链接：Bilibili `BV1pAyWzeEHz`（短链 `b23.tv/nkv759u`）
- UP 主：我胡一统YiTongHu
- 用途：在 `/tmp/forest_ref` 用 `yt-dlp` 抽 0/8/16/24/32/40 秒帧，分析“纯模型 → 完整渲染”的视觉语言（暖阳、树冠投影、雾/光束、浅景深、水、火、风尘）。
- **未使用**其任何视频帧、AI 生成资产、模型、贴图、音乐、角色、UI、Logo 或品牌；未将参考帧纳入交付物。场景布局、配色、资产、UI 与代码均为原创。

## 工具

- `yt-dlp`：仅下载参考视频到 `/tmp`。
- `ffmpeg`：抽帧、MP4/GIF 编码。
- Python Pillow：before/after 对照图标签合成。
- Godot 4.6：渲染、截图、headless 测试、FPS 探针。

## 许可

本目录内原创代码、程序化资产与截图/视频为任务交付物；对外发布/商用前请按项目整体政策确认。参考视频及其作者保留全部权利，与本项目无隶属或授权关系。
