# Blender → Godot 零成本 3D 资产管线 · 文章拆解 + 本机 round-trip 验证

> 任务：T-20261210-001（3d-asset，game-artist worker）· 线程：今日头条文章「零成本开发狂喜！用Blender+Godot做3D游戏，高效做资产」
> 来源：今日头条文章 7684841589188903464，作者 **伯衡君**（文末署名“行运设计师”），短链 <https://m.toutiao.com/is/aDjoaiPJxIw/>，移动 UA 抓取日期 **2026-12-10**。本文只做**转述/短引用**，不复制原文与图片。
> 本机：**Blender 3.4.1**（build 2022-12-20，Intel Mac，EEVEE Legacy）、**Godot 4.6.stable.official**（GL Compatibility / Forward Mobile）。
> 小样：原创低模 **木提灯 WoodLantern**，342 tris，1 材质 + 64×64 调色板贴图；项目 [`blender-godot-pipeline-test/`](../../blender-godot-pipeline-test/README.md)。

---

## 0. 结论先行

1. **文章方向正确，但只到“能导入”**：GLB + Godot 自动导入确实是零成本主力路径；文章没写**单位/原点/朝向、apply transforms、Y-up、导入参数、碰撞/LOD 的具体开关**，也没有验收数字。照原文做，作品能看，但进不了需要碰撞/批量摆放的游戏场景。
2. **导出前必须 apply 变换（location/rotation/scale）**。我们故意不 apply 的对照组：同一网格在 Godot 里被烘成 node TRS——视觉 AABB 从 **0.36×1.052×0.36 m 变成 0.862×1.747×0.973 m**，中心偏移 **0.620 m**，底部沉入地面 **4 cm**；用 mesh-space AABB 生成的朴素碰撞盒**打不中模型**（射线在视觉中心 MISS）。
3. **Y-up 默认值就是正确值**：Blender 3.4.1 glTF 导出 `export_yup=True` 时 Godot 里高度沿 Y（实测 1.052 m）；关掉后同一模型高度沿 Z（0.36×0.36×**1.052**），直接躺倒。不要手改这个开关。
4. **调色板贴图有两个真实坑**：① Blender 生成图写 PNG 时**二次 sRGB→线性**会把颜色压暗（实测 #B2412F → (114,13,7)，正是其 linear 值）；② **mipmap 会混相邻色块**，远看发闷——Godot 材质 Filter 设 **Nearest**（或贴图留 2px padding / 关 mipmaps）后颜色恢复。
5. **Godot 4.6 的导入默认值比文章写的多**：`meshes/generate_lods=true`（自动 LOD）、`meshes/create_shadow_meshes=true`、`meshes/ensure_tangents=true`、`gltf/embedded_image_handling=1`（**把 GLB 内嵌贴图抽成外部 PNG**）、`apply_root_scale=true / root_scale=1.0`。导入器还支持 `generate/physics`、`physics/body_type`、`physics/shape_type`（Advanced Import Settings 里按节点生成碰撞，默认关闭）。
6. **碰撞不是自动的**：本次用运行时 `mesh.create_trimesh_shape()` 验证（射线命中 y=1.052 m）；用朴素 BoxShape3D 在错误资产上验证失败。静态道具建议 Box/Convex，复杂静态用 Trimesh；导入器也可在 Advanced Import Settings 里生成。
7. **本机 GL Compatibility 下所有灯光节点不生效**（DirectionalLight/环境光/Omni 全关掉，截图 MD5 完全相同；加红盒子能改变画面，说明渲染在更新）。灯光/阴影改用 **Forward Mobile (Vulkan)** 验证（阴影清晰）。这与仓库 `game-tech` GT-R13 的“本机 GL 直射光异常，Mobile 才有真实方向光”记录一致，**换机器必须复测**。
8. **可落地建议**：用文章的工作流当“入门闭环”，补上我们的 6 条硬约束——**米制真实尺度、原点在底部中心、apply 全部变换、GLB(Y-up)、单材质小贴图、导入后跑 AABB/材质/碰撞断言**。本次 headless 校验 **23/23**、场景内校验 **11/11** 通过；LOD1 用 Decimate 0.35 从 342 → **118 tris（-65%）**，包围盒保持 1.05 m。

---

## 1. 文章拆解（今日头条 · 伯衡君）

### 1.1 文章做了什么

