# CREDITS · token-abound-trial（T-20261216-006）

## 本试验原创产出（本项目目录内）

| 文件 | 说明 | 许可 |
| --- | --- | --- |
| `reference/ref_1280x720.png` | 参考静帧（本任务用 Godot 4.6 + game-assets 摆景实时渲染所得，**原创帧**，无外部/电影素材） | 原创（本仓库项目资产） |
| `reference/godot_ref/build_reference.gd`、`project.godot` | 参考帧摆景脚本（Godot 4.6.stable，GL Compatibility） | 原创 |
| `build_scene.py`、`tools/render_orbit.py` | Blender 3.4.1 程序化建模 / 导出 / 渲染脚本 | 原创 |
| `models/*.glb`（6 个，v1/v2 快照在 `models/v1`、`models/v2`） | 程序化重建的低模 GLB（ground / path / windmill / tree / bush / rock，合计 1,034 tris）——**不复用任何 game-assets 网格或贴图**，只按其形态/配色做几何近似 | 原创（本任务） |
| `renders/*.png`、`video/shot.mp4`、`video/shot.gif` | Blender 3.4.1 EEVEE 渲染静帧 + 8 s 运镜 | 原创 |
| `compare.html`、`tools/verify_compare.js`、`tools/measure_scene.py` | 同帧对照页、Playwright 自检、量测脚本 | 原创 |

## 参考帧中复用的 `game-assets/` 资产（仅出现在 `reference/` 参考摆景里）

| asset_id | 路径 | 许可（MANIFEST.json） | 用法 |
| --- | --- | --- | --- |
| `tripo-windmill` | `game-assets/props/tripo-windmill/windmill.glb` | Original Tripo output (Tripo service terms) | 参考帧中的风车（本试验未消耗 Tripo credits） |
| `foliage-tree-chunju` | `game-assets/nature/foliage-tree-chunju/tree-chunju-lod0-merged.glb` | Original (project-owned) | 参考帧中的果树 |
| `foliage-bush-xiuqiu` | `game-assets/nature/foliage-bush-xiuqiu/bush-xiuqiu-lod0-merged.glb` | Original (project-owned) | 参考帧中的灌木×2 |
| `foliage-rock-taiyan` | `game-assets/nature/foliage-rock-taiyan/rock-taiyan-lod0-merged.glb` | Original (project-owned) | 参考帧中的岩石×2 |

> 参考摆景时 4 个 GLB 被临时拷贝到 `/tmp/token_trial_ref_godot/assets/` 供 Godot 导入；**仓库内不保留这些副本**，只保留 `build_reference.gd` 与生成出的参考帧。完整许可/哈希见 `game-assets/MANIFEST.json` 与 `game-assets/CREDITS.md`。

## 工具与版本

| 工具 | 版本 | 用途 | 许可 |
| --- | --- | --- | --- |
| Godot | 4.6.stable.official.89cea1439 · GL Compatibility（Intel HD Graphics 6000） | 参考帧摆景 + GLB headless 导入校验；交互页 Playwright 检查 | MIT |
| Blender | 3.4.1（`/Applications/Blender.app`） | 程序化建模 + GLB 导出 + EEVEE Legacy 静帧/运镜渲染 | GPL |
| Playwright | 本机 `/Users/ks_128/node_modules/playwright`（Chromium） | `compare.html` 自检与截图 | Apache-2.0 |
| ffmpeg / ffprobe | 系统安装 | MP4 / GIF 编码与探测 | LGPL/GPL（按构建） |
| Python + Pillow / NumPy | 3.13 / Pillow 12.2.0 / NumPy 2.4.4 | `tools/measure_scene.py` 量测 | PSF / HPND / BSD |

## 来源与边界

- 本试验对应 `docs/workflows/token-abound-office.md`（B 站 BV1eUCRzgEhW《太离谱了，Token管够办公室人人都成大师了》拆解）的 §5 最小试验方案；**不复用视频中的《流浪地球》画面、官方设定、品牌名、文案或任何第三方素材**。
- 未调用 Tripo / 任何付费 API；未联网下载素材。
