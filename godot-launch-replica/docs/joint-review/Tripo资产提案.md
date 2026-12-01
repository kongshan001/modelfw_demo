# Tripo 资产提案 · 灯湾旅店（只提案，不生成）

> 任务：`T-20261201-010`（Game Artist）· 线程 `T-20261201-006`（灯湾旅店）· follow-up
> 输入：T-008 整改结果、T-009《技术×美术差异与优化方案》§5.2/§5.3/§4.4、T-011《整改后独立美术复评》§7、T-007《美术复评 / 美术整改 brief》§3、`TECH.md` §11–12、`CREDITS.md`、`game-assets/MANIFEST.json`、`game-tech/SOLUTIONS/systems/S01-tripo-blender-asset-pipeline.md`（GT-S01）
> 状态：**PROPOSAL ONLY — AWAITING USER APPROVAL**
> 成本：**0 API 调用、0 credits、0 生成模型**。只做了本地 dry-run（`key=unset`、`will_submit=false`）与原创概念图绘制。
> Active skills：`gamedev-router` → `create-game-assets` + `game-docs`

---

## 0. 结论先行

1. **Tripo 只批 2–3 件有机 hero 道具。第一批建议只做 2 件：T1 香草烤鱼、T2 面包/挞/奶酪展示组。** 可选第 3 件 T3 鸡蛋篮；T4 干香草束默认不做（细叶易糊）。
2. **旅店老板 3.5–4 头身角色：不投 Tripo，走 Blender（J2）。** 理由是绑定/动画/剪影控制，不是风格。Tripo 输出无可用绑定，须重拓扑 + 绑 KayKit 41 骨 + 权重 + 复用 76 条动画；成本高于 Blender 直接重建，且无法保证 104–112px 下的三特征剪影。
3. **特殊客人、动物、建筑 hero 构件、UI、植被都不投 Tripo。** 客人保留 KayKit + 原创身份道具；动物（狐狸已有 CC0；鸡/猫）如要动走 Blender/CC0；旅店构件继续 `InnMesh` + trim 图集（T-008 已 31.7% 屏宽、1∶2.09）；UI 已经是 24 图标 2D 图集。
4. **预算上限 150–250 credits（与 T-009 一致）；推荐 180 credits** = T1 60 + T2 60 + 1 次重跑 60。若批 T3 则 240。**不批 P2**：GT-S01 实测 P2 125 credits/件且细节差，H3.1 60 credits/件更好更便宜。
5. **交付**：本文件 + 4 张原创三视图概念表 + 2 张 1024² Tripo 输入草案 + 联系表；全部项目自有，`docs/joint-review/tripo/`；已回写 `CREDITS.md` / `TECH.md` / `docs/迭代记录.md`。
6. **批准前不提交任务、不使用/不记录 `TRIPO_API_KEY` 的值、不产生费用。** 批准项与预算见 §9。

![候选联系表](tripo/contact_sheet.png)

---

## 1. 为什么是这 2–3 件：与 T-009 的结论对齐

T-009 §5.2 已把 Tripo 的适用面压到“2–3 件有机 hero 道具（最多 4 件）”，并明确**不适合**角色/建筑/UI/植被；T-011 §7.1 再次说明“T-010 Tripo 提案不能替代角色（brief 明确 Tripo 不进 hero/角色/UI）”。本提案不扩大这个范围，只把它落到**具体件、具体图、具体参数、具体 credits**。

当前痛点（T-008 / T-011 证据）：

| 位置 | 现状 | 问题（25% 缩略） |
| --- | --- | --- |
| 食物展示台 ×2 | `deco.gd::food_table` 的鱼干是 6 边圆柱（`add_cyl(..., 6, 7)`，r 0.035 / h 0.3），面包/挞/奶酪是盒+圆柱 | 8–20px 下只剩色块；“生活痕迹”簇不够 hero |
| 晾鱼架 | `fish_rack` 用 6 边圆柱 + 5 边圆锥 | 像蓝色小棍，不像鱼 |
| 鸡舍旁 | 只有蛋的交互，没有篮/生活道具 | 缺少“收蛋”叙事件（可选） |
| 晾晒架 | `herb_string` 3 个圆锥 ×2 | 剪影可读，但薄叶/细梗正是 Tripo 弱项（可选/默认不做） |

