# CREDITS · 来源、许可与署名

本库按资产逐项记录许可；**没有**一个覆盖全库的统一许可证。使用某个资产前先看 `MANIFEST.json` 的 `license` 与本文件对应小节。资产为**复制**，源项目内的副本与许可记录仍保留。

## 1. KayKit – Character Pack: Adventurers

- 资产：`kaykit-knight`、`kaykit-mage`、`kaykit-rogue`、`kaykit-rogue-hooded`
- 作者：**Kay Lousberg（KayKit）**
- 许可：**CC0 1.0 Universal**（可商用、可修改、可再分发；无需署名）
- 来源：<https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0>
- 版本：仓库 commit `672074b73ba276876a19e8816ecdc5241817ab47`
- 文件：每个角色 1 个 GLB + 1 张 1024² 图集（贴图已内嵌 GLB；外层 PNG 为原包附带，便于覆盖/检查）
- 内容：4 个角色 + 25+ 配件 + 76 条动画；本库每个角色约 5.7–7.0k tris、41 骨。
- 署名：CC0 不强制，但本库与使用方应保留作者与来源；不得暗示 KayKit 为本项目背书。
- 原始许可记录：`godot-garden/assets/models/CREDITS.md`、`godot-garden/docs/2026-10-30-免费3D角色模型调研.md`。

## 2. Khronos glTF-Sample-Assets – Fox

- 资产：`khronos-fox`
- 模型：**PixelMannen — CC0 1.0 Universal**
- 绑定 / 动画：**tomkranis — CC-BY 4.0**
- glTF 转换：**@AsoboStudio、@scurest — CC-BY 4.0**
- 来源：<https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/Fox>
- 文件：`Fox.glb`（162,852 B）+ `Fox_0.png`；24 骨、3 clips（Walk/Run/Survey）、576 tris。
- **署名要求**：发布使用 Fox 的游戏、宣传物料、商店页必须保留以下署名（CC-BY 4.0）：
  > Fox model by PixelMannen (CC0 1.0). Rig and animation by tomkranis (CC-BY 4.0). glTF conversion by @AsoboStudio and @scurest (CC-BY 4.0). Source: Khronos glTF-Sample-Assets.
- 说明：Fox 原生高约 142 单位，游戏内通常缩放 ~0.01；见 `godot-garden/README.md`。
- 原始许可记录：`godot-ai-3d-game/CREDITS.md`、`godot-garden/assets/models/CREDITS.md`。

## 3. Tripo 图生 3D（原创参考图）

| 资产 | Tripo task id | 模型/参数 | 三角面 | credits | 源项目/任务 |
| --- | --- | --- | ---: | ---: | --- |
| `tripo-car` | `856e0f6e-f6aa-49ff-bdd5-c056c3d662ff` | v3.1-20260211 (H3.1)，face_limit=100000，detailed，PBR | 94,256 → 30,000（Blender decimate） | 40 | godot-ai-3d-game / T-20261125-002 |
| `tripo-kart` | `f7ef8737-d179-451a-b858-8ad024d14183` | P2-20260801，face_limit=18000，detailed，无 PBR | 18,857 | 120 | godot-ai-3d-game / T-20261125-001 |
| `tripo-windmill` | `cbdc4d8b-e6e1-43f9-9838-932b78f5c26d` | v3.1-20260211 (H3.1)，face_limit=20000，detailed，无 PBR | 18,758 | 40 | godot-ai-3d-game / T-20261125-001 |

- **输入为原创**：跑车输入是 `tools/blender/realistic_car_refs.py` 生成的无品牌概念车渲染；卡丁车/风车输入是项目自己的程序化模型 GPU 渲染。没有参考视频帧、真实车照片/车标、Hyper3D 或第三方游戏素材。
- **许可**：Tripo 生成输出用于本项目及其衍生；Tripo 服务条款适用。商用/再分发前自行核对当前 Tripo 条款。
- **凭证**：生成时使用已登录的 Tripo CLI `cn` profile；仓库/文档/截图/本库中**没有** API key、token、账号或会话 ID。`source.json` 只保留 task id、参数、credits、包围盒与许可说明。
- 原始记录：`godot-ai-3d-game/assets/ai/tripo/*/source.json`、`godot-ai-3d-game/CREDITS.md`、`docs/tripo-high-quality-workflow.md`。

