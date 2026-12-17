# CREDITS · 《星火暖屿 · 荒岛生火手记》

## 素材来源与许可

| 类别 | 内容 | 来源 / 生成方式 | 许可 |
| --- | --- | --- | --- |
| 3D 模型 / 网格 | 岛屿地形、树、椰树、石头、草丛、花、蘑菇、栈桥、篝火、81 件木屋、木屋、鱼群、浮漂、主角、浮标、帆船 | **全部本项目原创程序化几何**：`scripts/world_view.gd` / `scripts/character_view.gd` 用 Godot 原语（BoxMesh/SphereMesh/CylinderMesh/TorusMesh/PlaneMesh）与 `SurfaceTool` 顶点色网格在运行时生成 | 原创（本项目） |
| 贴图 | 无图片资产。径向光晕 / 风痕 / 海水图案由 `GradientTexture2D` 与 `shaders/water.gdshader` 运行时生成 | 原创 | 原创（本项目） |
| 字体 | 系统字体 `SystemFont`（macOS 回退序列 PingFang SC / Hiragino Sans GB / Heiti SC / Microsoft YaHei / Noto Sans CJK SC；标题 Songti SC / STSong / Noto Serif SC） | 运行时从操作系统取字，**不随仓库分发字体文件**；未复用 `game-assets/fonts` 子集字体（其 394 个汉字不含本作文案用字） | 系统字体（不重分发） |
| 音效 | 18 条短音（点击/拉弓/火星/吹散/点燃/鱼讯/收线/落锤/通关…） | **代码合成**：`scripts/sfx.gd` 生成 16-bit / 22050 Hz PCM `AudioStreamWAV`（正弦、滑音、带通噪声、音符序列） | 原创（本项目） |
| 背景音乐 / 旁白 | 无 | 未引入（不复制参考视频的音乐 / TTS 旁白） | — |
| 引擎 | Godot 4.6.stable（GL Compatibility） | MIT | MIT |

**未复用共享资产库**（`asset_ids=[]`）：本任务要求原创程序化美术，未从 `game-assets/` 引入任何模型/贴图/字体。

## 参考来源（仅研究，不入库）

- 视频：《GPT 重回王座 6.3 astra…》今日头条 `https://m.toutiao.com/video/7719951555369157156/`（UP 越野狂飙模拟营，82.18 s，1280×720）。
- 只提取**玩法结构 / 信息层级 / 视觉语言**（5 步取火、吹火风力-火候节奏、试探/咬钩钓鱼、81 件分阶段搭屋、米色卡+深色胶囊 HUD 层级、暖沙/黄绿/青绿三色块配色关系）。
- 参考帧与放大对比图只存本地 `/tmp/astra_game_ref/`，**未提交进仓库**、未进构建、未进 README。
- 未复制：视频中的角色造型（护目镜/红头巾/青绿背心）、"ASTRA / 荒岛求生"名称、任何画面/UI 截图/代码文本（`world.js` `xinzhu.js`）、旁白与音乐。
- 项目名《星火暖屿》、所有中文文案（提示语、任务名、结算语）均为原创。

## 复用技术方案（tech_refs）

| ID | 方案 | 本项目的用法 |
| --- | --- | --- |
| [GT-R17](../game-tech/SOLUTIONS/rendering/R17-godot-gl-ten-layer-lighting-fallbacks.md) | Godot GL 十层光照 + 无直射光 fallback | 本机 GL 直射光/阴影不可靠 → 全场 **unshaded**，明暗写进调色板与地形逐面顶点色；假阴影用径向 alpha 面片；火焰/光晕用加色 billboard |
| [GT-R02](../game-tech/SOLUTIONS/rendering/R02-pool-caustics-voronoi.md) | Voronoi 池底焦散 | 只借"焦散=高对比亮纹叠加在浅色底上"的思路；本项目海水 shader 用两组正弦交织（更便宜），未复用其代码 |
| [GT-R01](../game-tech/SOLUTIONS/rendering/R01-water-2d-multibody.md) | 2D 海/河/湖共用 1 个水面 Shader | 借"单 shader 多色带 + 岸边白沫带"思路；环岛海水改写为 spatial shader，岸线公式与 `GameSim.island_radius(θ)` 同源 |
| [GT-T01](../game-tech/SOLUTIONS/tools/T01-skill-routing-task-delivery.md) | 技能路由 + 任务调度 + README 媒体 + QA 门禁 | 按 `gamedev-router` 选 active skills；README 效果展示、smoke/perf/截图/媒体自检与 `verify.sh` 沿用门禁结构 |
| — | 自身新做（未抽取 game-tech 条目） | 逻辑/视图分离的纯逻辑 `GameSim` + 事件队列；状态驱动 autoplay bot + 截图矩阵共用；水 shader 与岛屿半径共用公式实现岸线一致 |

## 使用的 Skill / 工具（实际）

- `.claude/skills/gamedev-router/SKILL.md`（路由：Godot 4.6 → `godot-shaders` + `godot-3d-essentials`）
- `.claude/skills/godot-shaders/SKILL.md`（spatial shader + uniform + headless `compile_shaders.gd` 检查）
- `.claude/skills/godot-3d-essentials/SKILL.md`（GL Compatibility 约束、current Camera3D、材质/material_override）
- 工具：Godot 4.6 headless / 真实 GPU（Metal→OpenGL 4.1 Intel HD 6000）、Movie Maker (`--write-movie --fixed-fps 30`)、ffmpeg/ffprobe、yt-dlp（参考视频下载到 `/tmp`）、PIL/NumPy（参考帧拼板 / 取色）。
