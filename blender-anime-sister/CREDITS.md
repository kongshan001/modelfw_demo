# CREDITS · 小铃 / Xiaoling

## 资产来源（全部原创）

| 项 | 来源 | 许可 |
|---|---|---|
| 角色设计、名称「小铃 / Xiaoling」、配色、服装组合 | 本项目原创（T-20261215-002，2026-12-15） | 项目自有（Original, project-owned） |
| `xiaoling.blend` / `xiaoling.glb` 全部网格 | `scripts/build_sister.py` + `sis_common.py` 程序化生成（Blender 3.4.1） | 项目自有 |
| `textures/T_*.png`（7 张 256² 程序化贴图） | `scripts/sis_textures.py` 用 numpy/math 生成，无外部图像输入 | 项目自有 |
| `renders/*`（turnaround / 特写 / 线框 / contact sheet / turntable GIF+MP4） | Blender 3.4.1 EEVEE Legacy 实机渲染 + Pillow/ffmpeg 合成 | 项目自有 |
| `Idle` 动画 | 脚本内正弦曲线关键帧（`build_sister.py::build_idle`） | 项目自有 |

**未使用任何第三方模型、贴图、材质、HDRI、字体图、付费插件或生成式图片。** 仓库内未提交任何参考图/截图/同人图。

## 参考边界（IP）

- 用户请求提到「参考鬼灭之刃男主角的妹妹」，**仅参考抽象的妹妹系气质**（娇小身形、和风服饰轮廓、活泼大眼、4.5–5.5 头身），属于类型/风格层面的启发。
- **没有**下载、描摹、图生图或以任何形式使用《鬼灭之刃》官方立绘、动画截图、同人图、模型或贴图。
- **没有复制**该作角色的专有元素：无竹筒口衔、无花札耳饰（本角色无耳饰）、无粉绿市松（棋盘格）羽織、无黑发橙梢、无该作名称作为产品名。
- 本角色为原创组合：见习巫女 + 振袖小袖 + 藍染青海波短羽織 + 緋袴 + 巾着 + 楓叶发簪 + 铃铛（「小铃」）。

## 内部复用（同仓库、自研，非第三方）

- 脚本骨架（场景 reset、toon 材质节点、反壳描边、UV 球体/管体/发片 helper、22 骨绑定与最近骨权重、Principled 导出材质转换）改写自 `agent-probes/blender-anime-girl/scripts/build_qinghe.py`（T-20261121-029，青禾探针，同仓库原创）。
- 形态键/眨眼导出经验参考 `docs/BLINK.md`（T-20261125-011）——本任务未做 morph，只沿用其「`export_nla_strips=False` + `frame_start=0`」导出约定。
- 渲染/验收工具链思路参考 `agent-probes/blender-anime-girl/scripts/{render_qinghe,make_sheets,validate_glb}.py`，已按本角色重写与扩展。

## 工具与版本

| 工具 | 版本 | 许可 | 用途 |
|---|---|---|---|
| Blender | 3.4.1（`/Applications/Blender.app`，EEVEE Legacy） | GPL-3.0 | 建模/绑定/动画/渲染/GLB 导出与复导入 |
| Python 3.13 + Pillow 12.2 + NumPy 2.4 | 系统 Python | PSF / MIT-CMU / BSD | contact sheet、GIF/MP4 合成 |
| ffmpeg / ffprobe | 系统安装 | LGPL/GPL（按构建） | turntable MP4 编码、时长校验 |
| glTF 2.0 Blender IO（内置） | Blender 3.4.1 自带 | BSD-3-Clause（glTF 规范） | GLB 导出 |
- 未使用 Blender 4.2 / EEVEE Next（本机 Intel Mac 上 SIGSEGV，见 `agent-probes/blender-anime-girl/README.md` 引擎实测表）。
- 未调用 Tripo 或任何生成式模型；本管线为纯程序化 Blender 脚本。
