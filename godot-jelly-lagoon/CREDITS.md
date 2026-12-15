# CREDITS · 果冻泻湖岛 · Atoll Jelly

## 资产许可

| 资产 | 来源 / 许可 | 说明 |
| --- | --- | --- |
| 全部几何模型（地形、方块切面、水面、椰树、珊瑚、茅草伞、躺椅、栈桥、5+1 别墅、水上飞机、鱼群、鳐、海星） | **原创程序化**（本项目 GDScript `MeshBuilder` 运行时生成） | 无外部模型/贴图/音频文件；无生成式 3D 资产 |
| 全部材质与 shader（9 个 `.gdshader`） | **原创**（思路复用见下） | 无外部 shader 包 |
| 192×192 高度/水深贴图 | **原创程序化**（`tex_factory.gd` 运行时烘焙） | 无外部图片 |
| 中文 UI 字体 | 系统 CJK 字体运行时回退（`SystemFont`：PingFang SC / Hiragino Sans GB / Heiti SC / Microsoft YaHei / Noto Sans CJK SC） | 不随项目分发字体文件 |
| Godot Engine 4.6 | MIT | 运行时 |
| ffmpeg | LGPL/GPL（按构建） | 仅离线编码 MP4/GIF |
| Pillow / NumPy | BSD / MIT | 仅离线分析（A/B 差异、参考帧取色），不进构建 |

## 参考与复用声明

- **参考视频**：B 站 **BV1DvC9zcETc**《震惊瘫坐？DeepseekV4.1Flash 1214生成的果冻泻湖岛》（UP 豆沙Paste，2026-12-14，76.6 s）。仅用于**规格数字与视觉语言研究**（抽帧存本地 `/tmp/jelly_lagoon_ref/`，未入库）。未获取原作的 HTML/JS/WGSL 代码；未复制参考视频的帧、模型、贴图、字体、UI 排版或 logo。项目标题「果冻泻湖岛 / Atoll Jelly」仅用于来源对照说明；UI 文案与排版为原创中文 HUD。
- **GT-R03**（`game-tech/SOLUTIONS/rendering/R03-stylized-ocean-gerstner-sdf.md`）：风格化水面深度色阶 / 泡沫 / 高光 / 透明浅水思路 → 本项目重写为果冻水面（不同公式与参数）。
- **GT-R17**（`game-tech/SOLUTIONS/rendering/R17-godot-gl-ten-layer-lighting-fallbacks.md`）：GL Compatibility 直射光失效的 unshaded 自算光照、sky shader、接触影/AO、ACES+glow+屏幕后处理的 fallback 方案 → 本项目按其思路实现 `lit_lowpoly` / `sky` / `shadow_blob` / `post_grade`。
- **GT-R02**（`game-tech/SOLUTIONS/rendering/R02-pool-caustics-voronoi.md`）：焦散光网思路 → 简化为解析式 3 组 sin 干涉脊线。
- **GT-T01**（`game-tech/SOLUTIONS/tools/T01-skill-routing-task-delivery.md`）：README 效果展示 / smoke / 性能 / 媒体交付流程。
- 未使用 `game-assets/` 下的任何资产（`asset_ids=[]`）。

## 工具

- Godot 4.6 stable（`4.6.stable.official.89cea1439`）· GL Compatibility · OpenGL 4.1（Intel HD Graphics 6000）
- yt-dlp（下载尝试）/ curl（匿名 API + 流下载降级）/ ffmpeg、ffprobe（抽帧、MP4/GIF）/ Python3 + Pillow、NumPy（离线统计）
- active skills：`godot-shaders`、`godot-3d-essentials`、`performance-optimization`