Tripo 的价值只在“**有机形状 + hero 近景可读 + 程序化很难快速搭出来**”这一格；其余格继续用 InnMesh/Blender/现成 CC0。

---

## 2. 候选评估矩阵（含“不值得 Tripo”的项）

| # | 候选 | 游戏价值 | Tripo 适配 | 建议路线 | 优先级 | 理由（数字/约束） |
| --- | --- | --- | --- | --- | --- | --- |
| A | **旅店老板**（3.5–4 头身、1.5m、草帽/围裙/弓） | 最高（角色维度 15% 权重，T-011 仍 6.0） | **不适合** | **Blender 重建 + 绑 KayKit Rogue 41 骨 + 76 动画**（J2） | P0（美术路线）/ **非 Tripo** | Tripo H3.1 实测 1.97M tris、373 岛、75k 非流形边、无可用绑定；重定向/权重成本 > 重建；104–112px 三特征剪影不可控 |
| B | **特殊客人**（新 body plan） | 中（现有 3 客人已可辨） | 不适合 | KayKit 3 客人 + 原创身份道具（已做）；真要新体型 → Blender | P2 / 非 Tripo | 需同一骨架/坐姿过渡；T-011 只要求客人身份道具外扩 ≥8px，程序化即可 |
| C | **动物**（鸡/猫/海鸥） | 低–中（鸡舍有蛋，无活物） | 有限：静态可试，动画不行 | 如要动 → Blender/CC0；如只要静态摆件 → 可列下批 Tripo | P3 / 本批不做 | 狐狸已有 `khronos-fox`（CC0+CC-BY）；活物需骨骼/步态；Tripo 静态输出不能直接动 |
| D | **建筑 hero 构件**（檐口/招牌/烟囱/门楼） | 中（旅店已 31.7% 屏宽） | **不适合** | `InnMesh` 程序化 + 1024² trim 图集（T-008 已完成） | 不做 | 硬表面、精确米制、UV 必须复用现有图集；Tripo 的 UV/材质进 Godot 要重做，dc/批次风险 > 收益 |
| E | **复杂有机道具**（鱼/展示组/蛋篮/香草束） | 高（近景 hero、25% 可读） | **适合** | **Tripo H3.1 → Blender 清理 → GLB** | **P1（本提案）** | 有机曲线；程序化盒子/圆柱已到上限；每件 ≤3k tris、1 材质、dc +≤2，预算允许（T-009 §4.4） |
| F | **UI 图标 / 面板** | 高（已达标） | 不适用 | 2D 图集（24 图标已做） | 不做 | Tripo 是 3D 图生 3D；UI 已有 1024² 图集与 9-slice |
| G | **植被/岩石** | 中（已达标） | 不适合 | Foliage Forge 项目自有资产 | 不做 | 1,462–6,672 tris、多材质；Tripo 会增加面数/材质且风格漂移 |
| H | **小交互道具**（箭矢/盘子/托盘/菜单牌） | 中 | 不值得 | 程序化（已做） | 不做 | <1k tris、需要精确碰撞/挂点，程序化更可控 |

**一句话**：Tripo 的预算只花在 E；A/B/C/D/F/G/H 的正确答案是“不用 Tripo”，其中 A 是本项目最该做但应由 Blender 承担的角色 L 包。

---

## 3. Tripo 候选清单（按优先级）

