# CREDITS / 许可

## 运行时资产

| 资产/组件 | 来源 | 许可 | 说明 |
| --- | --- | --- | --- |
| `assets/shared/kaykit-rogue/Rogue.glb` + `Rogue_rogue_texture.png` | Kay Lousberg（KayKit）· 经 `game-assets` 资产库 `kaykit-rogue` 导入（canonical 在 `godot-garden/assets/models/kaykit/Rogue.glb`，sha256 `e825437c…`） | **CC0-1.0** | 公开回退角色（6,377 tris / 41 骨 / 76 动画）。用于 idle/walk/run/slash/dance 动画映射与全部公开截图/GIF/MP4。署名可选，此处置名致谢。 |
| 场景几何（地形/溪流/池塘/木桥/石灯/树/灌木/岩石/远山/草/花） | 本项目原创（`scripts/world.gd` 程序化生成） | 项目原创 | 无外部模型/贴图/音频 |
| 10 个 `.gdshader` + `character_lit.gdshader` | 本项目原创（光照/投影条带/顶点+接触 AO 结构复用自 T-20261205-001 `godot-lighting-layers` / GT-R17，参数与季节/天气/角色扩展为新做） | 项目原创 | — |
| UI/文案/布局 | 本项目原创 | 项目原创 | 运行时 SystemFont（PingFang SC / Hiragino Sans GB / Heiti SC / Microsoft YaHei / Noto Sans CJK SC 回退），不随项目分发字体文件 |

## 工具（非运行时依赖）

| 工具 | 用途 | 许可/备注 |
| --- | --- | --- |
| Godot 4.6 stable（GL Compatibility） | 引擎 / headless smoke / Movie Maker | MIT |
| ffmpeg 8.0.1 | AVI→MP4/GIF 编码 | 系统工具，仅编码 |
| Tripo CLI 0.11.6（缓存 npx 包） | 仅用于**尝试重新下载**既有私有任务（失败，未花 credits） | 商业服务条款；未上传/未生成新资产 |

## 私有模型 / IP 边界

- 用户提到的「Tripo 生成的鬼灭 P2 角色」属于第三方 IP 衍生测试资产，**从未进入仓库**。本次尝试从 Tripo 任务记录（rig `4ea49267…`、retarget `314ee067…`）重新下载时，服务返回 `files_expired=true`（云端 7 天保留期，2026-12-09 已删）；本地 `/tmp/tripo-demon-slayer/` 已清空，`~/Documents/private-assets/demon-slayer/` 无残留。
- **未花 credits 重新生成**，也未用任何 IP 素材替代或伪造；`godot-four-seasons/`、`shots/`、`media/`、README 及所有 commit 内容中**不包含任何鬼灭角色/参考图/渲染/截图**。
- 项目中仅保留通用的**外部私有模型加载路径**（`--private-model=<repo 外路径>` / `FOUR_SEASONS_PRIVATE_MODEL` / `~/Documents/private-assets/demon-slayer/*.glb`）：若用户日后自行把模型放回该外部目录，游戏会自动加载、按 AABB 缩放到 1.72 m、脚底 y=0、yaw 校正，并用名称包含 idle/walk/run/slash/dance 的动画；截图工具检测到私有角色时只写 repo 外目录。该路径缺失时自动回退到 CC0 KayKit Rogue / 程序化角色。
- 参考对象仅为用户口述需求（3D 场景 + 昼夜 + 四季天气），未参考/下载任何具体游戏画面或素材；见 `docs/复刻来源与效果对照.md`。

## 复用声明（game-tech / game-assets）

- `tech_refs`：**GT-R17**（Godot GL 十层光照 fallback：unshaded 自算光照 / 顶点 AO + 接触贴片 / 投影条带 / 天空 shader / ACES / glow / 屏幕后处理）、**GT-T01**（任务→README 媒体→验收门禁）；参考 **GT-R08**（日照/昼夜色温思路）。实现时重写并扩展，不直接复制参考工程文件。
- `asset_ids`：**kaykit-rogue**（CC0，已通过 `game-assets/tools/import_asset.py import --id kaykit-rogue --target godot-four-seasons` 导入）。
- 真新做：场景布局与程序化几何、季节/天气/闪电/积雪/结冰/落叶/花瓣/雨涟漪、角色三级回退与自算光照角色 shader、中文 UI、自动巡演、smoke/perf/截图/媒体工具与全部文档。
