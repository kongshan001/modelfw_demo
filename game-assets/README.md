# game-assets · 共享美术资产库

**与游戏项目平级的可复用资产库。** 首批收录 **13 个** 来源/许可清楚的资产（KayKit 角色、原创 Tripo 载具/道具、Foliage Forge 植被、原创探针角色、Khronos Fox），共 **39.0 MiB** payload。资产**复制不移动**：所有源项目内的副本、`.import` 与运行时引用保持不变。

> 目的：少一次重复下载/重复生成，多一条许可与来源记录。任务引用资产时用 `asset_ids`，最终随 `tools/sync_game_task.py` 同步到 `game_task`。

## 效果展示

![角色 5 个：KayKit 四职业 + 原创探针桃夭](previews/characters-contact-sheet.png)

![载具 / 道具 / 生物 / 植被 8 个](previews/props-nature-contact-sheet.png)

![KayKit Knight 360° 转台](previews/turntable-kaykit-knight.gif)

> 预览由 `tools/render_previews.py` 用 Blender 3.4.1 EEVEE Legacy 渲染（640²，24 samples，REST/Idle 姿态、正交 3/4 相机），`tools/make_preview_sheets.py` 拼版；GIF 为 384² / 24 帧 / 12 fps / 2 s。

## 首批资产（13）

| id | 类别 | 资产 | 三角面 | 许可 | used_by |
| --- | --- | --- | ---: | --- | --- |
| `kaykit-knight` | characters | KayKit Knight（41 骨 / 76 clips） | 6,952 | CC0-1.0 | godot-garden, godot-dream-parry |
| `kaykit-mage` | characters | KayKit Mage | 5,683 | CC0-1.0 | godot-dream-parry |
| `kaykit-rogue` | characters | KayKit Rogue | 6,377 | CC0-1.0 | godot-garden, godot-changan-action, godot-fog-atmosphere |
| `kaykit-rogue-hooded` | characters | KayKit Rogue (Hooded) | 6,035 | CC0-1.0 | godot-garden, godot-dream-parry |
| `taoyao` | characters | 桃夭（原创 A-pose 探针，50 骨 / 无动画） | 72,792¹ | Original (project-owned) | —（探针，未进游戏） |
| `khronos-fox` | creatures | Khronos glTF Fox（24 骨 / 3 clips） | 576 | CC0-1.0 + CC-BY-4.0² | godot-garden, godot-ai-3d-game |
| `tripo-car` | vehicles | 青岚 · 真实感跑车车体（Tripo H3.1，无轮） | 30,000 | Original Tripo output³ | godot-ai-3d-game |
| `tripo-kart` | vehicles | 青岚 · 卡丁车车体（Tripo P2 归档） | 18,857 | Original Tripo output³ | —（已被 car 取代） |
| `tripo-windmill` | props | 青岚 · 风车塔身（Tripo H3.1，无叶片） | 18,758 | Original Tripo output³ | godot-ai-3d-game |
| `foliage-tree-chunju` | nature | 春榉（Foliage Forge，LOD0 merged） | 6,432 | Original (project-owned) | —（样例） |
| `foliage-bamboo-qingyu` | nature | 青玉竹（Foliage Forge） | 4,746 | Original (project-owned) | —（样例） |
| `foliage-bush-xiuqiu` | nature | 绣球（Foliage Forge） | 6,672 | Original (project-owned) | —（样例） |
| `foliage-rock-taiyan` | nature | 苔岩（Foliage Forge） | 1,462 | Original (project-owned) | —（样例） |

¹ 含 30,222 tris 描边壳；本体 42,570 tris。探针资产，非生产级。
² 模型 PixelMannen CC0-1.0；绑定/动画 tomkranis、glTF 转换 @AsoboStudio/@scurest 为 CC-BY-4.0，**发布时必须署名**（见 `CREDITS.md`）。
³ 输入参考图均为本项目原创；Tripo 服务条款适用于生成结果。任务 id / 参数 / credits 在各资产 `source.json`，方法见 [`../docs/tripo-high-quality-workflow.md`](../docs/tripo-high-quality-workflow.md)。

`used_by` 只统计仓库内实际加载/引用的项目；`—` 表示尚未接入游戏，不代表不可用。

## 目录