| ID | 资产 | 用途/位置 | 目标尺寸 | 目标面数 | 输入图 | 预估 credits | 优先级 | 默认 |
| --- | --- | --- | --- | ---: | --- | ---: | --- | --- |
| **T1** | 香草烤鱼（整鱼，含烤痕/香草） | 展示台 hero、晾鱼架近景 | 0.46 × 0.14 × 0.18 m（长×高×宽） | **≤3k tris** | `tripo_input_01_grilled_fish.png`（3/4 侧，鱼本体） | 60 | **P0（第一批）** | **做** |
| **T2** | 面包/挞/奶酪展示组（单板） | 食物展示台 ×2 | 板 0.55 × 0.30 m，整体高 0.18 m | **≤3k tris** | `tripo_input_02_display_set.png`（3/4，板+三件相连） | 60 | **P0（第一批）** | **做** |
| **T3** | 鸡蛋篮（草编篮 + 6 蛋） | 鸡舍旁 / 展示台 | 0.26 m 直径 × 0.30 m 高 | ≤2k tris | 由 `concept_04_egg_basket.png` 裁 3/4 视图 | 60 | P1（可选第 3 件） | 批则做 |
| **T4** | 干香草束（晾晒架） | 晾晒架 | 0.34 m 高 | ≤1.5k tris | 由 `concept_03_herb_bundle.png` 裁正视图 | 60 | P2（默认不做） | **跳过** |

> 4 张概念表均为**原创**：FRONT / SIDE / BACK 三视图 + 色板 + 尺寸；不是参考游戏素材，也没有参考帧入图。生成脚本 `docs/joint-review/tripo/gen_tripo_concepts.py`（PIL，项目自有）。

### T1 · 香草烤鱼

![T1 香草烤鱼三视图](tripo/concept_01_grilled_fish.png)

- **为什么值得**：鱼是本作“射鱼→烹饪→上菜”链条的核心意象；当前展示台/晾鱼架上的鱼是 6 边圆柱，25% 下不可辨。整鱼是有机曲线，程序化拼接难做出腹线/鳍/烤痕。
- **输入**：`tripo_input_01_grilled_fish.png`（1024²、白底、鱼占宽约 80%）。**鱼本体单独生成**；木盘继续由 `InnMesh` 程序化生成（硬表面不进 Tripo）。
- **目标**：0.46m 长、≤3k tris、1 材质、无骨骼；原点在鱼腹底部中心，+Z 朝鱼头方向（Godot 前向 +Z 约定沿用项目），Y 向上。
- **Tripo**：`tripo-v3.1`（H3.1）· `face_limit=50000` · 60 credits · 生成 2–5 min + Blender 后处理 0.5–1.5 人日；无绑定。
- **Blender 后处理**：重拓扑到 ≤3k tris；UV 展开到现有 1024² trim 图集的“金属/食物”格或独立 256–512 食物格；手绘 4 色平涂（鱼背 `#8fb7c4` / 腹 `#d7e6e4` / 鳍 `#6f96a8` / 烤痕 `#7a4a2c`）；删内部面、单材质、法线朝外。**不绑骨**。
- **验收**：25% 缩略下鱼形可辨；与当前 `deco.gd` 色板一致；dc +≤2、prims +≤3k、P95 +≤1ms；平放不穿桌面、贴片影同向。

### T2 · 面包/挞/奶酪展示组

![T2 展示组三视图](tripo/concept_02_food_display_set.png)

- **为什么值得**：展示台是庭院里的“生活痕迹”簇；当前 6–8 件是盒/圆柱，25% 下只有色块。T-011 把“密度/25%”列为 P1，展示组是低成本、高可见的补强。
- **输入**：`tripo_input_02_display_set.png`（1024²、白底、板+三件相连占宽约 72%）。**允许把板作为连接件一起生成**，让三件成为“一个对象”，降低多物体融合风险；板也会在 Blender 重绘为现有木色。
- **目标**：板 0.55×0.30m、整体高 0.18m、≤3k tris、1 材质、无骨骼。
- **Tripo**：`tripo-v3.1`（H3.1）· `face_limit=50000` · 60 credits · 生成 2–5 min + Blender 后处理 0.5–1.5 人日；无绑定。
- **风险**：面包/挞/奶酪接触处可能粘连；板边缘可能圆化。360° 检查后若接触处有破面，拆分重做或退回程序化。
- **验收**：三件在 25% 下可辨（面包/挞/奶酪各 ≥1 特征）；与现有展示台 1.15m 宽兼容；碰撞仍用简化 Box（渲染 mesh 不做碰撞）；dc +≤2、P95 +≤1ms。

