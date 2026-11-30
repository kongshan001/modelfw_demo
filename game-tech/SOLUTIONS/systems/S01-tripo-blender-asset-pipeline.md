# GT-S01 · Tripo → Blender → GLB 资产管线（含共享资产库）

- 领域：systems · 3D 资产 / 生成式管线
- 工具/版本：Tripo CLI 0.11.2（API v3，`profile=cn`）、Pillow 12.2.0、Blender 3.4.1、Godot 4.6
- 来源任务：T-20261121-045（Tripo 高质量工作流，done）；T-20261129-005（共享资产库，done）；T-20261121-002/003（汽车/风车资产）等
- 状态：**已验证**（资产库 `import_asset.py verify` 13/13；Blender/Godot 导入 0 ERROR）
- 适用：原创参考图 → 图生 3D → 清理/重拓扑/UV/绑骨/toon → GLB/VRM；需要可追溯的许可/来源/哈希。
- 不适用：需要直接生产级绑定/动画的 hero 资产（Tripo 结果需后处理）；无许可/第三方 IP 参考图。

## 1. 问题

图生 3D 的常见误区：把“生成成功”当“可进游戏”；预设当质量档位；不数三角面；不记录参考图/模型/许可；多项目重复下载/生成同一资产。需要一条**可复现、可追溯、可复用**的管线：参考图 → Tripo → 检查 → Blender → GLB → 资产库 → 目标项目。

## 2. 方案 / 公式 / 参数

### 2.1 输入参考图

- 一张图一个主体；主体占画面 **70–85%**，居中，四周留干净边距；全身不要出框。
- 纯色底（白/浅灰最好）；均匀柔光；避免硬阴影/高光（会被烘进贴图）。
- 正面或轻微 3/4、平视；角色用放松 A-pose/T-pose，手臂离开身体；避免遮挡。
- 目标 **1024×1024 以上**；API 最低 256×256、≤20 MB；不要二次压缩。
- 角色优先多视图（front/left/back/right，front 必填，同一光照/比例/姿势）。
- 预处理（Pillow）：`getbbox()` 去空白 → 等比缩放到目标高度 85% → 居中合成到 1024² 白底；不用 rembg 时原图自带 alpha 更干净。

### 2.2 模型/预设/参数

| 模型 | 定位 | 面数/价格（官方 CLI） | 适合 |
| --- | --- | --- | --- |
| **H3.1**（v3.1-20260211） | 高精度几何 | 图生 3D 20–50 credits（按贴图档）+ 附加项；最大 1.5M tri（detailed 2M） | hero/展示/打印/重拓扑起点 |
| **P2**（P2-20260801） | 默认低模可编辑 | 100–130 credits；48–50,000 tri / 48–25,000 quad | 远景 NPC/概念验证 |
| P1 | 更低成本低模 | face_limit 50–20,000 | 移动端/预算极紧 |

- **预设 ≠ 规格**：`--for game-pc` 不会自动设 `face_limit`（P2 自适应仅 5,096 tri），也不会自动开 PBR；必须显式传参。
- `texture_quality`: `fast/standard/detailed/extreme(8K)`；`pbr=true` 强制 `texture=true`，输出 base_color/metallic/roughness/normal；API 默认 PBR=true，但 CLI 默认 `pbr=false`。
- `face_limit`：游戏资产 50,000–100,000；Web/移动 10,000–50,000；省略则自适应。
- `delight`：贴图前去掉参考图光照；v3.5 贴图下显式指定版本才默认 true；平涂插画建议 `delight=false` 保留原明暗。
- `model_seed/texture_seed/image_seed` 可复现；`-n/--candidates 2` 多 seed；`tripo redo <task>` 新 seed 重跑（新付费）；失败/取消自动退款；网络失败用 `task get <id> --download` 续传。
- **GLB 不能存 quad**；`quad=true` 强制 FBX。要四边形就导出 FBX。
- 面数必须下载后自己数；face_limit 是上限不是精确值（P2 请求 5,000 可能返回 6,160 quad）。

### 2.3 实测结果（T-20261121-045，私有/一次性）

