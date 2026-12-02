# 复刻来源与效果对照索引 · 批次 A

> 范围：2026-11-30 → 2026-12-02 的任务记录（`docs/task-plans/game-demos.md` 为主，`3d-assets.md` 核对）。
> 口径：只列「来源含外部链接 + 要求复刻/复现/还原 + 有对应工程目录」的任务；按项目目录去重；follow-up 合并到根项目。
> 生成：T-20261202-004 · 2026-12-02 · 只写文档，不改代码/资产/玩法。

## 覆盖统计

- 任务记录核对的日期区间：2026-11-30 ~ 2026-12-02。
- 涉及复刻项目：**13 个**；已建 `docs/复刻来源与效果对照.md`：**13 份**；索引：**1 份**（本文件）。
- 状态：complete **12** / partial **1**（fog 随机扰动进行中）/ missing-project **0** / missing-source **0**。
- 跳过：纯原创项目 2（`godot-cultivation-sect-hub` 美术 retry 线程）、纯工具验证 1（Mesh2Motion，queued 无工程）、文档任务本身 1。

## 项目索引

| 任务 ID（含 follow-up） | 日期 | 项目 | 来源 | 原游戏 / 原效果 | 文档路径 | 状态 | 备注 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| T-20261201-012 · 014 · 015 · T-20261202-001 · 002 · 003 | 2026-12-01 ~ 12-02 | `godot-interactive-ground-fog` | B 站 BV1HJW36aEYT（RepinSky，48.15s） | Unity 2.5D 贴地交互雾 | [`godot-interactive-ground-fog/docs/复刻来源与效果对照.md`](../../godot-interactive-ground-fog/docs/复刻来源与效果对照.md) | **partial** | T-20261202-003 随机扰动 + 参考多帧分析进行中，扰动效果/多帧量化待补 |
| T-20261201-013 | 2026-12-01 | `threejs-face-illusions` | B 站 BV14j1QzpEF9（快看，19s） | 空心脸错觉 + 蒙娜丽莎效应 | [`threejs-face-illusions/docs/复刻来源与效果对照.md`](../../threejs-face-illusions/docs/复刻来源与效果对照.md) | complete | 参考流约 80%，14–18s 未解码；5° 为科普近似 |
| T-20261201-006 · 007 · 008 · 009 · 010 · 011 | 2026-12-01 | `godot-launch-replica` | B 站 BV1bNEy6pEtz（shiloku，81.64s） | 《梦境搁浅》轻度生存 + 旅店经营 | [`godot-launch-replica/docs/复刻来源与效果对照.md`](../../godot-launch-replica/docs/复刻来源与效果对照.md) | complete | 整改后复评 6.6/10，外放仍 REJECT（2 个 P0 未关） |
| T-20261201-003 | 2026-12-01 | `threejs-top20-lab` | B 站 BV1mF1ozBEeH（Web3D朋友圈，276.644s） | Top 20 合集；选中 Top 19《Glass Smoke》 | [`threejs-top20-lab/docs/复刻来源与效果对照.md`](../../threejs-top20-lab/docs/复刻来源与效果对照.md) | complete | 其余 19 条只做拆解表，未复刻 |
| T-20261130-015 | 2026-11-30 | `godot-chicken-farm-battle` | B 站 BV1btsr6aEZS（以子OvO，1302.337s） | 《全军出鸡》2D 养鸡 + 群体自动战斗 | [`godot-chicken-farm-battle/docs/复刻来源与效果对照.md`](../../godot-chicken-farm-battle/docs/复刻来源与效果对照.md) | complete | 规模从数百单位缩为 24 鸡 + ≤17 魔物 |
| T-20261130-014 · T-20261201-001 · 002 · 004 · 005 | 2026-11-30 ~ 12-01 | `godot-horde-souls` | B 站 BV1Gc1QzYESQ（以子Ovo，1931.16s） | 《烬刃交辉/余烬之刃》2.5D 割草 + 类魂 | [`godot-horde-souls/docs/复刻来源与效果对照.md`](../../godot-horde-souls/docs/复刻来源与效果对照.md) | complete | 美术 P0 后缺独立 Art Director 复评（NOT ASSESSED） |
| T-20261130-013 | 2026-11-30 | `godot-3d-tower-defense` | B 站 BV1oa1SzYEEe（1019.1s） | 《Fable5.2 制作的仅 1M 的 3D 塔防》 | [`godot-3d-tower-defense/docs/复刻来源与效果对照.md`](../../godot-3d-tower-defense/docs/复刻来源与效果对照.md) | complete | 「仅 1M」未独立核对；以零外部二进制素材复刻轻量语义 |
| T-20261130-008 | 2026-11-30 | `threejs-marble-race` | B 站 BV1AcyYzoEnu（技术探客，207s）+ marbledescent.co.uk | Marble Descent 弹珠下坡竞速 | [`threejs-marble-race/docs/复刻来源与效果对照.md`](../../threejs-marble-race/docs/复刻来源与效果对照.md) | complete | 参考站实测版本 `61C928F8BF67` |
| T-20261130-011 | 2026-11-30 | `godot-marble-race` | 同上（经父任务 T-20261130-008） | Rolling Rush（自有品牌）Godot 原生版 | [`godot-marble-race/docs/复刻来源与效果对照.md`](../../godot-marble-race/docs/复刻来源与效果对照.md) | complete | 直接来源为父任务 Three.js 版；原始来源仍为同一视频/站点 |
| T-20261130-006 | 2026-11-30 | `godot-voxel-topdown` | B 站 b23.tv/S1tand4（布兰德儿老蒋，481s） | 体素风格俯视夜营（视频右侧 demo） | [`godot-voxel-topdown/docs/复刻来源与效果对照.md`](../../godot-voxel-topdown/docs/复刻来源与效果对照.md) | complete | 参考下载包/素材未使用；布局原创 |
| T-20261130-005 | 2026-11-30 | `godot-handdrawn-town` | B 站 BV1vEy2zQE6E / b23.tv/S1tand4（布兰德儿老蒋，481s） | 手绘小镇（视频左侧 demo） | [`godot-handdrawn-town/docs/复刻来源与效果对照.md`](../../godot-handdrawn-town/docs/复刻来源与效果对照.md) | complete | 全部几何/贴图/UI 程序化原创；缺独立 QA/美术复评 |
| T-20261130-001 · 004（+ 002 复评） | 2026-11-30 | `godot-forest-stream-render` | B 站 BV1pAyWzeEHz（我胡一统YiTongHu，44s） | AI 3D 溪湾「纯模型 vs 完整渲染」 | [`godot-forest-stream-render/docs/复刻来源与效果对照.md`](../../godot-forest-stream-render/docs/复刻来源与效果对照.md) | complete | 渲染器例外 Mobile/Vulkan（GL 直射光本机失效）；复评 5.6/10 |
| T-20261130-003 | 2026-11-30 | `godot-radar-scan-afterglow` | B 站 b23.tv/R8XYNJ5（Hankz__，558s） | 《Shader 解析 03｜扫描与余辉》 | [`godot-radar-scan-afterglow/docs/复刻来源与效果对照.md`](../../godot-radar-scan-afterglow/docs/复刻来源与效果对照.md) | complete | 算法概念复刻；配色/版式/目标原创 |