### T3 · 鸡蛋篮（可选）

![T3 鸡蛋篮三视图](tripo/concept_04_egg_basket.png)

- **为什么可选**：鸡蛋是 Tripo 最擅长的圆润形体；篮子编织可能糊成贴图，但整体剪影（篮 + 蛋）仍可读。当前鸡舍只有交互蛋，没有生活道具。
- **目标**：0.26m × 0.30m、≤2k tris、1 材质。
- **Tripo**：`tripo-v3.1`（H3.1）· `face_limit=50000` · 60 credits · 生成 2–5 min + Blender 后处理 0.5–1 人日；无绑定。
- **验收**：蛋形可辨、编织不要求几何级（贴图/法线可接受）；与鸡舍位置/尺寸匹配。
- **默认**：若第一批 2 件后预算/时间仍充裕再做。

### T4 · 干香草束（默认不做）

![T4 干香草束三视图](tripo/concept_03_herb_bundle.png)

- **为什么默认不做**：细梗/薄叶是 Tripo 的已知弱项（GT-S01：发梢/刀/耳饰最易断/融合）；当前 `herb_string` 三个圆锥在 25% 下已可读，收益低。
- **Tripo（仅在批准时）**：`tripo-v3.1`（H3.1）· `face_limit=50000` · 60 credits · 生成 2–5 min + Blender 后处理 0.5–1 人日；无绑定。
- **仅在** T1/T2/T3 都顺利、且用户明确要“更丰富的晾晒架”时再做；否则保留程序化。

---

## 4. 原创参考图方案（Tripo 输入规范）

### 4.1 视觉规范

| 项 | 要求 |
| --- | --- |
| 风格 | 「暖光手绘玩具箱」：2–3 色块 + 1 条特征线 + 2px 深棕描边；平涂、均匀柔光、无强高光/硬阴影 |
| 背景 | 纯白 `#ffffff`（去背最干净）；主体 70–85% 画面；不出框、不裁切 |
| 视图 | 道具默认 **3/4 侧视**（单图输入）；概念表另给 FRONT/SIDE/BACK 供人工检查/多视图 API |
| 尺寸 | 1024×1024 以上；sRGB；RGB（不需要 alpha）；≤20 MB |
| 禁止 | 参考游戏画面/角色/UI/食物摆件/品牌；文字、Logo、水印、拼图边框、多个不同物体 |
| 记录 | 概念图源文件 + sha256 + 生成脚本 + 日期；生成后记录 Tripo task id / model / seed / credits |

### 4.2 输入文件与哈希（本项目原创）

| 文件 | 用途 | 尺寸/字节 | sha256 |
| --- | --- | --- | --- |
| `tripo/concept_01_grilled_fish.png` | T1 三视图（含木盘展示语境） | 1600×960 / 177,133 | `53eb094046855d125008616ba77bd2ed4e27f5557775bd33905e7f3bb65b8296` |
| `tripo/tripo_input_01_grilled_fish.png` | **T1 实际输入**（仅鱼，白底） | 1024×1024 / 66,080 | `9852e8c45a64664e8680ebe21e200a069019ef85d22061730acb7dae6418aa47` |
| `tripo/concept_02_food_display_set.png` | T2 三视图 | 1600×960 / 161,086 | `f3a1120a12276ecec0d86a7750f64d04e2929e3cb53c8d95ac12f43e72f2c62b` |
| `tripo/tripo_input_02_display_set.png` | **T2 实际输入**（板+三件，白底） | 1024×1024 / 75,190 | `c041a6b6330e2ced54d80335178830357215b16e94f1ee342d54defa41aae244` |
| `tripo/concept_03_herb_bundle.png` | T4 三视图 | 1600×960 / 152,163 | `3230518396300d8a336546b0ddca369321fb55128e127cc2f35f62cabf24f241` |
| `tripo/concept_04_egg_basket.png` | T3 三视图 | 1600×960 / 146,452 | `f267ca10f0e4225031448bcee1bdbf6c06ce62a70fe2590854195b1c369d3bbc` |
| `tripo/contact_sheet.png` | 四候选联系表 | 1600×976 / 327,317 | `3b35cabd2924c6ff755aa89ac2085916e498a1d0eddf0ea8a6f8f7189f6bf248` |

