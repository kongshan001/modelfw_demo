# CREDITS · Blender → Godot 零成本 3D 资产管线小样

## 资产

| 资产 | 来源 | 许可 |
|---|---|---|
| `WoodLantern`（木提灯，LOD0/LOD1/错误对照/z-up 对照） | 本项目原创；`blender/build_lantern.py` 程序化生成（T-20261210-001） | Original / project-owned |
| `lantern_palette.png`（64×64 调色板贴图） | 同上，脚本内生成 | Original / project-owned |
| 场景地面棋盘贴图、调试盒、尺度参照 | 运行时程序化生成（`scripts/main.gd`） | Original / project-owned |

**无第三方模型、贴图、字体或参考帧入库。** 所有几何/贴图/截图均在本机生成。

## 工具与版本

| 工具 | 版本 | 许可 | 用途 |
|---|---|---|---|
| Blender | 3.4.1（build 2022-12-20） | GPL | headless 建模、GLB 导出、EEVEE Legacy 预览 |
| Godot Engine | 4.6.stable.official.89cea1439 | MIT | 导入验证、真实 GPU 截图、GIF/MP4 转台 |
| glTF / GLB | 2.0（Khronos） | 开放规范 | 交换格式 |
| ffmpeg / ffprobe | 本机 Homebrew 构建 | LGPL/GPL（按构建） | MP4/GIF 编码与校验 |
| Pillow（研究脚本） | 本机 Python 环境 | HPND/PIL | 调色板/截图像素采样，未随包分发 |

字体：HUD/Label3D 使用 **Godot 默认主题字体**（随引擎分发），未额外打包字体文件。

## 研究来源

- 伯衡君（文末署名“行运设计师”）：《零成本开发狂喜！用Blender+Godot做3D游戏，高效做资产》，今日头条文章 `7684841589188903464`，短链 <https://m.toutiao.com/is/aDjoaiPJxIw/>，访问日期 **2026-12-10**。
  - 仅用于工作流研究与**转述/短引用**；未复制文章正文段落、图片或版式；文章观点与本文实测差异已在 `../docs/asset-pipeline/blender-godot-zero-cost.md` 标注。
- 仓库内复用/对照：`game-tech` GT-S01（Tripo→Blender→GLB）、GT-S02（朝向/重定向）、GT-S03（LOD）、GT-R13（本机 GL/Mobile 灯光限制）、`blender-hb7/README.md`（3.4.1 vs 4.2 渲染）、`game-assets/MANIFEST.json`（尺度/朝向记录）。

## 使用边界

- 本小样用于管线验证与文档示例，不是生产级 hero 资产。
- 若复制/改造本项目的脚本与资产到其他项目，保留本 CREDITS 的任务号与原创来源说明。
- 文章链接仅作来源引用，不代表作者对本实现的背书。
