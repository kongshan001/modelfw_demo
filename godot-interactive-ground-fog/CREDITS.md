# CREDITS · 贴地交互雾 / Interactive Ground Fog

## 项目内容（原创）

- 代码/GDScript、着色器、程序化几何、地面/天空/材质、车辆与机器人造型、UI：**原创**，2026-12-01，为 T-20261201-012 编写。
- 场景为原创低模"雾港堆场"；没有使用参考视频中的场景、车辆、UI、品牌或素材。
- 未使用 `game-assets` 中的 GLB/贴图/字体文件；HUD 通过 `SystemFont` 引用系统字体（PingFang SC / Songti SC / Menlo 等），不打包、不再分发。

## 参考视频（仅研究）

- 标题：**40 秒看懂 Unity 贴地交互雾实现原理**
- UP 主：**RepinSky**
- 链接：https://www.bilibili.com/video/BV1HJW36aEYT（BV1HJW36aEYT）
- 用途：机制研究与时间码拆解（2.5D 平流雾、双纹理乒乓、半拉格朗日回溯、漩涡生命周期、基准噪声回弹、视线步进 + 高度衰减 + Beer–Lambert）。
- **没有**复制视频代码/音频/画面/游戏素材；抽帧只保存在 `/tmp/fog_frames/`，未入库、未进构建、未进宣传物料。视频中的游戏场景/UI 仅作为观察对象。

## 技术参考（仓库内方案）

- `game-tech/GT-R05 · 3D 低分辨率 RT / 两段式 Viewport / 像素量化`：复用“World → 半分辨率效果 RT → 全分辨率合成”的两段式结构与 GL Compatibility 下不依赖屏幕深度的结论；代码为本次新写。
- `game-tech/GT-R02 · Voronoi F1/F2/F3 池底焦散`：复用 value-noise/hash 的编写风格与“先做中间量调试视图”的验收思路；未使用其场景或 Voronoi 本体。
- `godot-fog-atmosphere`：仅作为同仓库 GL Compatibility 雾效/Environment 参数的参考，未复制场景/代码。

## 引擎与工具

- Godot Engine 4.6 stable（MIT）：https://godotengine.org
- GDScript / GL Compatibility 渲染器。
- 无第三方运行时依赖、无外部 CDN、无第三方模型/贴图。
- 研究工具：`yt-dlp`、`ffmpeg`（仅本地分析/出片）。

## 许可结论

本项目代码与原创资产可随本仓库的工作流使用；参考视频及其游戏内容版权归原作者/发行方，本项目不包含、不再分发其任何素材。若需商业使用本项目，请自行替换为已清权的角色/场景/字体。