> 哈希在 2026-12-01 生成；若重新跑 `gen_tripo_concepts.py`，哈希会变，需同步更新本表与 CREDITS。生成命令见 §10。

### 4.3 输入方式

- **默认**：单图 `image-to-model`（现有 `tools/tripo/tripo_gen.py --image <png>` 只支持单图），T1/T2 用 3/4 侧视。
- **可选**：若走 Tripo 多视图接口（GT-S01 / 官方 O3），用概念表的 FRONT/SIDE/BACK 三张同光照/同比例图；仍只喂**原创**图。
- 预处理：概念图已经是 1024² 白底、主体 70–85%，无需 rembg；如需裁切，保持主体完整、不要二次压缩。

---

## 5. Tripo 参数、credits 与时间

### 5.1 参数（提案，批准后才执行）

| 参数 | 值 | 理由 |
| --- | --- | --- |
| model | **`tripo-v3.1`（H3.1）** | 高精度几何；实测 60 credits/件，细节显著优于 P2（GT-S01） |
| `face_limit` | **50000** | 重拓扑起点；不要信预设；P2 的 5k 自适应不够细节 |
| `texture` | `true` | 需要参考贴图辅助判断色块 |
| `pbr` | `true` | **仅参考**；进 Godot 前替换为 toon_flat/toon_env，不保留 PBR |
| `texture_quality` | `detailed` | 食物色块/烤痕 |
| `geometry_quality` | `detailed` | H3.1 支持；若 credits 超预算可降 standard |
| `quad` | `false` | GLB 不能存 quad；要四边面得 FBX（本批不需要） |
| `delight` | `false`（raw API） | 平涂插画保留原明暗；CLI 当前不暴露该参数，记录为“如走 raw API” |
| seeds | 首轮 1 个 seed；对不合格件用 `redo`/第二 seed | 控制预算；同 seed + 同输入可复现；记录 model_seed / texture_seed |
| 输入 | T1 / T2 的 1024² 白底 3/4 图 | 单物体、无文字 |

> **不做 P2**：GT-S01 实测 P2 125 credits / 5,096 tris / 5.5 分（远景 7，近景 3），H3.1 60 credits / 7.3 分。P2 的“低模可编辑”优势不适用于这两件（我们最终都要 ≤3k tris 重拓扑），所以 H3.1 是更便宜且更好的选择。

### 5.2 credits 预算

| 方案 | 内容 | credits | 说明 |
| --- | --- | ---: | --- |
| **A（推荐）** | T1 60 + T2 60 + 1 次重跑 60 | **180** | 两件 + 一次补救；上限 250 内 |
| B（可选） | A + T3 60 | **240** | 三件 + 一次重跑 |
| 最小 | 只做 T1 | **60–120** | 若用户只想先看一件 |
| 硬上限 | — | **250** | 与 T-009 §0.7 一致；超线停止，不追加 |

- `tripo_gen.py --dry-run` 的 `estimated_credits` 是通用占位“20–30”，**不是本包报价**；预算以 GT-S01 实测 H3.1 detailed+PBR = 60 credits/件为准，最终以 Tripo 控制台 quote 为准。
- 失败/取消按 GT-S01：自动退款；网络失败用 `--resume <task_id>` 续传，不重复提交。

