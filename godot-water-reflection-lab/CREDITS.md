# CREDITS · Water Reflection Lab

## 项目内容

- 代码、shader、程序化像素画（地面/风车/小屋/树/石头/芦苇/钓手/锦鲤/落叶/荷叶/UI 配色）、场景布局、文档：**本项目原创**，由 T-20261204-003 的 game-engineer 编写/生成。
- 没有使用任何外部贴图、模型、音频、字体文件或第三方运行时库。
- 字体：Godot `SystemFont` 使用操作系统字体（PingFang SC / Hiragino Sans GB / Noto Sans CJK 等）并允许系统回退；**不打包/再分发字体**。

## 引擎

- Godot Engine 4.6.stable — MIT License — <https://godotengine.org/>
- 渲染：GL Compatibility（OpenGL 4.1，Intel HD Graphics 6000）。

## 参考（只做技术/视觉语言研究）

- B 站《独立游戏 | 水和倒影》 — UP：零号su — <https://www.bilibili.com/video/BV13z1izHEAb>（短链 <https://b23.tv/X9aXlTI>）
  - 仅用于拆解：水面三层、倒影四步、脚底轴、0.6+0.4 sin/2.4px、12%/72%、22×11/4s、26 px/s 等抽象参数。
  - **未复制**作者的游戏/场景/角色/UI/字体/音频/品牌；参考帧只存 `/tmp/ref_water_reflection/`，未入库。
- 复用方法论与参数来源（`game-tech/`，仓库内）：
  - GT-R01《2D 海/河/湖/积水共用 1 个水面 Shader》——倒角距离、深度归一、sRGB source_color、岸边分层。
  - GT-R04《2D 雨丝 / 积水 / 双环涟漪 / 离线倒影》——动态 ArrayMesh 雨丝、固定池涟漪、屏幕空间雨。
  - GT-R06《像素海面：Gerstner + 动态镜像相机 + 碎金》——半分辨率倒影 RT、相机同步、关倒影停 RT。
  - GT-R07《2D 法线受光 + 单相机图集倒影》——脚底轴镜像、像素吸附、倒影染色。
  - GT-T01《技能路由 + 任务调度 + 资产库 + README 媒体 + QA 门禁》——交付与验收流程。
  - 具体复用/新做对照见 `docs/TECH.md` §8。

## 资产来源

- 无 CC0/CC-BY 资产；`asset_ids` 为空。
- 所有图像由本项目在运行时用 GDScript 逐像素生成；没有下载或再分发参考视频的帧/音频。
- 截图/视频/ GIF 由本项目在真实 GPU（Intel HD 6000）上截取，见 `docs/shots/` 与 `media/`。

## 许可

- 本项目代码与原创像素画：随仓库工作流分发（内部 demo）；如需对外发布，请沿用仓库的授权约定并保留本文件。
- Godot 引擎：MIT；系统字体：各自 OS 许可（仅运行时调用，不再分发）。
- 参考视频：版权归原作者；本仓库不包含其任何素材。