一篇面向新手的工作流演示：在 Godot 建项目 → 在 Blender 用圆柱 + 球/圆锥堆一个低模树 → Smart UV + 纯色材质 → 导出 GLB（勾选“包含材质”）→ Godot 自动导入 → 拖进场景调材质（未光照/单色、AO、自发光）→ 结论“glTF/GLB 是最佳互通格式”。

### 1.2 步骤表（转述 + 我们的实测补充）

| # | 文章步骤（转述） | 文章说法 | 实测 / 补充 | 吸收? |
|---|---|---|---|---|
| 1 | 新建 Godot 项目，建 `models/` 或 `assets/` 文件夹 | 结构清晰，便于维护 | 建议 `assets/props/<id>/` + 把 `docs/`、Blender 源目录加 `.gdignore`（否则 `.blend`/截图会被 Godot 扫描，`.blend` 还会报 Blender 路径错误） | ✅ |
| 2 | Blender 删默认立方体，圆柱（6–8 边）+ 球/圆锥做低模树 | 低模靠轮廓，不靠细节 | 正确；生产资产再加：**米制、真实尺寸、原点在底部中心、+Z 朝向约定**（本次提灯 0.36×1.052×0.36 m） | ✅ |
| 3 | Smart UV Project 展开 | 简单几何用自动 UV | 可用；但贴图集/调色板要注意 **padding + mipmap 串色**；程序化纹理必须烘焙成图片（文章也提到） | ✅（有前提） |
| 4 | 导出 GLB，**勾选“包含材质”** | 材质随模型走 | 材质默认就会导出（`export_materials='EXPORT'`）；真正该确认的是 **apply transforms、`export_yup=True`、`export_apply=True`、`export_image_format='AUTO'`（GLB 内嵌贴图）** | ✅（需补参数） |
| 5 | 把 GLB 放进 `models/`，Godot 自动导入 | 自动刷新，迭代快 | 属实。但 Godot 4.6 会**把内嵌贴图抽成同目录 PNG + .import**（`gltf/embedded_image_handling=1`）；项目要连这些派生文件一起保留，或让 Godot 重新抽取 | ✅ |
| 6 | 点开 GLB，调压缩/碰撞/动画导入参数 | 静态模型默认够用 | Godot 4.6 默认 `generate_lods=true`；**碰撞生成默认关闭**，`generate/physics` 在 Advanced Import Settings 按节点开启；264×264 的小调色板贴图不要开 VRAM 压缩（`compress/mode=0`） | ✅（需具体化） |
| 7 | 拖进场景，材质改“未光照/单色”，加 AO/自发光 | 低模风格更突出 | **未光照会丢掉阴影与受光**，适合纯风格化 HUD/图标，不适合要落地感的主场景。AO 建议烘焙或顶点色；自发光是逐材质，不是逐顶点 | ⚠️ 有条件 |
| 8 | 结论：glTF/GLB 最佳，自动导入简化迭代 | 对 | 同意；但文章没有验收环节。我们补：AABB/原点/朝向/材质/贴图/碰撞/截图断言 | ✅ |

### 1.3 文章没讲的 10 件事（本次补齐）

1. apply transforms（位置/旋转/缩放）与原点；2. 单位与真实尺度；3. Y-up 与 +Z 朝向；4. GLB 导出参数与内嵌贴图；5. Godot 4.6 导入参数默认值；6. 碰撞形状的生成方式与代价；7. LOD/Decimate 与自动 LOD；8. 调色板贴图的 sRGB / mipmap 坑；9. 贴图被抽取后的文件管理；10. 版本/许可与验收数字。

### 1.4 免费工具与许可（文章层面的“零成本”边界）

| 工具 | 许可 | 说明 |
|---|---|---|
| Blender 3.4.1 / 4.x | GPL（应用本身） | 免费；本机 4.2 EEVEE Next 在 Intel HD 6000 会崩，渲染用 3.4.1（`blender-hb7/README.md` 结论） |
| Godot 4.6 | MIT | 免费，GL Compatibility 可跑老 GPU；本机灯光需 Mobile（见 §4.5） |
| glTF / GLB | Khronos 开放规范 | 免费；GLB 不能存 quad（GT-S01） |
| 文章提的“Blender MCP/AI 生成素材” | 插件/服务各自许可 | “零成本”仅指 DCC+引擎；Tripo 等生成服务按 credits 计费，参考资料/输出许可要单独核对 |

---