```text
game-assets/
├── README.md                 # 本文件：用途 / 使用 / 许可 / 验证
├── MANIFEST.json             # 机器可读清单：id/name/category/files/sha256/bytes/license/used_by/notes
├── CREDITS.md                # 逐来源许可与署名
├── characters/               # 5：KayKit 4 + 原创探针桃夭
├── creatures/                # 1：Khronos Fox
├── props/                    # 1：Tripo 风车塔身
├── vehicles/                 # 2：Tripo 跑车 / 卡丁车
├── nature/                   # 4：Foliage Forge 树 / 竹 / 灌木 / 岩石
├── materials/INDEX.md        # 第二批：原创 shader/材质索引（只索引，不复制）
├── ui/ audio/                # 预留（当前为空）
├── previews/                 # 每个资产 1 张 640² 预览 + 2 张拼版 + 1 个 GIF
└── tools/
    ├── import_asset.py       # list / verify / import
    ├── render_previews.py    # Blender 预览渲染
    └── make_preview_sheets.py# 拼版 + GIF
```

每个资产目录只放 payload：GLB（入口）+ 可选贴图 / `source.json` / `manifest.json`。**库内不带 Godot `.import`**；目标游戏导入时自行生成。

## 使用

```bash
# 1) 看清单
python3 game-assets/tools/import_asset.py list

# 2) 校验：路径 / 大小 / sha256 / 预览 / 密钥扫描 / 50 MiB 上限
python3 game-assets/tools/import_asset.py verify

# 3) 复制到某个游戏（只复制 MANIFEST 的 payload，不生成 .import）
python3 game-assets/tools/import_asset.py import --id kaykit-knight --target ../godot-garden
python3 game-assets/tools/import_asset.py import --all --target /tmp/new-game
```

- 目标路径固定为 `<target>/assets/shared/<id>/`；已存在且哈希一致的文件跳过，不一致时默认报错，`--force` 才覆盖。
- Godot：复制后在目标项目执行 `godot --headless --path <target> --import`（或打开编辑器），让 Godot 生成 `.import`。不要把库里的路径直接写进 `.tscn`；用目标项目自己的 `res://assets/shared/<id>/...`。
- Blender：`File > Import > glTF 2.0`；预览机位可用 `tools/render_previews.py` 复现。
- three.js：`GLTFLoader` 直接加载 GLB；KayKit / Fox / Tripo 贴图均已内嵌，Tripo 另附抽取贴图便于改材质。

### 游戏内接入提示

| 资产 | 原生尺寸/朝向 | 接入注意 |
| --- | --- | --- |
| `kaykit-*` | 高约 2.2–3.0 单位，正面 +Z（Godot） | 76 条动画同名；Q 版大头身，近景俯角会挡脸；Mage 帽子更明显 |
| `khronos-fox` | 原生高约 142 单位 | 需缩放约 0.01；CC-BY 部分要署名 |
| `tripo-car` | 车头 +X；源 AABB 1.0 × 0.2749 × 0.5178 m | 游戏内缩放 3.25 × 0.95 × 1.80 m、`rotation.y=+90°`；轮组缺失是刻意设计 |
| `tripo-kart` | 源 AABB 1.0 × 0.278 × 0.675，无轮 | 归档车体；可当卡丁车/道具基座 |
| `tripo-windmill` | 塔身高 1.0 单位 | 游戏内缩放 10.7；叶片/土台需另做 |
| `foliage-*` | Y-up、米制、merged 单 Mesh 多 surface | 无贴图（材质色）；风动需 shader；LOD1/2 与 parts 版在源工程生成 |
| `taoyao` | 高 1.40 m、A-pose、50 骨 | 含描边壳，72,792 tris；无动画；探针占位 |

## 许可与禁止项

- **CC0-1.0**（可商用、可修改、可再分发、无需署名）：KayKit 4 角色、Fox 模型。CC0 只覆盖版权，不覆盖商标；不得用 KayKit/作者名义背书。
- **CC-BY-4.0**（必须署名）：Fox 的绑定/动画/glTF 转换。发布游戏、宣传物料、商店页需保留 `CREDITS.md` 中的完整署名；若项目有 credits 界面，应加入。
- **Original / Tripo**：Tripo 输出仅用于本项目及其衍生；使用前确认 Tripo 服务条款。资产内**没有** API key、会话 ID 或账号信息。
- **原创/项目自有**：桃夭、Foliage Forge 4 件。可以跨项目复用；如果二次修改，请在目标项目 credits 注明来源 `game-assets/<id>`。
- **禁止**：把 Mixamo 样例、鬼灭/其他第三方 IP 派生模型、无许可素材、付费资产、项目专用贴图加入本库；不得把本库资产作为独立素材包转售。
- 发现许可不明/来源缺失的资产，先开 issue/记录，不要先复制。

## 去重（canonical 只收一份）