### 5.3 时间

| 项 | 估计 | 依据 |
| --- | --- | --- |
| 单件生成 | **2–5 min**（H3.1 生成；实测 2m15s） | GT-S01 T-20261121-045 实测 2m15s；网络/排队波动标【推断】 |
| 下载/校验 | 1–5 min（50k face）；大文件预留 15 min | GT-S01：66MB/1.97M tri 需 ~15 min；本批 50k 上限应显著更小【推断】 |
| Blender 清理/重拓扑/UV/贴图 | 0.5–1.5 人日/件 | T-009 J5：artist 2d（全部） |
| Godot 导入/合并/影/预算 | 1 人日（全部） | T-009 J5：engineer 1d |

---

## 6. 后处理管线（Tripo → Blender 3.4.1 → GLB → Godot 4.6）

> 本批全部是**无骨骼道具**。KayKit 41 骨/76 动画只适用于“如果用户以后批角色/动物”——那时也不建议 Tripo，见 §2-A/C。

1. **下载与检查（artist）**：`tripo_gen.py` 输出 `tripo-out/…/model.glb` + `tripo_task.json`（task_id、model、credits、elapsed）。用 Blender 3.4.1 导入，数 tris / materials / UV / 非流形边；不合格先修或重生成。
2. **尺度/朝向（artist）**：AABB 校正到目标尺寸（误差 ≤5%）；原点在底部中心；+Z 朝前、Y 向上（米制，1 unit = 1m）；删除隐藏面/内部面。
3. **重拓扑/减面（artist）**：目标 **≤3k tris/件**（T3 ≤2k、T4 ≤1.5k）；道具不需要 quad；保留剪影特征（鱼鳍/烤痕、面包割口、挞边、奶酪孔）。
4. **UV/贴图（artist）**：UV 展开到现有 **1024² trim 图集**的“金属/食物”格（优先，避免新材质）或独立 256–512 食物格；手绘/toon 上色，统一暖阳色板；**不保留 Tripo 的 PBR/法线**；单材质；2px 内缩防 mip 渗色。
5. **绑定（仅角色/动物，本批不做）**：如未来批角色，必须绑 **KayKit Rogue 骨架（41 骨）**、bone 名一致、权重检查 5 个 clip（Idle / Walking_A / 1H_Ranged_Aiming / Sit_Chair_Idle / Interact），复用 76 动画；这也是“Tripo 不适合角色”的核心成本。
6. **导出 GLB（artist）**：`export_nla_strips=False`（合并 active action）、`frame_start=0`；不带骨骼/动画（道具）；命名 `prop_<name>_lod0.glb`。
7. **Godot 导入（engineer）**：`load()` 直接加载 GLB，无插件；材质替换为 `toon_env`/`toon_flat`（不保留 PBR）；静态道具合并进现有 `Props`/`Displays` mesh（保留 1 材质、1–2 dc）；重复件用 MultiMesh；`cast_shadow=OFF`；加同向贴片影；碰撞用简化 Box/Convex（不用渲染 mesh）。
8. **验收（QA/AD）**：tris ≤3k/件、1 材质、贴图 ≤1024²、AABB 误差 ≤5%、0 ERROR、dc +≤2、P95 +≤1ms、25% 缩略可辨、无穿模/浮空、许可与生成记录齐全。

**文件所有权**：artist 负责 `docs/joint-review/tripo/*`、Blender 源文件、`assets/art/*` 新贴图；engineer 负责 `mesh_kit.gd`/`assets.gd`/`deco.gd` 的接入、合批、性能；不并行改同一文件。

---

## 7. 预算 / 许可 / IP

### 7.1 预算规则

- 硬上限 **250 credits**；推荐 180；超线即停，不追加、不拆单绕过。
- 每件生成前先 `--dry-run` 看参数/预估；生成后记录实际 credits；`credits.jsonl` 与本提案回填。
- 任一环节失败（重拓扑后仍 >3k tris、剪影不可读、风格漂移、集成后 P95 超线）→ 停止该件，回退程序化/Blender，不继续烧 credits。