## 2. 对照仓库已有管线（不重复造轮子）

| 能力 | 已有位置 | 本次是否复用 | 结论 |
|---|---|---|---|
| Blender headless 建模/导出 | `blender-hb7/`（3.4.1 EEVEE Legacy；4.2 崩溃记录） | ✅ 同一可执行文件与版本策略 | 继续用 3.4.1 做本机渲染/导出 |
| GLB 导出坑（NLA/形态键/frame_start） | `game-tech` GT-S01 §2.4 | ✅ 静态道具不涉及动画；沿用 `export_apply`、`export_yup` 认知 | 动画资产另按 GT-S01/GT-S02 |
| 朝向/尺度事故 | GT-S02 `glb_yaw_fix.py`（走路 hips yaw 178°）；`game-assets` 记录跑车 1.0→3.25×、风车 ×10.7、KayKit 正面 +Z | ✅ 本次把“原点/朝向/尺度”写成断言 | 资产入库前先量 AABB |
| 共享资产库/许可/哈希 | `game-assets/MANIFEST.json`、`import_asset.py` | ❌ 本次是管线探针，不是生产资产，不入库 | 若转生产：补 `source.json`、sha256、预览、CREDITS 后入库 |
| LOD/减面 | GT-S03 Foliage Forge（6432→2308 tris） | ✅ 沿用 Decimate 思路 | 本次 342→118 tris；Godot 另有自动 LOD |
| 渲染器限制 | GT-R13（Forward Mobile 才有真实方向光） | ✅ 本次扩展到“GL 下所有灯光节点无效”的本机实测 | 视觉验收按渲染器分开写 |
| Godot 导入校验 | GT-S01 资产库 Godot 4.6 导入 0 ERROR | ✅ 本次增加 AABB/材质/碰撞断言 | 可回灌给 `import_asset.py verify` 作为增强项【建议】 |

**本次新增、值得沉淀的**：Godot 4.6 导入参数清单（§3.4）、调色板贴图 sRGB/mipmap 两个坑（§4.3/§4.4）、未 apply 变换的量化差异（§4.1）、GL/Mobile 灯光分离证据（§4.5）、可复现的验证脚本（`tools/verify_import.gd`）。

---

## 3. 小样 round-trip（原创 木提灯）

### 3.1 资产规格（全部原创，无第三方模型/贴图）

| 项 | 值 |
|---|---|
| 名称/来源 | WoodLantern · 原创程序化构建（`blender/build_lantern.py`，T-20261210-001） |
| 几何 | LOD0 **342 tris / 688 verts**；LOD1 **118 tris / 270 verts**（Decimate ratio 0.35） |
| 包围盒 | 0.36 × 1.052 × 0.36 m（宽×高×深），原点在**底部中心** |
| 材质 | 1 个 `StandardMaterial3D`（glTF `LanternPalette`），1 surface |
| 贴图 | 64×64 调色板 PNG，**内嵌进 GLB**（`image/png`），6 个平涂色块 |
| 元数据 | GLB node extras：`asset_id` / `license` / `units` |
| 朝向 | Blender 正面 -Y → glTF/Godot +Z（glTF 规定 +Z forward；Godot 场景相机常用 -Z，需要时在场景里转 yaw） |
| 文件 | `lantern_correct.glb` 25,940 B；`lantern_lod1.glb` 11,224 B；错误对照 26,152 B |

### 3.2 Blender 3.4.1 导出设置（实际执行值）

| 参数 | 值 | 说明 |
|---|---|---|
| `export_format` | `GLB` | 单文件、贴图内嵌 |
| `use_selection` | `True` | 只选目标物体，避免把相机/灯/地面带进 GLB |
| `export_apply` | `True` | 应用修改器（LOD1 的 Decimate 就靠它） |
| `export_yup` | `True` | **保持默认**；关掉会躺倒（§4.2） |
| `export_materials` | `EXPORT` | 材质随模型 |
| `export_image_format` | `AUTO` | GLB 内嵌 PNG |
| `export_texcoords` / `export_normals` | `True` | 平涂色块 UV + 外向法线 |
| `export_animations/cameras/lights` | `False` | 静态道具 |
| `export_extras` | `True` | 资产元数据随 GLB |
| 变换 | 导出前 `origin_set(ORIGIN_CURSOR)` + `transform_apply(location, rotation, scale)` | 节点 TRS = 单位矩阵 |

