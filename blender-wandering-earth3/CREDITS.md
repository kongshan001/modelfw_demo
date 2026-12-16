# CREDITS · 《流浪地球3》开场镜头程序化复刻（T-20261216-002）

## 版权与参考边界（必读）

- 参考视频：B 站《震惊瘫坐，GPT6.3 Astra 建模复刻《流浪地球3》》<https://www.bilibili.com/video/BV1HRC9z7ERo>（UP：CG快报，179.54 s，2026-12-14 投稿）。视频内 7.1–64.7 s 为 **《流浪地球3》预告片片段**，**版权归预告片原作者/片方所有**。
- 本项目是**学习目的、非商用**的原创程序化重建（original procedural reconstruction for study, non-commercial）：只研究镜头语言（构图/机位/运镜/灯光/色彩/资产构成）与抽象三维形制，**不使用**原片或 GPT 复刻版的任何帧、模型、贴图、字幕、音乐、音效、片名字体/书法标题。
- **未入库任何参考素材**：下载的参考视频与抽帧只存于本地 `/tmp/wandering_earth3_ref/`（不入 git）；本目录下所有图片/视频均为本工程 Blender 3.4.1 实机渲染的全原创画面（`wandering_earth3.blend` + `scripts/*.py` 生成）。
- 场景中的「03」编号球穹顶、发射塔、A 字吊架、行星发动机巨环、独石塔列、雪地运输车等均为**按镜头观察用代码重新建模的通用工业/科幻要素**，不是片方资产；项目名/目录名仅用于标明学习对象，不作为任何产品或商标使用。
- 没有下载、复制、解析或再分发原片素材与第三方模型/贴图/HDRI/字体文件。

## 资产来源（全部原创、程序化）

| 项 | 来源 / 生成方式 | 许可 |
| --- | --- | --- |
| 全部网格（地形、03 穹顶与平台、发射塔、A 字吊架、行星发动机巨环、独石塔、门墩、车辆、履带车、飞行器、雪片、雾片） | `scripts/build_we3.py` + `scripts/we3_common.py`，Blender 3.4.1 `bpy`/`bmesh`/`mathutils` 纯代码生成 | 项目自有（Original, project-owned） |
| 数字「03」与副标题文字网格 | Blender 内置默认字体 `Bfont` → `bpy.ops.object.convert(target='MESH')` → 顶点按球面包裹；无外部字体文件 | Blender 内置字体（GPL 随 Blender 分发；仅离线生成网格，不随项目分发字体文件） |
| 全部材质（雪地噪声、岩石、钢、穹顶面板、机械黄/橙、灯塔自发光、雪片自发光、径向雾片） | `we3_common.py` / `build_we3.py` 节点图程序化生成，**0 张贴图、0 张外部图片**（`len(bpy.data.images)==0`） | 项目自有 |
| 灯光 / 世界（阴天渐变天空、主/辅/轮廓三盏 Sun） | `build_we3.py::setup_world_and_lights` | 项目自有 |
| 相机与运镜（CamA 9 关键帧、CamB 3 关键帧、5 个静帧机位、第 84 帧硬切） | `build_we3.py::build_cameras` | 项目自有 |
| 合成器曝光斜坡（0 → −0.60 EV，对齐原片逐渐压暗） | `build_we3.py::setup_compositor` | 项目自有 |
| 渲染静帧 12 张、动画 144 帧、MP4 / GIF / contact sheet | Blender 3.4.1 EEVEE Legacy 实机渲染 + Pillow + ffmpeg | 项目自有 |
| `wandering_earth3.blend` / `wandering_earth3.glb` | 同上构建脚本导出 | 项目自有 |

## 工具与版本（仅作工具使用）

| 工具 | 版本 | 许可 | 用途 |
| --- | --- | --- | --- |
| Blender | **3.4.1**（`/Applications/Blender.app`，EEVEE Legacy；本机 Intel HD 6000，不用 4.2 EEVEE Next） | GPL-3.0 | 建模/材质/灯光/相机/渲染/GLB 导出与复导入 |
| yt-dlp | 系统安装 | Unlicense | 仅本地下载参考视频到 `/tmp` 用于拆解（不入库） |
| ffmpeg / ffprobe | 系统安装 | LGPL/GPL（按构建） | 抽帧、MP4 编码、GIF 调色板量化 |
| Python 3.13 + Pillow 12 | 系统 Python | PSF / MIT-CMU | contact sheet、对比图（本地）、GIF 尺寸校验 |

- 未使用 Blender 4.2 / EEVEE Next（Intel HD 6000 上 SIGSEGV）。
- 未调用 Tripo 或任何生成式图像/视频/3D 模型；本管线为纯程序化 Blender 脚本（`asset_ids=[]`）。

## 内部复用（同仓库、自研）

- 工具链思路：Blender 3.4.1 headless 构建 → `.blend` → 渲染 → ffmpeg 封装；`export_nla_strips=False`、`frame_start=0` 等 GLB 导出约定参考 `docs/Blender-Godot-FX-pipeline.md`（GT-S01）、`blender-wukong/`（程序化角色 + EEVEE 渲染脚本结构）、`blender-anime-sister/`（渲染耗时记录、断言脚本、README「效果展示」结构）。未复制这些项目的代码或资产；本工程脚本为重新编写。