| 候选 | 参数 | 面数 | credits | 评分 | 结论 |
| --- | --- | ---: | ---: | --- | --- |
| P2 / game-pc | 125 credits | 5,096 | 125 | 5.5/10（远景 7，近景 3） | 远景 NPC/概念验证；手是连体手套、刀薄片错位、耳饰/发丝糊、脸靠贴图 |
| H3.1 / film+detailed+PBR | 60 credits | 1,971,068 | 60 | 7.3/10（展示 7.5，直接进游戏 4，重拓扑后 6.5） | 展示/评审/打印起点；GLB 66.4MB，必须重拓扑 |

- 总花费 **185 credits**（预算 250；余额 485→300）；首轮只跑 1 seed/模型，下一轮建议同输入 2 seeds。
- 真正决定质量的是**输入图与后处理**，不是 seed；平涂赛璐璐插画缺深度线索，细长部件（发梢、刀、耳饰）最易断裂/融合。
- 推荐管线：原创参考图（front/3q/back）→ 去背/裁切/正方形 1024+ → Tripo H3.1 首轮（`face_limit=50000–100000`、PBR、texture detailed、多 seed）→ 360° 检查 → Blender 重拓扑/UV/贴图/绑骨/toon → GLB/VRM。P2 用于低模探索/远景。

### 2.4 Blender 后处理与导出

- 高模先重拓扑/减面再绑定；P2 quad 更适合变形；检查肩/肘/膝权重。
- Blender 3.4.1 glTF 导出坑：`export_nla_strips=False` 才合并 active action；形态键不能 `export_apply`；`frame_start=0` 才得干净 0s 起点。
- 需要动画时参考 GT-S02；导出 GLB 保留骨架/动画，别只导动画（骨名/节点名会变）。
- 贴图/PBR：Tripo 输出 base_color/metallic/roughness/normal；Blender 里检查金属/粗糙度是否合理，必要时重连/降采样。

### 2.5 共享资产库（game-assets）

- **先查库再生成/下载**：`python3 game-assets/tools/import_asset.py list`；可复用原创/CC0/明确许可资产放 `game-assets/<category>/<id>/`。
- `MANIFEST.json`：id/name/category/files/sha256/bytes/license/used_by/source_project/notes；`CREDITS.md` 逐来源许可。
- **复制不移动**：源项目副本保留，不改 `.import`/引用；库内不带 Godot `.import`，目标项目导入时生成。
- 接入：`import_asset.py import --id <id> --target <game>` → `<game>/assets/shared/<id>/`；哈希一致跳过、不一致默认报错，`--force` 才覆盖。
- 去重：多项目副本只收 canonical 一份，`used_by`/`copy_locations` 列其他位置。
- 禁区：Mixamo 样例、第三方 IP 派生、无许可素材、项目专用贴图不入库；CC-BY 必须在目标项目 credits 保留署名。
- 首批：**13 assets / 39.0 MiB payload**；KayKit 4 角色（CC0）、Khronos Fox（CC0+CC-BY-4.0 绑定/动画）、Tripo 跑车 30,000 tri / 卡丁车 18,857 tri / 风车 18,758 tri、Foliage 4 件（1,462–6,672 tri）、原创探针桃夭 72,792 tri（prototype）。
- 验证：`import_asset.py verify` 13/13、sha256 全通过、0 error；Blender 3.4.1 复导入 13/13；Godot 4.6 headless 临时项目导入 `Knight.glb`（15 mesh / 6,952 tri / 1 AnimationPlayer）与 `car.glb`（1 mesh / 30,000 tri）0 ERROR；最大 `car.glb` 5.91 MiB，无 >50 MiB；密钥扫描 0 命中。

## 3. 参考实现

| 文件 | 作用 |
| --- | --- |
| [`docs/tripo-high-quality-workflow.md`](../../../docs/tripo-high-quality-workflow.md) | 外部调研/参数/成本/评分/后处理/复现命令 |
| [`game-assets/README.md`](../../../game-assets/README.md) | 资产库用途/使用/许可/去重/验证 |
| [`game-assets/MANIFEST.json`](../../../game-assets/MANIFEST.json) | 机器可读清单 |
| [`game-assets/CREDITS.md`](../../../game-assets/CREDITS.md) | 逐来源许可/署名 |
| [`game-assets/tools/import_asset.py`](../../../game-assets/tools/import_asset.py) | list/verify/import（sha256、无 .import） |
| [`godot-ai-3d-game/docs/TECH.md`](../../../godot-ai-3d-game/docs/TECH.md) | Tripo 跑车/风车接入与参数 |
| [`game-assets/materials/INDEX.md`](../../../game-assets/materials/INDEX.md) | 第二批 shader/材质索引（只索引不复制） |