GLB 二进制实测：根节点 `WoodLantern` translation `(0,0,0)`、rotation `(0,0,0,1)`、scale `(1,1,1)`；POSITION min/max = `(-0.18, 0, -0.18)` / `(0.18, 1.052, 0.18)`；`Khronos glTF Blender I/O v3.4.50`。

### 3.3 Godot 4.6 导入（实际 `.import` 参数，节选）

```ini
importer="scene"
nodes/root_type=""          ; 默认 Node3D 根
nodes/apply_root_scale=true
nodes/root_scale=1.0
meshes/ensure_tangents=true
meshes/generate_lods=true   ; 默认自动 LOD
meshes/create_shadow_meshes=true
materials/extract=0         ; 材质留在场景内
gltf/embedded_image_handling=1  ; 内嵌贴图 -> 抽成同目录 PNG
gltf/naming_version=2
_subresources={}            ; 默认无按节点覆盖（碰撞生成需手工开）
```

导入器二进制中确认存在 `generate/physics`、`physics/body_type`、`physics/shape_type`：**碰撞可在 Advanced Import Settings 里按节点生成，默认关闭**。本次验收用运行时生成（trimesh / box），避免依赖手工导入对话框。

### 3.4 验证结果（headless + 真实 GPU）

`godot --headless --path . -s tools/verify_import.gd` → **23 checks / 0 failures**：

| 检查 | 结果 |
|---|---|
| 高度/底面 | mesh AABB **1.052 m** 高、0.36 m 见方；世界 AABB `min.y=0.0000`（原点在底） |
| 节点变换 | scale `(1,1,1)`、rotation 单位四元数（transform 已 apply） |
| Blender JSON ↔ Godot | 高度 1.0520 vs 1.0520（<0.01 m 误差）；tri 342 vs 342 |
| 材质/贴图 | `LanternPalette`，albedo_texture **64×64**（内嵌 → 抽取导入） |
| LOD1 | 118 tris、高度 1.050 m（包围盒保持） |
| 错误对照 | 导入 scale=(1.6,1.6,1.6)；AABB Δ中心 **0.620 m**、Δ尺寸 **(0.502, 0.695, 0.613)** |
| Z-up 对照 | AABB (0.36, 0.36, **1.052**)，高度落在 Z |
| 碰撞 | 正确资产 trimesh 射线命中 **y=1.052**；错误资产朴素盒在视觉中心 **MISS**（在盒中心 HIT，证明盒与环境错位） |

场景内校验 `LANTERN_SCENE_READY checks=11 failures=0`；`godot-3d-essentials` 的 `check_3d_scene.gd` 结构检查：**0 problems（current camera: Camera，visible lights: 2，ambient: true）**；截图 **1280×720**（GL）/ Mobile 灯光图同尺寸；GIF 4.0 s / 96 帧 / 3.7 MB，MP4 1280×720 / 4.0 s / 1.1 MB。

证据（相对项目）：
- GL：`docs/shots/01_overview_gl.png`、`02_correct_closeup_gl.png`、`03_collision_debug_gl.png`
- Mobile 灯光：`docs/shots/04_overview_mobile_lighting.png`、`05_closeup_mobile_lighting.png`
- Blender 侧：`blender/preview_lantern.png`；转台：`docs/lantern_orbit.gif` / `docs/lantern_orbit.mp4`
- 机器可读：`blender/export_report.json`、`docs/verify_report.txt`（脚本自动生成）

![Blender 预览](../../blender-godot-pipeline-test/blender/preview_lantern.png)

![Godot Mobile 灯光/阴影](../../blender-godot-pipeline-test/docs/shots/04_overview_mobile_lighting.png)

![Godot GL 导入 + 校验 HUD](../../blender-godot-pipeline-test/docs/shots/01_overview_gl.png)

---

## 4. 对照实验：正确 vs 常见错误

### 4.1 未 apply 变换（scale 1.6 / rot 25° / loc 偏移）

- 导出：`lantern_wrong.glb`，物体 TRS 故意留在节点上（scale=(1.6,1.6,1.6)、X 8°+Z 25°、Blender loc (-0.5, 0.4, 0) → glTF translation (-0.5, 0, -0.4)）。
- Godot 导入：mesh 节点 scale=(1.6,1.6,1.6)，世界 AABB **0.862×1.747×0.973 m**，`min.y=-0.040`（沉入地面 4 cm）。
- 与“按网格 AABB 直接摆盒”的朴素碰撞对比：**Δ中心 0.620 m、Δ尺寸 (0.502, 0.695, 0.613)**；射线在视觉中心打空。
- 结论：**节点变换会被烘进 GLB 层级，视觉、包围盒、碰撞、地面吸附、批处理全部错位**。导出前 Ctrl+A apply 或脚本 `transform_apply`。

