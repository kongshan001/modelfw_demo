# CREDITS · Astra VFX Lab

任务 `T-20261215-001`。本项目所有运行期资产为**原创程序化生成**，无第三方模型、贴图、字体或运行时库。

## 原创资产（本项目内新做）

| 类别 | 内容 | 生成方式 |
| --- | --- | --- |
| Shader ×14 | `shaders/*.gdshader`（地面网格、地面法阵 9 式、光柱 5 式、光球/环涡 5 式、熔岩球、漩涡池、弧月火刃、流星、金砂/火焰漏斗、气泡盾、粒子 9 形×6 运动、角色表面/熔火、烟、暗角） | 手写 Godot Shading Language（GL Compatibility），无贴图采样 |
| 网格 | QuadMesh / CylinderMesh / SphereMesh / TorusMesh / BoxMesh / PlaneMesh | 运行时由 GDScript 程序化创建（`scripts/fx_mesh_lib.gd`） |
| 粒子 | MultiMesh + `particles.gdshader`（每场 1 dc） | 运行时填随机种子自定义数据/颜色 |
| 角色 | 原创低模法师、战士（基本体拼装） | GDScript（`scripts/character.gd`） |
| 特效 | 17 个池化 rig（16 类 + 金砂 ABC 三版） | GDScript（`scripts/fx_stage.gd`） |
| UI | 中文列表 + 8 参数台 + 按钮/热键 | GDScript Controls（`scripts/fx_ui.gd`） |
| 字体 | 运行期 `SystemFont` 回退（PingFang SC / Hiragino Sans GB / Heiti SC / Microsoft YaHei / Noto Sans CJK SC） | **不打包字体文件**；跨平台缺 CJK 字体时可能 tofu |
| 文档/媒体 | `docs/*.md`、`docs/shots/*.png`、`docs/astra_vfx_demo.mp4/.gif` | 本项目自产 |

## 工具（构建/取证，不随项目分发）

| 工具 | 版本 | 许可/说明 |
| --- | --- | --- |
| Godot Engine | 4.6.stable | MIT |
| yt-dlp | 2026.08.19 | Unlicense（仅用于下载参考视频到本地 `/tmp`） |
| ffmpeg / ffprobe | 系统安装 | LGPL/GPL（抽帧、MP4/GIF 转码） |
| Python + Pillow | 3.13 | PSF / HPND（抽帧拼图、主色采样） |
| macOS `sysctl` | 系统 | 记录 loadavg（probe 用） |

## 参考与许可边界

- 参考视频：B 站 `BV17kyPzKETN`《用GPT6.3Astra在Godot里做特效》（UP：写点bug）。仅用于**研究特效构成/时序/配色**；视频画面、音频、原 UI 版式与文案、人物模型均**未复制**，参考帧只存本地 `/tmp/astra_vfx_ref/`，未入库。
- 视频中 UP 明示「人物另有素材授权限制」→ 本项目人物为原创几何角色，不使用任何外部人物资产。
- 本仓库 `game-assets/` 既有 CC0/KayKit 等资产**未使用**（`asset_ids=[]`）。
- 复用自仓库其它项目的仅是**方法/经验**（见 `docs/TECH.md` §2），未复制代码或素材。