## follow-up 合并说明

| 被合并任务 | 根项目 | 说明 |
| --- | --- | --- |
| T-20261201-014 / 015 | fog | 美术复评 / 整改，效果对照并入 fog 文档 |
| T-20261202-001 / 002 / 003 | fog | 动量物理 / 分层驱散 / 随机扰动（003 进行中） |
| T-20261201-007 ~ 011 | launch | 美术复评 / 整改 / 联合方案 / Tripo 提案 / 整改复评 |
| T-20261201-001 / 002 / 004 / 005 | horde | 玩法/美术对比 + P0 整改 |
| T-20261130-002 | forest | 独立美术复评（证据与结论并入 forest 文档） |

## 跳过（skipped）

| 任务 ID | 日期 | 原因 |
| --- | --- | --- |
| T-20261130-009 / 010 | 2026-11-30 | 原创「修仙宗门 Hub」美术 retry/收尾；无外部复刻来源，非复刻效果任务 |
| T-20261130-012（`3d-assets.md`） | 2026-11-30 | Mesh2Motion 工具对接验证（queued，无 `mesh2motion-test/` 工程）；纯工具验证，不硬造复刻文档 |
| T-20261202-004 | 2026-12-02 | 本批次文档整理任务本身 |
| T-20261202-005 | 2026-12-02 | 历史批次 B（2026-11-19 ~ 11-29），另建 INDEX-B |

## 自检

- [x] 13 份项目文档均含：来源 / 原游戏或原效果 / 我们的复刻 / 对照表 / 许可 / 关联文档。
- [x] 媒体相对链接逐项核对存在（截图/GIF/MP4）。
- [x] 来源 URL 完整（能解析到 BV 的写 BV；仅有短链的保留短链并标注）。
- [x] 事实/推断/NOT ASSESSED 标注；未编造参考参数或性能数据。
- [x] 仓库无参考帧入库；各项目文档均注明参考帧只在 `/tmp`。
- [x] 未修改 README/代码/资产；仅新增项目 `docs/复刻来源与效果对照.md` 与本索引。
