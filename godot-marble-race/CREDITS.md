# CREDITS — 滚珠冲刺 · Rolling Rush（Godot 版）

- 任务：`T-20261130-011`，`T-20261130-008`（Three.js 版）的 follow-up。
- 项目：`godot-marble-race/`。所有游戏代码、赛道数据、几何、材质、UI 版式、粒子、工具和品牌「滚珠冲刺 / Rolling Rush」均为本任务原创/程序化生成。

## 运行时与工具

| 项 | 许可/说明 |
| --- | --- |
| Godot Engine **4.6 stable** | MIT，<https://godotengine.org>；引擎本身不随项目再分发，运行时使用本机安装的 Godot |
| 系统字体 | `PingFang SC` / `Hiragino Sans GB` / `Noto Sans CJK SC` / `Microsoft YaHei` / `Arial Unicode MS`，仅通过 `SystemFont` 运行时回退；项目不包含/不再分发字体文件 |
| ffmpeg / ffprobe | 仅用于把本任务采集的 30fps 帧编码成 MP4/GIF、校验时长/尺寸；不作为游戏运行时依赖 |
| Godot 4.6 SubViewport / CPUParticles3D / RigidBody3D / ConcavePolygonShape3D | 引擎内置能力；无第三方插件 |

## 原创 / 复用边界

- **未使用**：Three.js 版的代码或资产；参考站 <https://marbledescent.co.uk> 或 B 站视频 `BV1AcyYzoEnu` 的代码、模型、贴图、字体、UI、赛道数据、品牌；KayKit/Fox 等外部模型；外部字体/贴图/CDN。
- **参考研究**：父任务 T-20261130-008 已在 `/tmp` 完成机制研究与截图，参考帧未入库；本任务只延续自有 Three.js 版的抽象玩法与品牌，并做了完全不同的 Godot 实现与暮光峡谷视觉。
- **技术参考**：`game-tech/GT-T01`（流程/媒体/QA 门禁）、`GT-G01`（MultiMesh/共享材质批处理思路）；以及仓库内 `godot-voxel-topdown` 的 GL Compatibility 截图/探针/smoke/Movie Maker 流程、`godot-garden` 的中文 SystemFont/Panel 风格。只复用思路与项目风格，代码为本任务新写。
- `asset_ids=[]`；无第三方运行时依赖。

## 媒体

- `docs/shots/*.png`、`docs/shots/marble_race_10s.mp4`、`docs/shots/marble_race_10s.gif` 均由本任务用 Godot 真实 GPU 渲染/采集，再用 ffmpeg 编码；不含参考站点/视频素材。
- 10 秒视频为演示时间线（标题 1.6 s + 31% 赛道段落），不是完整一局；完整一局的验收数据见 `TECH.md` 与 `docs/迭代记录.md`。

## 代码使用

项目代码按仓库内部 demo 使用；未声明为对外商业授权。若需对外分发，请同时保留 Godot 的 MIT 许可与本 CREDITS 的原创/边界说明。