### 4.2 Y-up 开关（`export_yup=False`）

`lantern_zup.glb` 的 AABB 是 `0.36 × 0.36 × 1.052`（高度在 Z），Godot 里模型躺倒。**保持默认 `export_yup=True`**，不要在导出器里“为了和 Blender 一致”关掉。

### 4.3 调色板贴图 + mipmap（颜色发闷）

同一资产首次截图纸面发橄榄色、木头发蓝黑。原因：64×64 贴图里 6 个色块相邻，默认 mipmap 在远处把 **metal/accent/wood** 混进纸面色块。修法（本次已改）：
```gdscript
(mat as BaseMaterial3D).texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
```
或生产上给每个色块留 2 px padding、把调色板做成独立小图/每材质一张。修后纸面 #F2E2BF、红漆 #B2412F 正确显示（见 §3.4 截图）。

### 4.4 Blender 生成图写 PNG 的 sRGB 二次转换

脚本生成的 float 图像，若先把 sRGB 转 linear 再赋给 `img.pixels`，Blender 会把这些线性值**原样写入 PNG**：实测 #B2412F 变成 (114,13,7)（正是线性值），整体压暗。修复：**直接写 sRGB 字节值**（本次 `build_lantern.py` 已改），保存后逐色块采样校验 = 设计 hex。这个坑对所有“程序化生成调色板/渐变贴图再导出 GLB”的流程都成立。

### 4.5 GL Compatibility vs Forward Mobile 灯光（本机）

用 `tools/diag_gl_lighting.gd` 复现：GL 渲染下 **关太阳 / 环境光 0 / Omni ×10 三张截图 MD5 完全相同**；插入一个红色立方体画面立即变化（证明渲染在更新）。Forward Mobile(Vulkan) 同场景下太阳、阴影、材质受光全部正常（`04/05` 截图）。
- 结论：**本机 Intel Mac 的 GL Compatibility 灯光路径不可用**，与 GT-R13 记录一致；GL 只用于验证导入/材质/碰撞/单位，灯光/阴影验收走 Mobile，并在验收报告里写渲染器。换硬件必须复测。
- 影响：如果目标平台是 Web/低端 GL，需要在目标机重新验证灯光；必要时用烘焙光照/AO + 未光照材质（文章的建议在“无灯可用”时才成立）。

### 4.6 其他对照（文章未提但常见）

| 错误 | 现象 | 修法 |
|---|---|---|
| 原点在几何中心 | 摆到地面要补 +高/2，批量放置全悬空 | `origin_set(ORIGIN_CURSOR)` 到脚底/底部中心 |
| GLB 里带相机/灯/地面 | Godot 导入多出无关节点、灯光二次曝光 | `use_selection=True` |
| 把 `.blend`/截图放进 Godot 项目目录 | 编辑器扫描报错（`.blend` 需要 Blender 路径） | `blender/`、`docs/` 加 `.gdignore` |
| 复杂模型硬套 Smart UV | 接缝乱、贴图拉伸、光照错 | 手工 UV/UDIM；低模道具可保留 |
| 全提亮“未光照” | 没有阴影与体积感 | 主场景保留受光材质 + 方向光/环境光（目标机可用时） |

---

## 5. 推荐设置（可直接抄）

### 5.1 Blender 侧 checklist

