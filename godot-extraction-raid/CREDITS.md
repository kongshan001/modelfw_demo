# CREDITS · 残响中继站 / Afterwave Relay

## 资产来源

本项目**没有使用任何第三方美术、音频、字体文件或 3D 模型**。`asset_ids = []`。

| 内容 | 来源 | 许可 / 说明 |
| --- | --- | --- |
| 地图、墙面、掩体、角色、敌人、补给箱、升降台、拾取物 | 本项目原创，GDScript `_draw()` 程序化矢量绘制（`station_map.gd` / `player.gd` / `enemy.gd` / `loot_chest.gd` / `extraction_zone.gd` / `pickup.gd`） | 原创 |
| 9 个物品图标 | 本项目原创程序化绘制（`item_art.gd`） | 原创 |
| HUD / 背包 / 大厅 / 结算 / 准星 / 特效 | 本项目原创程序化绘制（`hud.gd` / `backpack_panel.gd` / `base_screen.gd` / `result_screen.gd` / `crosshair.gd` / `fx.gd` / `ui_theme.gd`） | 原创 |
| 暮色光照 shader | 本项目原创 GLSL（`shaders/dusk_overlay.gdshader`） | 原创 |
| SDF 手电软阴影 shader / 距离场 | 本项目原创 Godot 4 gdshader + GDScript（`shaders/sdf_flashlight.gdshader`、`scripts/sdf_field.gd`），算法思路学习自下方列出的公开课程/视频，代码为独立重写 | 原创实现；参考只记思路与参数 |
| 中文字体 | 运行时 `SystemFont`（PingFang SC / Hiragino Sans GB / Noto Sans CJK SC / Microsoft YaHei / WenQuanYi Micro Hei / sans-serif） | 不打包字库；使用系统已安装字体 |
| 引擎 | Godot Engine 4.6 stable（`4.6.stable.official.89cea1439`） | MIT License |

## 玩法与架构参考（仅抽象思路，未复制素材/文案/美术）

- 用户请求（2026-12-14 飞书消息）：用最新 DeepSeek 模型开发一个 Godot 2D 俯视角搜打撤游戏。
- 仓库内工作流与经验：`docs/workflows/game-replication-playbook.md`、`game-tech/INDEX.md`（GT-T01 技能路由/验收流程）。
- 同仓库旧项目 `godot-fog-harbor`（T-20261121-026，同样是俯视角搜打撤）：仅复用**经过验证的工程结构与验收思路**——纯逻辑 RefCounted 分层、确定性箱子 RNG、demo API 驱动截图/视频/测试、SubViewport 预烘焙地图、单 pass 全屏光照 shader、headless smoke + 截图 + 源帧采集 + 性能探针的工具形态。**名称、世界观、地图布局、色板、UI 版式、图标、物料表、敌人造型、数值、文案全部重新原创**（对照见 `docs/复刻来源与效果对照.md`）。
- 算法参考（T-20261215-004，2026-12-15，仅学习算法原理与参数，未复制代码/画面）：B 站《Shader 解析 20｜潜行手电筒》BV1EmCfztE8J（UP `Hankz__`）与课程页 <https://shader01.hkz404.com/lessons/stealth-soft-shadows/>；2D SDF → 安全圆 Ray Marching → `k·h/t` 软阴影。拆解见 `docs/参考拆解.md`；参考视频/抽帧只存本地，未入库。

## 生成记录

- 代码、程序化美术与文档由 AI worker（角色 `game-engineer`，模型路由 `deepseek-flash` → DeepSeek-V4.1-Flash-1214，2026-12-14）编写；无第三方代码片段、无外部 CDN、无付费插件。T-20261215-004 follow-up 由 `game-engineer` worker 于 2026-12-15 原创扩展（SDF 距离场 / 手电软阴影 shader / 潜行集成 / 验收与文档）。
- 验收媒体（`docs/shots/*.png`、`docs/extraction_demo.mp4`、`docs/extraction_demo.gif`、`docs/stealth_demo.mp4`、`docs/stealth_demo.gif`）均为本机真实 GPU 渲染（Intel HD Graphics 6000 / OpenGL 4.1 Compatibility）的实机画面，未使用 mockup 或参考帧。

## 许可边界

- 本项目只借鉴「搜打撤（extraction shooter）」这一通用玩法类型，不基于任何具体作品；未使用任何参考游戏的名称、角色、UI、Logo、素材或画面。
- 仓库内未提交任何第三方参考帧/视频。`docs/` 下的全部媒体为本项目真实运行产物。
