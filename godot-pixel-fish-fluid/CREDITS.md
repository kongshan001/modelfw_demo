# CREDITS · 像素鱼 · 流体与脊柱波

## 引擎

- **Godot Engine 4.6** — MIT License — https://godotengine.org
- 渲染：GL Compatibility；无第三方运行时库。

## 字体

- **Noto Sans SC 700** — SIL Open Font License 1.1
  - 来源：仓库共享资产库 `game-assets/fonts/noto-sans-sc-hud/`（asset id: `noto-sans-sc-hud`）
  - 本项目副本：`assets/fonts/noto_sans_sc_700.ttf` + `assets/fonts/OFL.txt`
  - 用途：HUD/参数台/中文标签；未做子集化，许可随附。

## 参考研究（不包含任何参考素材）

- B 站《怎么让像素鱼游得像真鱼？Unity2D流体与脊柱波源码拆解》
  - UP 主：小武同学贼下饭
  - URL：https://www.bilibili.com/video/BV1gTkkzoEE7
  - 2026-12-03 抓取，224.6s；仅用于抽象机制研究（三态/行波/C 弯/剪影镜像/浅水投影/调试验收）。
  - **未下载或复制其源码、Shader、贴图、场景、UI、品牌**；抽帧只存 `/tmp/ref_pixel_fish/`，未入库、未在构建中使用。
  - 机制拆解与时间码见 `docs/原理拆解.md`，差异对照见 `docs/复刻来源与效果对照.md`。

## 复用方案

- `game-tech/GT-R05`：低分辨率 RT / 整数缩放 / 世界与 UI 分离；本项目只复用「640×360 + 最近邻 2× + 全分辨率 HUD」的思想，未复用 3D 后期链。
- `game-tech/GT-T01`：任务/验收/媒体/文档流程。
- `godot-3d-pixel-water-fish/docs/TECH.md`：640×360 + 最近邻 + GL Compatibility 的像素观感与性能证据方法（非代码依赖）。
- 评估未采用：`game-tech/GT-R02`（Voronoi 焦散）——本实现焦散由流体驱动的 trig 函数生成，不是 Voronoi F2−F1。

## 原创内容

- 全部 GDScript / Shader / HUD / 工具脚本。
- 像素鱼造型与 4 套调色板、水草、石头、气泡、沙底、水色、焦散、光柱、鱼影。
- 64×36 流体、脊柱链、三态 FSM、boids、食物/惊吓、调试/验收工具。

## 许可声明

- 本项目为内部技术复刻研究；参考视频只用于学习机制，不包含其任何受版权保护的素材。
- 字体遵循 OFL-1.1；Godot 遵循 MIT；其余原创内容随项目仓库使用。