### 7.2 Tripo 输出条款

- 输出按 **Tripo 服务条款**；生成物仅用于本项目及衍生；不把 Tripo 原始输出直接当最终资产，必须重拓扑/重 UV/重绘/toon 后入库。
- 生成记录保留：**task id / model / 参数 / seed / 日期 / credits / 输入图 sha256**；写入 `CREDITS.md`，若资产进共享库再写 `game-assets/MANIFEST.json`。
- **AI 披露**：若使用 Tripo 生成并随游戏发布，按 Steam Content Survey 的 **pre-generated AI** 记录（不是运行期实时生成）。
- `TRIPO_API_KEY` 只从环境变量/teamai secret 读取；不入库、不打印、不入截图/日志/任务 JSON。批准后用 `teamai env exec --` 运行。

### 7.3 CC0 / 原创 / 参考游戏边界

- 本提案的概念图与输入图由本项目原创绘制（PIL，`gen_tripo_concepts.py`），不含任何参考游戏素材；参考帧仍只在 `/tmp`，不入库、不做贴图/图生图输入。
- 现有 KayKit 4 角色（CC0）、Khronos Fox（CC0 + CC-BY-4.0，发布/宣传保留署名）、Foliage Forge（项目自有）、LXGW WenKai（OFL）不变。
- 不复制参考游戏的名称/角色/建筑/UI/图标/食物摆件/文案/品牌；不把《梦境搁浅》或类似名称用作提示词/商店关键词。
- 本提案新增资产许可记录已写入 `CREDITS.md`（T-010 段）。

---

## 8. 风险与回退（fail-closed）

| 风险 | 触发 | 回退/处理 |
| --- | --- | --- |
| 生成失败/取消 | 任务 failed/canceled | GT-S01：自动退款；用 `--resume <task_id>`，不盲目重提；记录错误 |
| 细部融合/断件 | 鱼鳍/香草叶/篮编粘连 | 换 3/4 输入或减少遮挡；仍不行 → Blender 手做（0.5–1d/件）；T4 直接跳过 |
| 风格漂移 | 生成物与手绘世界不搭 | Blender 重绘 toon；不上贴图不换色就不入库；宁可保留程序化 |
| 体量/下载 | H3.1 大文件/弱网 | `face_limit=50000`；Range 续传/代理；校验 GLB 完整性（GT-S01 曾出现半截 4MB 文件） |
| 集成超预算 | dc +>2、P95 +>1ms、prims 超线 | 合并进现有 mesh / MultiMesh / 减面；仍超 → 放弃该件 |
| 影子/穿模 | 贴片影被桌面盖住、浮空 | 影 y = 桌面顶 +0.025–0.03；T-011 P0-1 的同一教训 |
| 许可/IP | 输入图含第三方素材 | 只接原创图；生成前扫描；不确定就停 |
| 预算超支 | credits > 250 | 停止，不追加；按已批准件交付 |

**可先不生成**：T3 鸡蛋篮、T4 香草束、任何角色/动物/建筑/UI/植被。**不做清单**：Tripo 角色、Tripo 旅店构件、Tripo UI、Tripo 植被、P2 低模路线。

---

## 9. 批准清单（请用户确认）

| # | 需确认 | 建议 |
| --- | --- | --- |
| 1 | 批准哪些件 | **T1 香草烤鱼 + T2 展示组**（第一批）；T3 可选；T4 默认不做 |
| 2 | credits 上限 | **180**（A：2 件 + 1 次重跑）；若含 T3 则 240；硬上限 250 |
| 3 | 是否接受 Tripo 服务条款/AI pre-generated 披露 | 需确认；不接受则整包不做 |
| 4 | 是否允许读取 `TRIPO_API_KEY`（teamai secret） | 只在批准后、用 `teamai env exec --` 运行；不记录 |
| 5 | 验收口径 | ≤3k tris/件、1 材质、dc +≤2、P95 +≤1ms、25% 可辨、0 ERROR、CREDITS 记录 |