| 资产 | canonical | 仓库内其他副本（保留不动） |
| --- | --- | --- |
| `kaykit-knight` | `godot-garden/assets/models/kaykit/Knight.glb` | changan-action, dream-parry |
| `kaykit-mage` | `godot-garden/assets/models/kaykit/Mage.glb` | changan-action, dream-parry |
| `kaykit-rogue` | `godot-garden/assets/models/kaykit/Rogue.glb` | changan-action, fog-atmosphere |
| `kaykit-rogue-hooded` | `godot-garden/assets/models/kaykit/Rogue_Hooded.glb` | changan-action, dream-parry |
| `khronos-fox` | `godot-garden/assets/models/fox/Fox.glb` | ai-3d-game |

所有副本 sha256 已比对一致；库内只存一份。副本位置也写进 `MANIFEST.json` 的 `copy_locations`。

## 未收录（宁缺毋滥）

| 候选 | 原因 |
| --- | --- |
| `agent-probes/blender-anime-girl/qinghe.glb` | 205,428 tris（含 101,870 描边壳）、22 骨、无动画；侧视眼白浮起；探针非生产资产 |
| `agent-probes/tripo-qinghe/.../model.glb` | 原创 Qinghe 的 Tripo 静态样片（13,828 tris，无骨骼）；渲染可见手部脱离瑕疵 |
| `godot-mixamo-demo/assets/characters/*.glb` | Mixamo 样例许可限制（不得作为独立资产再分发）；只保留在项目内做技术验证 |
| `animation-retarget-kit/assets/{source,target,samples}/*.glb` | 同上，Mixamo 样例 |
| `foliage-forge/samples/*-parts.glb` | 与 merged 同资产的拆件版；源工程保留，库内只收 merged canonical |
| `godot-*/**/kaykit/*.glb` 副本 | 去重；canonical 在 godot-garden |
| `/tmp/tripo-demon-slayer/` | 鬼灭 IP 私有测试，从未入库，禁止复用 |

## 第二批：shader / 材质（索引，不复制）

见 [`materials/INDEX.md`](materials/INDEX.md)：池底焦散、风格化海面、像素海床、水面、火焰/法阵等 7 组原创 shader。它们与具体场景/纹理/参数耦合，先列路径与源项目说明，等第二批按“可复用 + 来源清楚”逐个抽离。

## 验证记录（2026-11-29）

| 项 | 结果 |
| --- | --- |
| `import_asset.py verify` | **13 assets / 39.0 MiB payload / sha256 全通过 / 0 error** |
| 单文件上限 | 最大 `tripo-car/car.glb` **5.91 MiB**；无 >50 MiB 文件 |
| `.import` 检查 | 库内 **0** 个；Godot 导入时在目标项目生成 |
| Blender 3.4.1 复导入 | **13/13 GLB 通过**；KayKit 5,683–6,952 tris / 41 骨 / 76 clips；Fox 576 tris / 24 骨 / 3 clips；Tripo 18,758–30,000 tris；桃夭 72,792 tris / 50 骨；Foliage 1,462–6,672 tris |
| Godot 4.6 headless 导入 | 临时项目 `/tmp/ga_godot_test`：`Knight.glb` 15 MeshInstance3D / 6,952 tris / 1 AnimationPlayer；`car.glb` 1 MeshInstance3D / 30,000 tris；**0 ERROR** |
| 密钥/会话 ID | `verify` 文本扫描（GitHub/Slack/飞书 token 前缀、PRIVATE KEY、`TRIPO_API_KEY` 赋值）**0 命中** |
| 源项目 | 未移动、未删除、未改 `.import`/引用；只新增 `game-assets/` 与文档/同步脚本 |

复现命令：

```bash
python3 game-assets/tools/import_asset.py verify
/Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup \
  --python game-assets/tools/render_previews.py -- \
  --manifest game-assets/MANIFEST.json --root game-assets --all
python3 game-assets/tools/make_preview_sheets.py --manifest game-assets/MANIFEST.json --root game-assets
```

## 维护

新增资产的最小流程：

1. 确认**来源 + 许可**（原创/CC0/CC-BY/明确授权），原创参考图与 Tripo task id 写进 `source.json`；
2. 复制到 `game-assets/<category>/<id>/`（GLB + 必要贴图/provenance，不放 `.import`）；
3. 在 `MANIFEST.json` 加 id 条目（files/sha256/bytes/license/used_by/notes）——可用 `import_asset.py verify` 反查哈希；
4. 渲染 `previews/<id>.png`，必要时更新拼版/GIF；
5. `import_asset.py verify` 全绿后，跑 `tools/sync_game_task.py` 同步到 `game_task`（HEAD → 归档）。

同步说明：`tools/sync_game_task.py` 的 `INCLUDE_TOP_EXACT` 已加入 `game-assets`；归档只读 `git archive HEAD`，因此 **先提交再 sync**。最终归档：<https://github.com/kongshan001/game_task>。
