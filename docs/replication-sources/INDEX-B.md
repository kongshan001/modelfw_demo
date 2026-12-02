# 复刻来源与效果对照 · 历史批次 B（2026-11-19 → 2026-11-29）

> 归档日期：2026-12-02 · 范围：2026-11-19 至 2026-11-29 期间，`docs/task-plans/game-demos.md` / `3d-assets.md` / `research-docs.md` 中带外部链接、要求“复刻/复现/还原”且有对应工程目录的任务。
> 方法：任务记录 → 项目 README/TECH/迭代记录/QA/美术复评 → 媒体文件存在性核对；b23.tv 短链于 2026-12-02 用 `curl` 解析，Toutiao 短链解析为视频 ID。视频发布时间/时长等未重新抓取的字段一律标 `NOT RECORDED` / `partial`，不编造。
> 状态定义：`complete` = 来源、工程、文档、媒体齐备；`partial` = 工程存在但任务 failed/后续未闭环；`missing-project` = 任务已建单但无工程目录；`missing-source` = 有工程但来源不可追溯（本批次 0）。

## 1. 覆盖总表

| 任务 ID | 日期 | 项目 | 来源（短链 → ID） | 原游戏 / 原效果 | 文档 | 状态 | 备注 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| T-20261129-001 | 11-29 | `foliage-forge/` | B站 `b23.tv/QRF0D5e` → `BV1Q614zfEKt` | 一键生成风格化植物 V2.0 | [doc](../../foliage-forge/docs/复刻来源与效果对照.md) | complete | 参考仓库 Non-Commercial，未复用 |
| T-20261127-016 | 11-27 | `godot-pool-caustics/` | B站 `b23.tv/hT1L003` → `BV1QS1Hz7EDw` | Shader 解析 11｜池底光斑 | [doc](../../godot-pool-caustics/docs/复刻来源与效果对照.md) | complete | — |
| T-20261127-007 / 011 | 11-27 | `godot-dusk-garden/` | B站 `b23.tv/zM5iPk4` → `BV1sEpE6pEWK` | 傍晚废墟花园 3D 像素场景 | [doc](../../godot-dusk-garden/docs/复刻来源与效果对照.md) | complete | 独立美术复评 T-010 仍 queued |
| T-20261127-017 / 018 ~ 023 | 11-27 | `godot-legion-td/` | B站 `b23.tv/Aa3PdUh` → `BV1kZyrzSEVM` | 《军团塔防》塔防+RTS+肉鸽 | [doc](../../godot-legion-td/docs/复刻来源与效果对照.md) | complete | 美术复评 **6.4/10 REJECT**；压测规模未达标 |
| T-20261127-005 | 11-27 | `godot-occlusion-lab/` | B站 `b23.tv/z2AF0Ad` → `BV152sW6xEJb` | Godot 角色遮挡 4 种处理 | — | **missing-project** | 任务 queued，无工程目录 |
| T-20261127-001 / 003 | 11-27 | `godot-camera-rain-town/` | B站 `b23.tv/hwcAlDJ` → `BV1F2ydzsEYU` | 雨只下在镜头里 | [doc](../../godot-camera-rain-town/docs/复刻来源与效果对照.md) | **partial** | T-001 failed（WIP 可运行）；T-003 昼夜未实现 |
| T-20261127-002 | 11-27 | `godot-chain-lightning-vfx/` | B站 `b23.tv/6m6vYhP` → `BV1P6yYzcEaS` | 连锁闪电 VFX（5 步） | — | **missing-project** | 任务 queued，无工程目录 |
| T-20261126-024 | 11-26 | `godot-sproutbound/` | B站 `b23.tv/huVtu9e` → `BV1Z8yCz2Er7` | Claude+Codex+Godot 3D 游戏 | [doc](../../godot-sproutbound/docs/复刻来源与效果对照.md) | complete | — |
| T-20261126-022 | 11-26 | `web-html-tower-defense/` | B站 `b23.tv/ech1X6H` → `BV1Pb1czGEHc` | 单文件 HTML 塔防（Cinderwatch MIT） | [doc](../../web-html-tower-defense/docs/复刻来源与效果对照.md) | complete | 未复用 Cinderwatch 代码/素材 |
| T-20261126-029 | 11-26 | `godot-emberhold-3d/` | 同上 | HTML 塔防的 Godot 3D 移植 | [doc](../../godot-emberhold-3d/docs/复刻来源与效果对照.md) | complete | 3D 美术/QA/复评 T-030~032 已取消 |
| T-20261126-017 | 11-26 | `godot-swarm-autobattler/` | B站 `b23.tv/2vtJIfx` → `BV1EssS6iEux` | 《全军出鸡》百倍单位自走棋 | [doc](../../godot-swarm-autobattler/docs/复刻来源与效果对照.md) | complete | 2D QA/复评取消；3D 压测 T-033 failed |
| T-20261126-016 | 11-26 | `godot-foldpath-puzzle/` | B站 `b23.tv/dM7vHb6` → `BV1o9pQz2EWm` | Monument Valley 不可能几何 | [doc](../../godot-foldpath-puzzle/docs/复刻来源与效果对照.md) | complete | — |
| T-20261126-015 | 11-26 | `godot-knotline-puzzle/` | B站 `b23.tv/PGfHEPL` → `BV1DDKKzPEHE` | Trifolium 3D 一笔画打结 | [doc](../../godot-knotline-puzzle/docs/复刻来源与效果对照.md) | complete | — |
| T-20261126-014 | 11-26 | `godot-hueroll-puzzle/` | B站 `b23.tv/CKwXd38` → `BV1b8xm6EEX7` | SideStamp 滚块涂色 | [doc](../../godot-hueroll-puzzle/docs/复刻来源与效果对照.md) | complete | — |
| T-20261126-010 | 11-26 | `godot-stylized-ocean-v2/` | B站 `b23.tv/WCH7Sow` → `BV1AE4u6KEAR` | 风格化海洋第二版 | [doc](../../godot-stylized-ocean-v2/docs/复刻来源与效果对照.md) | complete | 美术复评 **6.2/10 REJECT**，P0 未闭环 |
| T-20261126-008 | 11-26 | `godot-3d-pixel-water-fish/` | B站 `b23.tv/fnj2fKz` → `BV1CDWE6WEmf` | 3D 像素水面与鱼 | [doc](../../godot-3d-pixel-water-fish/docs/复刻来源与效果对照.md) | **partial** | T-018 修复 failed；T-019/020 queued |
| T-20261126-002 | 11-26 | `godot-sun-moon-shadows/` | B站 `b23.tv/2btzuwT` → `BV1b5yozKEbr` | 2D 日月动态影子 | [doc](../../godot-sun-moon-shadows/docs/复刻来源与效果对照.md) | complete | — |
| T-20261126-001 | 11-26 | `godot-water-shader/` | B站 `b23.tv/KYEA6ng` → `BV1SxykzhELX` | 2D 海/河/湖共用水面 Shader | [doc](../../godot-water-shader/docs/复刻来源与效果对照.md) | **partial** | T-006 QA failed；T-007 复评 queued |
| T-20261125-013 | 11-25 | `godot-sprite-normal-light/` | B站 `b23.tv/3eSeHcH` → `BV1TJsc61Ewe` | 法线贴图精灵光照 | [doc](../../godot-sprite-normal-light/docs/复刻来源与效果对照.md) | complete | — |
| T-20261125-012 | 11-25 | `godot-level-editor/` | B站 `b23.tv/SpeXw3f` → `BV1GZsN6KEaF` | LDtk 式 2D 关卡编辑器 | [doc](../../godot-level-editor/docs/复刻来源与效果对照.md) | complete | — |
| T-20261125-010 | 11-25 | `godot-hd2d/` | B站 `b23.tv/LXVeIZQ` → `BV1Auy5zzETe` | 八方旅人式 2D 光影+移轴 | [doc](../../godot-hd2d/docs/复刻来源与效果对照.md) | complete | — |
| T-20261125-009 | 11-25 | `godot-feralui-scene/` | B站 `b23.tv/towtE2d` → `BV1aCyozLErR` | feralui 治愈场景 | [doc](../../godot-feralui-scene/docs/复刻来源与效果对照.md) | complete | — |
| T-20261125-008 | 11-25 | `godot-pixel-normal-water/` | B站 `b23.tv/XKbRSNA` → `BV1ePyizHED1` | 2D 法线受光 + 水面夜景反射 | [doc](../../godot-pixel-normal-water/docs/复刻来源与效果对照.md) | complete | — |
| T-20261125-007 | 11-25 | `godot-sakura-sunlight/` | B站 `b23.tv/6AKhuqE` → `BV16Fsq6NEhg` | 2D 樱花树动态日照 | [doc](../../godot-sakura-sunlight/docs/复刻来源与效果对照.md) | complete | — |
| T-20261125-005 | 11-25 | `godot-dream-parry/` | B站 `b23.tv/PIPvgWM` → `BV1Pwnt6MEr9` | Memoria Wake 等轴类魂 | [doc](../../godot-dream-parry/docs/复刻来源与效果对照.md) | complete | — |
| T-20261125-004 | 11-25 | `godot-rain-puddles/` | B站 `b23.tv/lJa7W9c` → `BV11DyDzjE7c` | Unity 雨天积水 | [doc](../../godot-rain-puddles/docs/复刻来源与效果对照.md) | complete | — |
| T-20261124-002 / 005 | 11-24 | `godot-fog-atmosphere/` | B站 `b23.tv/hnY9Hrl` → `BV1j44t6kE2C` | 时之笛重制版雾气 | [doc](../../godot-fog-atmosphere/docs/复刻来源与效果对照.md) | complete | T-005 角色驱散为追加需求 |
| T-20261124-004 | 11-24 | `godot-ai-3d-game/` | B站 `b23.tv/ZLZFzlK` → `BV1m8eg6wE3V` | GPT-6+Hyper3D 3D 小游戏 | [doc](../../godot-ai-3d-game/docs/复刻来源与效果对照.md) | complete | Tripo 资产 T-001/002 已并入 |
| T-20261124-003 | 11-24 | `godot-bullet-hell/` | B站 `b23.tv/iCKBB0L` → `BV1B4yRzEE9x` | 10 种弹幕 + Boss 时间轴 | [doc](../../godot-bullet-hell/docs/复刻来源与效果对照.md) | complete | — |
| T-20261124-001 | 11-24 | `godot-island-defense/` | B站 `b23.tv/ErQVkD3` → `BV1GTyLzfE96` | Bad North 极简实时战术 | [doc](../../godot-island-defense/docs/复刻来源与效果对照.md) | complete | — |
| T-20261121-037 | 11-21 | `godot-magic-vfx/` | B站 `b23.tv/9gCDB4E` → `BV1v7sn6UEnu` | Godot Particles 魔法 VFX | [doc](../../godot-magic-vfx/docs/复刻来源与效果对照.md) | complete | 原教程 Le Lu YouTube `74XywaLGO5Q` |
| T-20261121-026 | 11-21 | `godot-fog-harbor/` | 头条 `is/cYC_w2DNGpQ` → video `7682994050142552100` | GPT-6 Astra 俯视角搜打撤 | [doc](../../godot-fog-harbor/docs/复刻来源与效果对照.md) | complete | — |
| T-20261121-024 / 025 | 11-21 | `godot-changan-action/` | 头条 `is/okzTCC-hX6g` → video `7698911210447634944` | Opus 5.5 长安城动作游戏 | [doc](../../godot-changan-action/docs/复刻来源与效果对照.md) | complete | 美术评审 **4.1/10**（外放 REJECT） |
| T-20261121-023 | 11-21 | `godot-pixel-vfx/` | 头条 `is/Mknvnb6nf9U` → video `7704648231703347226` | PixelFX 四类像素特效 | [doc](../../godot-pixel-vfx/docs/复刻来源与效果对照.md) | complete | PixelFX MIT |
| T-20261121-013 | 11-21 | `godot-card-tactics/` | 微信公众号 `XY3uZmsJEiZy3sZ4MS0YyA` | Duelyst 卡牌战棋（CC0） | [doc](../../godot-card-tactics/docs/复刻来源与效果对照.md) | complete | 资产 CC0；Duelyst 商标未用 |
| T-20261121-008 / 009 | 11-21 | `godot-flowfield/` | B站 `BV12bzZY2EfA` | Flow Field 群体寻路 | [doc](../../godot-flowfield/docs/复刻来源与效果对照.md) | complete | T-008 failed → 009 续跑 |
| T-20261121-006 | 11-21 | `godot-steering/` | B站 `BV1yCqfYuEh1` | Steering Behavior | [doc](../../godot-steering/docs/复刻来源与效果对照.md) | complete | — |
| T-20261121-005 | 11-21 | `godot-wfc/` | B站 `BV1Br421M7Vm` | 波函数坍缩 WFC | [doc](../../godot-wfc/docs/复刻来源与效果对照.md) | complete | — |
| T-20261120-004 / 006 | 11-20 | `godot-paper-doll/` | B站 `BV1dbxc6aEyU` | 17 槽位纸娃娃 | [doc](../../godot-paper-doll/docs/复刻来源与效果对照.md) | complete | 独立复评 **6.2/10 REJECT** |
| T-20261120-003 | 11-20 | `godot-raft-fishing/` | B站 `BV19yWi6HEEK` | 像素木筏钓鱼/扩建 | [doc](../../godot-raft-fishing/docs/复刻来源与效果对照.md) | complete | — |
| T-20261120-002 | 11-20 | `godot-pixel-ocean/` | B站 `BV1ehsm69EnT` | 水面 + 木筏效果 | [doc](../../godot-pixel-ocean/docs/复刻来源与效果对照.md) | complete | T-005 倒影/水线已修 |
| T-20261119-005 | 11-19 | `threejs-water-clouds/` | B站 `BV1BRHw6fEfW` | Water Pro 水体 + Three.js 体积云 | [doc](../../threejs-water-clouds/docs/复刻来源与效果对照.md) | complete | 净室；Gitee 仓库无 license |
| T-20261119-002 | 11-19 | `godot-slot-defense/` | 头条 `is/7cAgSDz5ulI` → video `7709649180439970355` | Slotbound / 转运军团 | [doc](../../godot-slot-defense/docs/复刻来源与效果对照.md) | complete | T-007 第 2 轮美术 |
| T-20261121-038 / 039 + T-20261125-003 | 11-22 / 11-25 | `godot-wave-defense/` | 头条 `is/Xt1ba_Px_vo` → video `7690271997971939903` | 《奔奔王国》182s 宣传片 | [doc](../../godot-wave-defense/docs/复刻来源与效果对照.md) | complete | 只复刻波次防守段 |