**批准后执行**：artist 按 §5 生成 + §6 清理/重绘；engineer 导入/合并/影/预算；QA/AD 按 T-009 J5 验收。**未批准：不调用 API、不产生费用、不生成模型**。

---

## 10. 证据与复现（本轮 0 费用）

### 10.1 本轮实际执行

```bash
cd godot-launch-replica/docs/joint-review/tripo
python3 gen_tripo_concepts.py           # 生成 4 张概念表 + 2 张输入 + 联系表（PIL，原创）
shasum -a 256 *.png                     # 哈希见 §4.2

cd /Users/ks_128/Documents/modelfw_demo
python3 tools/tripo/tripo_gen.py \
  --image godot-launch-replica/docs/joint-review/tripo/tripo_input_01_grilled_fish.png \
  --out godot-launch-replica/docs/joint-review/tripo/dryrun \
  --model tripo-v3.1 --face-limit 50000 --texture-quality detailed \
  --geometry-quality detailed --dry-run
# → TRIPO_DRY_RUN_OK model=tripo-v3.1 key=unset
# → will_submit=false；未上传、未提交、未产生费用
```

- dry-run 计划：`docs/joint-review/tripo/dryrun/tripo_plan.json`（`key_present=false`、`will_submit=false`、`estimated_credits` 为通用占位）。
- **未**运行任何真实生成命令；本机未使用/未记录 `TRIPO_API_KEY` 的值（dry-run 只检查存在性，`key_present=false`）；不存在成功的 `tripo_task.json` 记录。

### 10.2 证据文件

| 类别 | 文件 |
| --- | --- |
| 提案 | 本文件 |
| 概念表 | `tripo/concept_01…04*.png`（FRONT/SIDE/BACK + 色板 + 尺寸） |
| Tripo 输入 | `tripo/tripo_input_01_grilled_fish.png`、`tripo/tripo_input_02_display_set.png`（1024²、白底、主体 70–85%） |
| 联系表 | `tripo/contact_sheet.png` |
| 生成脚本 | `tripo/gen_tripo_concepts.py` |
| dry-run | `tripo/dryrun/tripo_plan.json` |
| 回写 | `CREDITS.md` T-010 段、`TECH.md` §13、`docs/迭代记录.md` T-010 段 |

### 10.3 NOT ASSESSED（不得写成通过）

1. Tripo 对这批具体输入的真实生成质量、面数、时长、credits（必须批准后实测；当前是 GT-S01 历史估算）。
2. Blender 重拓扑/UV/重绘后的最终观感与 25% 可辨（未生成，无法评估）。
3. 集成后的 dc/prims/P95 实际增量（预算为 T-009 上限，未实测）。
4. 导出包字体、1080p、真人 playtest 与本提案无关，仍未测。
5. Tripo 服务条款的法律审阅与 Steam AI 披露文案（需用户/法务确认）。

---

## 11. 相对父任务 / T-009 新增

- 相对 T-009（只给“2–3 件有机道具、150–250 credits”的方向）：本提案把它落成 **T1–T4 四件具体候选 + 两张可直接用的 1024² 输入图 + 每件尺寸/面数/参数/credits/后处理/验收**。
- 相对 T-008（已完成 P0 表面/UI）：明确 **Tripo 不替代角色 L（J2 Blender）**，只补食物有机 hero；不动已达标的环境/UI/角色管线。
- 新增可复用资产：`gen_tripo_concepts.py`（原创概念表/输入图生成器）、四张候选图、两份输入图、dry-run 计划。
- 新增结论：**P2 不进本包**（125 vs 60 credits、近景更差）；**T1/T2 优先、T4 默认跳过**；**批准前 0 费用**。

---

*提案：Game Artist（T-20261201-010）· 依据 T-007/T-008/T-009/T-011 · 2026-12-01 · 等待用户批准*