- [ ] 单位 **Metric / scale 1.0**；1 Blender unit = 1 m；道具按真实尺寸（门 2.0 m、灯 1.0 m、箱 0.5 m）。
- [ ] 原点在**底部中心**（站立道具）或铰链/挂点（门/吊灯）；一根轴对齐世界轴。
- [ ] 应用所有变换：`transform_apply(location=True, rotation=True, scale=True)`；物体 scale=1、旋转=0。
- [ ] 法线外向、平涂/自动平滑按风格统一；封闭网格在材质里开 **Backface Culling**（glTF `doubleSided=false`，省 overdraw；本次默认 doubleSided=true，建议生产开启）。
- [ ] 1 个材质、尽量 1 张 ≤256 的调色板/小图集；色块间留 2 px padding；生成图用**原始 sRGB 值**写 PNG。
- [ ] 程序化节点不能进 glTF：先烘焙（文章也提到）；AO/渐变同理。
- [ ] 导出：**GLB + `export_yup=True` + `export_apply=True` + `export_materials='EXPORT'` + `use_selection=True`**；静态道具关动画/相机/灯；`export_extras=True` 写资产元数据。
- [ ] LOD：道具 Decimate 0.3–0.4 + `export_apply`；复杂角色按 GT-S01 重拓扑，不要只靠 Decimate。
- [ ] 导出后跑一遍 `tools/verify_import.gd` 同类断言（AABB/原点/三角面/材质/贴图）。

### 5.2 Godot 4.6 导入 / 使用 checklist

- [ ] 先 `godot --headless --path . --import` 生成导入；提交 `.glb + .import + 抽取出的 PNG/`.import`（或让 Godot 重新抽取）。
- [ ] 默认 `nodes/root_type`=Node3D、`apply_root_scale=true`、`root_scale=1.0`；如果美术资产来自 cm 单位，才改 root_scale。
- [ ] 静态道具：`meshes/generate_lods=true`（默认）即可；hero 资产另做手工 LOD 并用 `GeometryInstance3D.visibility_range_*` 或项目 LOD 策略。
- [ ] 碰撞：Advanced Import Settings → 选中 mesh → **Generate > Physics**（`generate/physics`、`physics/body_type`、`physics/shape_type`）；或运行时 `mesh.create_trimesh_shape()`（静态精确）/`BoxShape3D`（便宜）；非均匀缩放会扭曲碰撞与光照。
- [ ] 调色板贴图：材质 `texture_filter = Nearest`（或贴图关闭 mipmaps），否则色块互相渗色。
- [ ] 小贴图关 VRAM 压缩（`compress/mode=0`，64×64 压缩收益为负）；UI/符号贴图同理。
- [ ] 灯光/阴影：**先确认目标渲染器**；本机 GL 无效 → 用 Mobile 验证（GT-R13）。Web/GL 目标建议烘焙光照/顶点 AO。
- [ ] 验收：目标分辨率截图（本 1280×720）＋ AABB/原点/材质/贴图/碰撞断言＋0 console ERROR。

### 5.3 文件/性能预算（本次实测）

| 项 | 值 |
|---|---|
| LOD0 / LOD1 | 342 tris / 118 tris（-65%） |
| GLB | 25.9 KB（含 64×64 内嵌贴图）/ LOD1 11.2 KB |
| 材质/surface | 1 / 1（每盏 1 次绘制） |
| 贴图 | 64×64 PNG，≈16 KB 解码前；GLB 内嵌后文件 +约 300 B |
| 导入耗时 | 4 个 GLB 首次导入 <数秒（headless 冷启动约 5 s 级） |
| 校验 | 23 headless + 11 场景断言；截图 1280×720；GIF 3.7 MB |

> 对 3D 场景的预算建议：同屏 100–300 个此类道具用 MultiMesh/合批；单材质小贴图比多材质更利于批处理（与 Swarmforge/Legionfall 的 dc 教训一致，见 `game-tech` GT-G01/GT-G02）。

---

## 6. 坑清单（文章 + 实测 + 仓库）

1. **apply transforms 是硬门槛**；不是“建议”。未 apply → 视觉/碰撞/包围盒全错（0.62 m 偏移实测）。
2. **Y-up 默认开**；`export_yup=False` 会躺倒。
3. **原点在底部中心**；几何中心原点会让批量摆放悬空。
4. **调色板/mipmap 串色**；Filter=Nearest 或 padding。
5. **生成图 sRGB 二次转换**；写 PNG 前验证像素（本次用 PIL 采样）。
6. **Godot 抽取内嵌贴图**（`embedded_image_handling=1`）：不要只拷 `.glb` 而丢掉 `.png/.import`（重新导入可再抽，但提交时保持完整）。
7. **碰撞默认不生成**；`generate/physics` 在 Advanced Import Settings，或运行时造 shape；trimesh 便宜不了，静态合批前先用 Box/Convex。
8. **LOD 默认自动生成**（`generate_lods=true`），但自动 LOD 不等于高质量；手工 Decimate/重拓扑按资产等级选用。
9. **GLB 没有 quad**（GT-S01）：要四边形用 FBX；低模三角面在游戏里是常态。
10. **`export_apply` 与形态键冲突**（GT-S01）：有 blend shape 的角色不要开 apply，或先分离。
11. **动画导出**：`export_nla_strips=False` 才合并 active action；`frame_start=0` 得干净起点（GT-S01）；静态道具可忽略。
12. **朝向**：glTF +Z forward；Godot 相机/角色常按 -Z，场景里显式设 yaw（GT-S02 的 178° yaw 事故）。
13. **本机 GL 灯光失效**：不要用 GL 截图宣称“有阴影”；按渲染器分开验收（GT-R13）。
14. **`.blend`/截图进 Godot 目录**：加 `.gdignore`，否则导入扫描报错/拖慢。
15. **“零成本”边界**：DCC/引擎免费；生成式服务/插件/素材另计许可与费用；CC0 不含商标。
16. **文章缺少验收**：没有 AABB/原点/材质/碰撞/目标尺寸证据；按本清单补。

---

## 7. 许可 / 版本 / 来源

- **小样资产**：WoodLantern 由 `blender/build_lantern.py` 程序化原创，归本项目所有（`CREDITS.md` 记录 T-20261210-001）。
- **工具**：Blender 3.4.1（GPL）、Godot 4.6（MIT），均免费；glTF 2.0 规范开放。字体使用 Godot 默认主题字体，未额外分发字体文件。
- **文章**：伯衡君《零成本开发狂喜！用Blender+Godot做3D游戏，高效做资产》，今日头条 7684841589188903464（<https://m.toutiao.com/is/aDjoaiPJxIw/>，访问 2026-12-10）。本文只做转述与短引用，不复制原文/图片；文章观点与我们的实测差异已标注，不构成对作者原文的替代。
- **无第三方模型/贴图/参考帧入库**；所有截图来自本机真实 GPU 运行。
- **版本提醒**：Blender 4.2 EEVEE Next 在 Intel HD 6000 崩溃（`blender-hb7`），本机渲染用 3.4.1；Godot 4.6 才有本记录中的导入参数（更早版本参数名可能不同）。

---

## 8. 复现命令

```bash
# 0) 项目根目录
cd /Users/ks_128/Documents/modelfw_demo

