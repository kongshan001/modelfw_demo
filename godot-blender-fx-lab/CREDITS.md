# CREDITS · Blender × Godot 特效实验室

## 项目资产 / 代码

- **全部原创**，任务 `T-20261213-001`（2026-12-13）：
  - 3 款鲤鱼（Kohaku/Showa/Ogon）、6 骨飘带、刀光弧、法阵环的网格、UV、顶点色、骨骼、蒙皮权重、动画。
  - Godot 场景/程序化网格/着色器/粒子/UI/工具/截图/视频/GIF。
- 未使用参考游戏/视频的素材、第三方模型、贴图、字体文件、UI、Logo、品牌或付费插件。
- 未使用 Tripo/AI 生成资产；`blender/build_fx_assets.py` 程序化生成全部几何。
- 无第三方运行时依赖；项目只用 Godot 4.6 内置类。

## 工具

| 工具 | 用途 | 许可/说明 |
| --- | --- | --- |
| Blender 3.4.1（Intel Mac） | headless Python 建模/UV/骨骼/动画/GLB 导出/复导入 | GPL；本机 `/Applications/Blender.app/Contents/MacOS/Blender`；4.2 EEVEE Next 在 Intel HD 6000 崩溃，故不用 |
| Godot 4.6 stable | 运行时/Shader/粒子/截图/Movie Maker | MIT |
| ffmpeg 8.0.1 | AVI→MP4、GIF、抽帧/校验 | LGPL/GPL（按构建） |
| Pillow | 标注 A/B 拼图 | MIT |
| macOS 系统字体（PingFang 等） | UI 中文运行时回退 | 不随项目分发；缺字体环境回退默认字体 |

## 技术与参考（只复用抽象/管线，不复制代码/资产）

- `game-tech/GT-S01`：Blender 3.4.1 → GLB 导出参数与坑（apply transforms、Y-up、`export_nla_strips=False`、`frame_start=0`）。
- `game-tech/GT-R11`：UV 旋转/极坐标/拖尾/时间衰减的 VFX 组织方式（雷达项目，未复制代码）。
- `game-tech/GT-R12`：3D 拖尾分层与 A/B 决策（未复制代码）。
- `blender-godot-pipeline-test` + `docs/asset-pipeline/blender-godot-zero-cost.md`：apply transforms/Y-up/导入断言/本机 GL 灯光失效结论。
- `blender-hb7`：Blender 3.4.1 EEVEE Legacy 在 Intel Mac 的可用性。
- `godot-radar-scan-afterglow` / `godot-marble-race`：smoke/probe/screenshot 工具组织、GL unshaded/中文字体回退风格（思路复用，代码新写）。

## 媒体

- `docs/shots/*.png`：真实 GPU（Intel HD 6000 / GL Compatibility）1280×720 截图。
- `docs/fx_lab_10s.mp4` / `.gif`：Godot Movie Maker 固定 30fps 时间线录制；ffmpeg 转码。
- `docs/shots/13_fish_comparison.png`、`14_slash_comparison.png`：Pillow 拼图，数据来自同机位截图。

## 使用/再分发

- 本项目资产/代码可用于本仓库及其衍生；如再分发，请保留本 CREDITS 与任务编号。
- Godot/Blender/ffmpeg/Pillow 按各自许可；系统字体不随项目分发。
