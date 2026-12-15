# CREDITS · 直出绘画过程（Paint Process Lab）

任务 `T-20261215-006`。本项目运行期资产全部为**原创程序化生成**，无第三方模型、贴图、字体或运行时库。

## 原创资产（本项目内新做）

| 类别 | 内容 | 生成方式 |
| --- | --- | --- |
| 画作 | 《云海星鲸》：圆月、星鲸（长角/胸鳍/尾鳍/腹沟/星纹）、两条极光飘带、云海、云上灯塔/光束、星芒、水母灯、飞鸟 | GDScript 程序化几何（Catmull-Rom / 椭圆弧 / 圆并集 / 扫描线弦填充等）+ 确定性随机种子；`scripts/paint_scene.gd` |
| 笔触计划 | 方案 A「写意细线」1,813 笔 / 方案 B「结构色块」2,472 笔（5 阶段：草稿/线稿/底色/明暗/刻画） | `scripts/paint_art_a.gd`、`paint_art_b.gd`、`paint_plan.gd`（调度 + 采样工具） |
| 笔触几何 / Shader | 折线→三角带（taper/渐变/alpha 渐隐/fill 标记）；羽化边缘、笔毛条纹、飞白 | `scripts/stroke_geo.gd`、`shaders/brush_stroke.gdshader`（手写 Godot Shading Language canvas_item） |
| 渲染 / 交互 | 冻结层+活动层增量渲染、活动笔触覆盖层、笔刷光标、时间线/运输/阶段跳转/视图/主题/参数 | `scripts/paint_canvas.gd`、`main.gd`、`paint_ui.gd`、`scenes/main.tscn` |
| UI | 中文顶栏 / 双方案头部 / 底栏（19 按钮、3 滑杆、自绘 Scrubber、进度线） | GDScript Controls（代码构建，无 theme 文件） |
| 字体 | 运行期 `SystemFont` 回退（PingFang SC / Hiragino Sans GB / Heiti SC / Microsoft YaHei / Noto Sans CJK SC / Arial Unicode MS） | **不打包字体文件**；跨平台缺 CJK 字体时可能 tofu |
| 文档 / 媒体 | `README.md`、`docs/*.md`、`docs/perf.json`、`docs/shots/*.png`（19 张）、`docs/paint_process_demo.mp4/.gif` | 本项目自产（真实 GPU 截图 / `--write-movie` 录屏 + ffmpeg 转码） |

## 工具（构建 / 取证，不随项目分发）

| 工具 | 版本 | 许可 / 说明 |
| --- | --- | --- |
| Godot Engine | 4.6.stable | MIT |
| yt-dlp | 2026.08.19 | Unlicense（仅用于下载参考视频到本地 `/tmp/paint_process_ref/`） |
| ffmpeg / ffprobe | 系统安装 | LGPL/GPL（抽帧、MP4/GIF 转码、时长校验） |
| Python + Pillow | 3.13 | PSF / HPND（抽帧拼图、头部条裁切、像素采样分析） |
| macOS `sysctl` | 系统 | 记录 loadavg（probe 用） |

## 参考与许可边界

- 参考视频：B 站 `BV1fNUczBELn`《震惊瘫坐！deepseek1214直出绘画过程 vs GPT6.3Astra！》（UP：雨林霖木木，2026-12-15 访问）。仅用于**研究机制/节奏/界面与视觉语言**（阶段顺序、分屏对比、笔数计数、两边笔触节奏差异）；视频画面、音频、角色造型与画风、标题卡版式、文案、模型名/品牌均**未复制**，参考帧只存本地 `/tmp/paint_process_ref/`，未入库。
- 本项目 UI 与代码字符串**不含**参考视频中的模型名/品牌词（smoke 有品牌词守卫检查）。
- 本仓库 `game-assets/` 既有 CC0/KayKit 等资产**未使用**（`asset_ids = []`）。
- 复用自仓库其它项目的仅是**方法/经验**（`tech_refs = [GT-T01]`；`godot-astra-vfx` 的 probe/screenshot/媒体管线与 `SystemFont` UI 约定、`godot-pool-caustics` 的性能/对照口径），未复制其代码或素材；所有新代码与新画作均为本项目原创。
- 依 `game-replication-playbook`：复刻工程必须保留 `docs/复刻来源与效果对照.md`（见该项目内文件）。