## 4. Foliage Forge · 植被（原创）

- 资产：`foliage-tree-chunju`、`foliage-bamboo-qingyu`、`foliage-bush-xiuqiu`、`foliage-rock-taiyan`
- 来源项目：`foliage-forge/`（T-20261129-001）
- 许可：**原创 / 项目自有**。生成算法、几何、色板、预设命名（春榉/青玉竹/绣球/苔岩）、UI 与文档均为本项目原创；导出 GLB 不含第三方模型、贴图、预设或代码。
- 边界：功能参考 B 站视频 BV1Q614zfEKt 与 `koerye/foliage-mass-prototype` 的公开描述；该参考为 **Non-Commercial Software License**，本项目**没有**下载、复用或再分发其代码/资产/UI。three.js r180（MIT）只用于 Web 生成器，**不在**导出的 GLB 内。
- 说明：库内为 LOD0 merged 版本；parts 版本、LOD1/2、seed JSON 在源工程 `foliage-forge/samples/`，未复制以保持库精简。

## 5. 桃夭 / Taoyao（原创探针角色）

- 资产：`taoyao`
- 来源：`agent-probes/blender-anime-v01/`（T-20261121-029 能力探针；T-20261121-031 follow-up；眨眼能力另见 T-20261125-011）
- 许可：**原创 / 项目自有**；几何与纹理由 `tools/blender_anime` 程序化生成，无外部/付费资产。
- 规格：42,570 tris 本体 + 30,222 tris 描边壳（合计 72,792）；50 骨；A-pose；4 张 512² 内嵌贴图；**无动画 clip**。
- 状态：探针资产，非生产级。可直接用于 demo / 占位 NPC；生产前需 LOD、动画、面部/描边复核。
- 原始记录：`agent-probes/blender-anime-v01/manifest.json`（随资产复制）、`docs/agent-capabilities/blender-anime-probe.md`。

## 6. 未收录资产（仅记录）

| 路径 | 原因 |
| --- | --- |
| `agent-probes/blender-anime-girl/qinghe.glb` | 205,428 tris（含 101,870 描边壳）、22 骨、无动画；侧视眼白浮起；探针非生产资产。原件保留在项目内。 |
| `agent-probes/tripo-qinghe/tripo-out/preview-front-png-convert-a5dd4df2/model.glb` | 原创 Qinghe 的 Tripo 静态样片（13,828 tris，无骨骼）；渲染可见手部脱离瑕疵。原件保留。 |
| `godot-mixamo-demo/assets/characters/*.glb`、`animation-retarget-kit/assets/{source,target,samples}/*.glb` | Mixamo 样例许可限制（仅项目内技术验证，不得作为独立资产再分发）。 |
| `foliage-forge/samples/*-parts.glb` | 与 merged 同资产的拆件版；源工程保留。 |
| `godot-*/**/kaykit/*.glb` 副本 | 去重；canonical 在 godot-garden，其他位置见 MANIFEST `copy_locations`。 |
| `/tmp/tripo-demon-slayer/` | 鬼灭 IP 私有测试；从未入库，禁止复用。 |

## 7. 文档 / 预览图

- `README.md`、`MANIFEST.json`、`CREDITS.md`、`previews/*` 由本项目生成；预览图是上述资产的渲染，不再单独授权。
- 预览使用 Blender 3.4.1（GPL，仅作为工具，不随资产分发）；拼版/GIF 使用 Pillow（HPND）与 ffmpeg（LGPL/GPL，仅工具）。
- 联系/更正：在仓库提 issue，附资产 id 与证据；许可不明时先下架该资产，不猜测。