# 1) 重建原创资产 + 4 个 GLB + 预览（Blender 3.4.1）
/Applications/Blender.app/Contents/MacOS/Blender -b \
  -P blender-godot-pipeline-test/blender/build_lantern.py

# 2) Godot 导入 + headless 断言（23 checks）+ GL 截图 + Mobile 灯光/转台 + MP4/GIF
bash blender-godot-pipeline-test/tools/build_media.sh

# 3) 单独跑导入断言
godot --headless --path blender-godot-pipeline-test -s tools/verify_import.gd

# 4) 复现本机 GL 灯光失效（输出 /tmp/diag_gl_*.png，比较 md5）
godot --path blender-godot-pipeline-test -s tools/diag_gl_lighting.gd
md5 /tmp/diag_gl_*.png

# 5) 查看场景
godot --path blender-godot-pipeline-test
```

---

## 9. 未验证 / handoff

- **未做**：导入器 Advanced Import Settings 的 `generate/physics` 手工路径（只在 4.6 二进制确认选项存在；运行时 trimesh/box 已验收）；自动 LOD 的实际切换距离（用了 `generate_lods=true` 默认值，未做远近对比）；其他 GPU/平台 GL 灯光复测。
- **交接 QA（game-qa-lead）**：按 §3.4 跑 23+11 断言、检查 5 张 720p 截图、GIF/MP4 时长与尺寸、0 console ERROR；注意 GL/Mobile 渲染器标注。
- **交接工程（game-engineer）**：若要把本管线接入 `game-assets`/`import_asset.py`：增加 AABB/原点/材质断言；碰撞生成策略（Box vs Trimesh）与目标平台灯光验证。
- **交接美术总监（game-art-director）**：这是管线探针资产，非 hero 资产；若要转生产资产，需补风格评审与更高精度贴图/LOD 策略。
- **建议沉淀（下一任务）**：把 §3.3/§5.2 的导入参数与 §4.3/§4.4 两个贴图坑抽成 `game-tech` 新条目（GT-S04?），并在 `game-assets/import_asset.py verify` 增加 AABB/原点检查。本任务 `commit_paths` 不含 `game-tech/`，故未改。