## 4. 性能与证据【事实】

| 项 | 结果 | 来源 |
| --- | --- | --- |
| Tripo 实测成本 | P2 125 + H3.1 60 = **185 credits** | T-20261121-045 |
| P2 面数/评分 | 5,096 tri / 5.5/10 | 同上 |
| H3.1 面数/评分 | 1,971,068 tri / 7.3/10；GLB 66.4MB | 同上 |
| 资产库 | **13 assets / 39.0 MiB**；sha256 全通过；0 error | T-20261129-005 |
| 复导入 | Blender 3.4.1 13/13；Godot 4.6 导入 0 ERROR | 同上 |
| 单文件上限 | 最大 `tripo-car/car.glb` 5.91 MiB；无 >50 MiB | 同上 |
| 密钥/会话 ID | 全库扫描 0 命中 | 同上 |

- 上述 Tripo 评分是**私有/一次性测试**，参考图未入库；不能把该次参考图/衍生 GLB 当资产复用。
- 可复用的 Tripo 资产是 `game-assets` 中的原创跑车/卡丁车/风车（`source.json` 记录任务/参数/credits）。

## 5. 坑 / 限制

1. **生成成功 ≠ 可进游戏**：P2 手/刀/耳饰/脸都有问题；H3.1 66.4MB/1.97M tri 必须重拓扑。
2. **预设不是质量档位**：`game-pc` 不会自动设 face_limit/PBR；参数逐项确认。
3. **GLB 不能存 quad**：要四边形用 FBX；Godot/Unity 导入 FBX 需另验。
4. **细长部件易断/融合**：发梢、刀、耳饰；输入图和遮挡决定上限。
5. **单图会猜背面**：角色背面重要时至少加 back 视图。
6. **seed 不是质量主因**：先改输入图/姿势/遮挡，再考虑 seed。
7. **CC0 不覆盖商标**：KayKit/Fox 不得用作者名义背书；Fox 的 CC-BY 部分发布必须署名。
8. **Mixamo/第三方 IP 不入库**：只做项目内技术验证；公开/再分发前确认条款。
9. **Tripo 服务条款**：生成物仅用于本项目及衍生；使用前确认；key 只走 `TRIPO_API_KEY` env/team secret，不入库/日志/截图。
10. **资产库不带 `.import`**：目标 Godot 项目自行导入；不要把库路径直接写进 `.tscn`。

## 6. 复用 checklist

- [ ] 先查 `game-assets`，能复用就 `asset_ids` + 许可/署名，不重复生成。
- [ ] 参考图 1024+、70–85%、纯色底、A-pose、无遮挡；角色加 back 视图。
- [ ] 明确模型/预设/face_limit/PBR/texture_quality/delight/seed；dry-run 看预估 credits。
- [ ] 下载后数三角面/看 GLB 结构；不要只信请求参数。
- [ ] Blender 重拓扑/UV/材质/绑骨/toon；检查肩肘膝权重。
- [ ] 导出 GLB/VRM；形态键不 apply；`export_nla_strips=False`；`frame_start=0`。
- [ ] 入 `game-assets`：MANIFEST/sha256/预览/CREDITS/used_by；`import_asset.py verify` 全绿。
- [ ] 目标项目用 `import_asset.py import`；再让 Godot 生成 `.import`。
- [ ] 公开前扫描密钥/会话 ID/第三方 IP；CC-BY 保留署名。

## 7. 许可 / 来源

- 管线文档/Tripo 测试：本项目原创调研与私有测试；第三方角色立绘仅 `/tmp`，未入库、不复制、不分发。
- `game-assets` 资产：KayKit CC0-1.0；Khronos Fox 模型 CC0-1.0 + 绑定/动画/glTF 转换 CC-BY-4.0（发布必须署名）；Tripo 输出按服务条款；Foliage Forge/桃夭为项目自有。
- Tripo、Blender、Godot 为第三方工具/引擎，各自许可；本库不复制其源码。
- 复用管线时，在目标项目 `CREDITS.md` 注明 `game-tech/GT-S01` 与 T-20261129-005；Tripo 参数引用 T-20261121-045。