## 2. 覆盖统计

- 纳入项目线程：**44**（42 个有工程目录 + 2 个 missing-project）。
- 已写 `docs/复刻来源与效果对照.md`：**42**（每工程 1 份，未覆盖 README/代码）。
- 状态：`complete` **39**、`partial` **3**（camera-rain-town、3d-pixel-water-fish、water-shader）、`missing-project` **2**（occlusion-lab、chain-lightning-vfx）、`missing-source` **0**。
- 媒体自检：文档引用的截图/GIF/MP4 均在仓库中存在（相对路径逐项 `find` 核对）；无参考视频帧入库。
- 元数据完整度：所有可追溯来源均有完整 URL；视频发布时间/时长未重新抓取的字段标 `NOT RECORDED` / `partial`，未编造。

## 3. Skipped（未纳入本批次）

| 任务 / 日期 | 工程或产出 | 原因 |
| --- | --- | --- |
| T-20261121-021（11-21）程序化地图案例复刻 | `godot-proc-map/` | 来源是调研结论/案例集合，无单一外部链接，不满足“外链来源”筛选 |
| T-20261121-014/015/017（11-21）幻唐志背包 UI | `godot-inventory-ui/` | 用户直接提供参考截图，无外部 URL |
| T-20261128-001~005（11-28）修仙竖屏自动战斗 | `godot-cultivation-autobattler/` | 用户附图参考，无外部 URL；原创方向 |
| T-20261129-007~011（11-29）修仙宗门 Hub | `godot-cultivation-sect-hub/` | 用户附图参考，无外部 URL；原创方向 |
| T-20261119-006/008（11-19）齐天大圣 | `blender-wukong/`、`blender-wukong-ultimate/` | 原创方向，无外部链接 |
| T-20261121-045（11-21）Tripo 高质量工作流 | `agent-probes/tripo-qinghe/` | 3D 资产私有测试，无外部链接；鬼灭产物只在 /tmp |
| T-20261123-002（11-23）鬼灭模型接入长安城 | `/tmp/changan-tanjiro/` | 私有本地测试，不入库，无外部链接 |
| T-20261127-004/012（11-27）Blender 动捕实测/修复 | `blender-mocap-plugin-test/` | 工具/插件实测，不是“复刻效果”工程 |
| T-20261126-009/013/023（11-26）Action Forge 实测/复测/鸡舞 | `action-forge-test/` | 工具实测 + 原创动画 follow-up，不是效果复刻 |
| T-20261125-001/002（11-25）Tripo 卡丁车/汽车 | `godot-ai-3d-game/` | 无外部链接的资产 follow-up；已并入 T-20261124-004 对照文档 |
| T-20261130-*（11-30 起） | 各项目 | 超出批次 B（2026-11-19→11-29）范围，归批次 A（见 `INDEX-A.md`） |
| T-20261121-020/027/028/030/032/033/036/041、T-20261120-001、T-20261119-001/004 等 | 文档/调研 | 纯调研/拆解，无对应复刻工程；或工程未建立 |
| T-20261121-039（failed） | — | 实现失败的任务，已并入 `godot-wave-defense/` 线程记录（T-20261125-003 续跑） |

## 4. 自检

- [x] 42 份项目文档均含：来源 / 原游戏或原效果 / 我们的复刻 / 效果对照 / 许可 / 关联文档。
- [x] 媒体相对链接逐项核对存在（截图/GIF/MP4）；共 0 个失效链接。
- [x] 来源 URL 完整（b23/Toutiao 短链已解析为 BV/视频 ID；发布时间未抓取的标 `NOT RECORDED` / `partial`）。
- [x] 事实/推断/NOT ASSESSED 标注；无编造参考参数或性能数据。
- [x] 仓库无参考帧入库；各项目文档均注明参考帧只在本地（/tmp 或 gitignored）。
- [x] 未修改 README/代码/资产；仅新增项目 `docs/复刻来源与效果对照.md` 与本索引。

## 5. 维护说明

- 本索引只覆盖历史批次 B；批次 A 见 [`INDEX-A.md`](INDEX-A.md)，避免覆盖。
- 若后续补齐 `godot-occlusion-lab/`、`godot-chain-lightning-vfx/`，请新增对应项目文档并把状态改为 `complete`。
- 每个项目文档内的“差距/下一步”只引用已有记录；`NOT ASSESSED` 表示本批次未取得可信参考数据，不代表没有差异。
