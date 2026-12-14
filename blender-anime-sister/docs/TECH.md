# TECH · 小铃 / Xiaoling（T-20261215-002）

> Blender 3.4.1 headless 全程序化管线：建模 → 贴图 → toon 材质 → 反壳描边 → 22 骨绑定 → Idle 动画 → GLB 导出 → EEVEE Legacy 渲染 → 断言验收。
> 所有数字来自本机实测：`logs/build.log`、`logs/validation.json`、`logs/render_times.json`、`logs/turntable.json`。

## 0. 结论先行

- **可复现**：4 条命令从零重建 `.blend`、`.glb`、7 张贴图、8 张静帧、24 帧 turntable、GIF/MP4，并跑 41 项断言全绿（`SISTER_BUILD_OK` + `SISTER_VALIDATE_OK checks=41 failures=0`，日志 0 ERROR）。
- **规格达标**：5.4 头身 / 1.37 m（含呆毛 1.43 m）；107,752 tris 角色 + 106,056 tris 描边壳；95.84% quads；22 骨；权重 100% 覆盖；`Idle` 2.000 s；5 张嵌入贴图；GLB 7.48 MB。
- **相对青禾探针（T-20261121-029）的关键新做**：全新角色设计；**面部 decal 改为对真实头部表面 ray_cast 投影**（解决侧视悬浮）；新增 `panel`（开襟羽織）/`pleated_skirt`（百褶袴裙）/`cloth_bag`（垂袖袋）/`star_leaf`（楓叶）四个四边面生成器；青海波/菱格/袴纹 3 张新程序化贴图；**Idle 骨骼动画**首次进入 GLB；Wireframe 修改器线框渲染（替代 Freestyle）；22 骨 + 手臂 A-pose 42° 新骨架坐标。

## 1. 文件与命令

| 文件 | 作用 |
|---|---|
| `scripts/sis_common.py` | 场景 reset、sRGB/色板、toon/Emission/Principled 材质、网格 helper（sphere/box/torus/tube/blade/ribbon/panel/pleated_skirt/cloth_bag/star_leaf）、面部 `face_patch/face_band`（可接 ray_cast `surf`）、22 骨骨架、权重、join、反壳描边、GLB 导出 |
| `scripts/sis_textures.py` | 7 张 256² 程序化贴图（numpy 写像素 → PNG → pack） |
| `scripts/build_sister.py` | 头部/五官、头发、身体、手、服装、配饰、舞台/灯光/相机、Idle、构建断言、导出 |
| `scripts/render_sister.py` | `--preview` / 全量（views / wireframe / silhouette / turntable）/ `--only views|wireframe|turntable` |
| `scripts/make_sheets.py` | contact sheet（1440×1928）、25% 缩略（360×482）、纯黑剪影（720×900） |
| `scripts/make_turntable.py` | 24 帧 → GIF（480×600，12 fps，共享 128 色调色板）+ MP4（640×800，24 fps，yuv420p） |
| `scripts/validate_sister.py` | 41 项断言（见 §8） |

```bash
B=/Applications/Blender.app/Contents/MacOS/Blender
$B -b -P scripts/build_sister.py > logs/build.log 2>&1        # ~40 s
$B -b -P scripts/render_sister.py > logs/render.log 2>&1      # 189.8 s（首帧 95.6 s 含 shader 编译）
python3 scripts/make_sheets.py && python3 scripts/make_turntable.py
$B -b -P scripts/validate_sister.py > logs/validate.log 2>&1  # SISTER_VALIDATE_OK checks=41 failures=0
```

## 2. 角色设计与坐标系统

- 世界坐标 Z-up，**正面朝 -Y**；骨骼/网格原点在脚底 (0,0,0)。GLB 导出 `export_yup=True`（Y-up，Godot 中正面 -Z）。
- 关键高度（bind pose，世界 z）：脚底 0 → 草履 0.026 → 踝 0.095 → 膝 0.405 → 袴裙下摆 0.500 → 腰帯 0.742–0.848 → 肩 0.968 → 颈/领 1.028–1.054 → **下巴 1.118** → 眼中心 1.224 → 发顶 1.370 → 呆毛尖 1.427。
- 头身比 = 1.370 / (1.370 − 1.118) = **5.4 头身**。
- 设计稿与色板：`docs/design.md`。

## 3. 几何构成

| 部件 | 生成方式 | 备注 |
|---|---|---|
| 头 `Head` | 4 个椭球（颅/双颊/下巴）join → voxel remesh 0.0045 + smooth 0.55×2 | 之后的五官 decal 用 ray_cast 贴附真实表面 |
| 五官 | `face_patch`（眼白/虹膜/瞳孔/双高光/腮红/鼻影）+ `face_band`（上睫毛）+ 眉/嘴 `tube` | 每只眼 9 层 decal；贴面偏移 2.2–8.2 mm |
| 头发 | `hair_cap` 球 + `hair_back` 球（UV 交换使发丝竖向）+ 8 刘海 + 5 头顶覆片 + 侧扫 + 2 侧发 + 2 鬓发 + 5 后颈发 + 2×4 双马尾（`blade`，8 段）+ 呆毛 | 全部刚绑 `head`；发帽/后发用 `rot_uv` 把球面 UV 的 u/v 对调，发丝沿竖向 |
| 身体 `SkinBody` | 19 个 tube/sphere（躯干/髋/颈/双肩/双臂/双腿）join → voxel remesh 0.0055 + smooth 0.50×2 | 最近骨权重 k=2 |
| 手 | 掌球 + 4 指 tube + 拇 tube（不 remesh） | 刚绑 `hand.L/R` |
| 小袖 `kosode` | tube 5 环，y 压 0.78 | z 0.80–1.030 |
| 交领 `haneri_*` | 3 条 `ribbon`（扁平带，宽 0.030–0.032） | 白底上朱红 V 领 + 绕颈段 |
| 短羽織 `haori` | `panel`：6 行 × 41 列，开襟 ±0.50 rad，r 0.072→0.112 | UV：u 环向 1 次、v 向重复 0.33（保持青海波单元≈方形） |
| 胸铃 | 结球 + 绳 + 铃球（r 0.0145）+ 金环 torus | 领交点 z≈0.92–0.96 |
| 腰帯 `obi` | tube 3 环 y 0.82 + `obijime` torus + 绳结 + 双绳端（金铃 + 楓叶星） | z 0.742–0.848 |
| 背后蝴蝶结 | 结球 + 2 环 blade（0.125 长）+ 2 飘带 blade（0.150 长） | 绑 `spine` |
| 袴裙 `hakama` | `pleated_skirt`：5 环 × 72 段，14 褶，褶深 0.075（0.25→1.0 向下渐强） | 半开襟钟形，UV v=0 下摆、1 腰 |
| 振袖 | 袖筒 tube（4 环，r 0.046→0.066，尾端开口）+ 袖口衬里短管（朱红，r 0.0678→0.0670）+ `cloth_bag` 垂袖袋（长 0.175）+ 结/飘带 | 权重 nearest `shoulder/upper_arm/forearm` |
| 足袋/草履 | 足袋 tube（4 环）+ 袜口 torus；足/趾球 + 底 box(bevel 0.010) + 2 条鼻绪 tube | 足→`foot`，趾→`toe` |
| 巾着 | 球（0.030,0.025,0.040）+ 抽绳 torus + 绳 + 金铃 | 右腰（-X），绑 `hips` |
| 舞台 | 背景圆柱（Z 渐变 ramp emission）+ 地圆柱 + 红/金地环 + 7 片 `star_leaf` 地板楓叶 + 接触影平面 + 4 盏 Area 灯 + 70 mm 相机 | 仅 `.blend`，不进 GLB |

**面数/拓扑（实测）**：`Xiaoling` 54,551 verts / 54,980 faces / 107,752 tris，**quads 52,692（95.84%）**、tris 2,248（decals 中心扇/袖袋封口）、ngons 40（发片根部五边帽）；退化面（area<1e-10）**0**。反壳 `Xiaoling_Outline`：53,448 verts / 106,056 tris（跳过 9 种 decal 材质）。

**朝向/法线修正（踩坑，见 §9）**：自写 `panel/pleated_skirt/cloth_bag` 最初按「环 CCW」直觉写面序，得到内向法线；因为它们是**向下推进**的环，面序需改成 `(a_i, b_i, b_j, a_j)` 才朝外（`panel` 按行 z 方向自动切换）。

## 4. 贴图与材质

### 4.1 程序化贴图（`textures/`，均为 256²）

| 文件 | 内容 | 嵌入 GLB | 映射 |
|---|---|---|---|
| `T_Hair.png` | 靛蓝发丝：u 沿发片长度、v 横向 3 频条纹 + 沿长度高光带 | ✅ | 发片/发帽（UV 交换后竖向） |
| `T_Haori.png` | **青海波**：8×8 周期单元（半径 1.30h），上排压下拉，金/浅蓝弧线 + 细织纹，u/v 双周期可平铺 | ✅ | 短羽織面板（v 重复 0.33） |
| `T_Hakama.png` | 绯色布：7 周期软褶明暗 + 竖渐变 + 下摆金/米边 + 金菱纹行（7 个）+ 米色点纹行 | ✅ | 袴裙（v=0 下摆） |
| `T_Obi.png` | 绯红帯：上下金/暗边 + 7 个金菱格 + 中金线 + 织纹 | ✅ | 腰帯 tube |
| `T_EyeIris.png` | 青碧虹膜：中心亮→基色、20 向纤维、下缘亮月牙、暗外环、瞳孔周压暗 | ✅ | 虹膜 decal（圆形内接） |
| `T_Shadow.png` | 径向 alpha 接触影 | — | 舞台接触影平面 |
| `T_Backdrop.png` | 奶油→藕→长春花蓝 Z 渐变 + 纸纹 | — | （生成保留；背景实际用 ramp 节点） |

### 4.2 材质（25 个）

- **toon（18 个）**：`Diffuse(白) → ShaderToRGB → ColorRamp(CONSTANT, 3 段 0/0.34/0.70) → MixRGB(MULTIPLY) × 底色/贴图 → Emission`。低/中/亮三档通过 `low/mid` 控制（如 Skin 0.64/0.87、Haori 0.64/0.88、Hakama 0.52/0.82）。最终走 Emission → EEVEE 下为平涂 cel 外观，不受灯光弱侧影响。
- **Emission 5 个**：`EyeIris`（贴图）、`Pupil #0E1A1A`、`EyeHighlight #FFFFFF 1.35`、`Lash #2A2230`、`Brow #3B3158`（decal 不被光影响，保色）。
- **Outline**：`OutlineMat` Principled `#241C2A`，`use_backface_culling=True`，`shadow_method='NONE'`。
- **GLB 导出材质转换**（沿用青禾经验并在 `build_export_materials` 重写）：`.blend` 内 toon 是 `Emission(Color←MixRGB)`，Emission 的 `default_value` 是白色不能直接导出；按 `EXPORT_SPEC`（`mat_toon` 时记录 `('color', rgb)` 或 `('tex', image)`）重建 `*_glTF` Principled 材质：有贴图连 `Image→Base Color`，否则写 `baseColorFactor`（线性值），Roughness 0.8。导出后把材质槽换回原 toon 材质。GLB 内 26 材质、5 张嵌入贴图（`baseColorTexture` 5 个）。

## 5. 骨架与权重（22 骨）

- `root`（非 deform，0→0.12）→ `hips` 0.700→0.770 → `spine` →0.860 → `chest` →0.975 → `neck` →1.068 → `head` →1.368。
- 每侧：`shoulder` (±0.015,0,0.970)→(±0.100,0,0.968)；`upper_arm` →(±0.186,-0.006,0.888)；`forearm` →(±0.252,-0.012,0.806)；`hand` →(±0.300,-0.016,0.752)；`thigh` (±0.066,0,0.700)→(±0.070,0,0.405)；`shin` →(±0.072,0,0.095)；`foot` →(±0.072,-0.100,0.035)；`toe` →(±0.072,-0.150,0.028)。
- 权重策略：**头部全部件**（头/五官/发/发饰，含下移 22 mm 后的整组）`weight_rigid('head')`；手/足/趾/草履 rigid；服装与躯干 `weight_nearest(k=2, power=2.0–4.5)`；`head` 骨随头部下移同步调整（neck tail/head head = 1.068，head tail = 1.368）。
- 覆盖断言：每个顶点 deform 权重和 min=1.0000，未覆盖 0，最多 2 影响（GLB `WEIGHTS_0` 单组足够）。

## 6. Idle 动画

- 规格：`Idle`，`frame_start=0`、`frame_end=48`、24 fps → **2.000 s**、49 采样帧、首尾同值（循环无缝）。blend 内 54 条 fcurve（21 骨旋转 + hips 位移）；GLB 内 66 通道（每个平移/旋转/缩放通道各 1 路，`export_force_sampling=True` 逐帧采样）。
- 曲线（`f∈[0,48]`，`w=sin(2π f/48)`，`w2=sin(4π f/48)`，单位度）：hips 位移 `x=3.5mm·w, y=2.2mm·w2`、`rz=1.1w`；spine `rx=-0.8w2, rz=-0.8w`；chest `rx=-1.3w2, rz=0.6w`；neck `rx=0.9w2(+0.4)`；head `rx=1.2w2(+0.8), rz=2.4w`；upper_arm `rx=3.0w(+φ)`（右臂相位 +0.55）、`rz=1.4w2`；forearm `rx=2.2w(+φ+0.6)`；hand `rx=2.4w(+φ+1.1)`；shoulder `rx=0.9w2`；thigh/shin `rx=±0.5w/∓0.4w`。每 4 帧打 key（13 key/curve），Bezier auto-clamped。
- 导出：`export_animations=True, export_nla_strips=False, export_nla_strips_merged_animation_name='Idle', export_frame_range=True, export_force_sampling=True, export_anim_single_armature=True, export_apply=False`。
- 验证：GLB JSON `animations=['Idle']`、66 通道、时长 2.000 s、min=0；Blender 3.4.1 复导入得 action `Idle_XiaolingRig` 48 帧；采样帧 12 vs 36 最大骨位移 **0.0369 m**（>3 mm 阈值，证明不是静帧）。
- **未做**：眨眼 morph（可参考 `docs/BLINK.md` 增加 2–4 个眼睑 target；本轮用 `Idle` 满足可选加分项）、IK、手指/头发摆骨。

## 7. 渲染（Blender 3.4.1 EEVEE Legacy）

- 场景：32 samples（turntable 12、线框 16、预览 8），GTAO 开（0.16）、Bloom 0.02，View Transform Standard。
- 相机：70 mm / 36 mm 传感器；全身机位 (0,-3.7,0.84)→(0,0,0.73)；3/4 (2.25,-2.95,0.96)；侧 (3.7,0,0.84)；背 (0,3.7,0.84)；特写 85 mm (0.42,-1.02,1.335)→(0,0,1.255)。3/4 与特写选 **+X 侧**（楓叶发簪侧），避免被头发挡住。
- 灯光：Key (2.6,-3.2,3.7) 720 W 暖；Fill (-2.9,-2.0,2.0) 250 W 冷；Rim (0.4,2.8,3.1) 520 W 玫红；Top (0,0,4.4) 150 W。
- **线框/拓扑图**：不用 Freestyle（青禾实测 320×400 单球 51 s）；复制角色网格 → 清空材质槽 → Emission `#0D0919` → `WIREFRAME` 修改器（thickness 0.0011、use_replace、use_even_offset、use_boundary）→ 隐藏原角色/描边。`wireframe.png` 12.2 s、`wireframe_face.png` 6.8 s。
- **剪影**：`film_transparent=True`、隐藏描边/背景/地板/叶/接触影 → 720×900 alpha → Pillow 阈值 127 → 黑/白（黑像素 13.18%）。
- **turntable**：半径 3.7、高 0.88、24 帧（15°/帧）、640×800/12 samples、1.3–4.0 s/帧（共 45.8 s）→ GIF 12 fps（24×83 ms=2.0 s，共享 128 色）、MP4 24 fps（每帧×2，2.000 s）。
- **耗时**（`logs/render_times.json`）：front 95.6 s（首帧含 shader 编译）→ 3/4 8.4 → side 6.6 → back 6.7 → face 6.1 → silhouette 1.6 → wireframe 12.2 → wireframe_face 6.8 → turntable 45.8；整轮 189.8 s。

## 8. 验收断言

**构建期（`build_sister.py::assert_build`，失败即 `raise`）**：z_max∈[1.38,1.50]、z_min∈[-0.01,0.03]、tris≥30k、quad_ratio≥0.80、bones∈[16,24]、权重和≥0.999 且无未覆盖、材质≥20、贴图数 4–8、UV 层存在、`Idle` 存在、退化面 <0.5%。通过后打印 `SISTER_BUILD_OK ...`。

**独立验收（`validate_sister.py` → `logs/validation.json`，41 项）**：

| 组 | 检查 | 实测 |
|---|---|---|
| GLB 二进制契约（16 项） | magic v2 / 2 meshes / 26 prims / 26 材质 / **5 嵌入贴图** / 5 `baseColorTexture` / 1 skin 22 joints / 动画 `Idle` / ≥10 通道 / 时长 1.95–2.05 s / min=0 / 三角数≥150k / 全 prim 有 UV / 法线 / JOINTS+WEIGHTS | 全部 PASS（213,808 tris 含描边） |
| Blender 3.4.1 复导入（13 项） | 版本 3.4 / 22 骨 / 2 网格 / 三角数一致 / UV 层 / 权重 min 1.0000 ≤2 影响 / 高度 1.38–1.50 且脚贴地 / 宽 0.55–0.70 深 0.30–0.50 / 5 图 256² / Idle action / 48 帧 / 骨位移>3 mm | 高 1.429 m，宽 0.606，深 0.377；`Idle_XiaolingRig` 48 帧；位移 0.0369 m |
| 交付物（8 项） | blend>5 MB / 7 贴图 / 10 张渲染 PNG（含分辨率核对）/ 24 帧 / GIF≤8 MB 24 帧 / MP4 时长 1.8–2.2 s / README 效果展示≥3 图+GIF+MP4 / README 链接全部存在 / 标题不含 IP 名 / 4 个文档存在 | 全部 PASS |
| 汇总（2 项） | 总检查数、失败数 | `SISTER_VALIDATE_OK checks=41 failures=0` |

## 9. 踩坑记录（按发生顺序，供下一个角色复用）

1. **面序与环推进方向**：`tube` 环沿 +Z 推进、环序 CCW → 面序 `(i, j, next_j, next_i)` 朝外；`cloth_bag/pleated_skirt` 环**向下**推进，必须改 `(a_i, b_i, b_j, a_j)`；`panel` 按首末行 z 自动切换。否则反壳描边会往内缩、EEVEE 背面剔除材质会消失。
2. **刘海不能在发帽上「贴着头皮」**：发帽球面前缘在额头高度**落后于脸表面**（z=1.33 时帽 y=-0.073 vs 额头 -0.080），把刘海片起点放在帽面上会导致整片被额头挡住、只剩发梢从皮肤里戳出（第二版复现：额头出现 3 个小菱形）。修正：刘海起点放在额前（y≈-0.058, z≈1.366），向下前倾 + 前弯贴在额头上；再加 5 片「头顶覆片」从头顶盖住刘海根部横缝。
3. **五官 decal 悬浮**：青禾用解析椭球投影，实际头部是 voxel remesh 融合体，二者差 1–1.5 cm → 侧视眼白浮起。本作改成 `head.ray_cast((x,-0.8,z),(0,1,0))` 取**真实表面 y**，所有 decal 均按真实表面 +2.2–8.2 mm 偏移；脸/眼/腮红/嘴全部贴面。
4. **脖子太长**：初版下巴 1.140 到小袖顶 1.008 → 13 cm 裸露颈，明显「长颈鹿」。修正：头+发整组下移 22 mm（`Matrix.Translation` 后移 + 同步 neck/head 骨），小袖/羽織/交领上提到 1.030–1.054，颈半径 0.030→0.027→0.0245，可见颈 ≈ 7 cm。
5. **球面 UV 让发丝横着长**：`T_Hair` 条纹沿 u；UV 球的 u 是纬向 → 发帽出现水平斑马纹。`rot_uv()` 对调 u/v 即可竖向；后发用无贴图深色材质更省事。
6. **袖口 torus 在侧视成「大红圈」**：最初用 major 0.061 的 torus 当袖口，正面尚可、侧面像套了个救生圈。改为与袖筒同轴、半径 0.0678 的短管衬里（长 14 mm），正/侧/背读作朱红袖口边。
7. **胸口太挤**：交领圆管 + 蝴蝶结双环双飘带 + 鈴 → 正面像红叉。收敛为「扁平 ribbon 交领（宽 30 mm）+ 交点红结 + 金铃」；原来蝴蝶结移到**背后**（腰带大蝴蝶结）。
8. **青海波尺度**：S=R=5 时单元 10.4 cm，羽織高 17 cm 只露 1.5 行且发糊；改 S=R=8（单元 ~6.5 cm）、把羽織材质的 low/mid 提到 0.64/0.88，背面才读得出波浪。
9. **`export_nla_strips=False` + `frame_start=0`**：沿用 `docs/BLINK.md` 结论，GLB 才会只有 1 条名为 `Idle` 的动画且从 0.000 s 起；复导入后 Blender 自动命名为 `Idle_XiaolingRig`（断言按包含 `Idle` 判定）。
10. **Emission 连线的 toon 不能直接导 GLB**：GLB 必须换 Principled 变体，且底色来自 `EXPORT_SPEC` 而不是 Emission 节点 `default_value`（后者恒白）。
11. **渲染首帧 90+ s**：EEVEE 首次渲染编译 shader（实测 95.6 s），后续同分辨率 6–8 s；`--preview` 也吃这 16 s 首帧。不要误判为性能问题。
12. **validation 不要 import PIL**：Blender 自带 Python 无 Pillow；PNG 尺寸用 24 字节头 `struct.unpack('>II', head[16:24])` 读 IHDR 即可。
13. **纯黑剪影 PNG 只有 ~5 KB**：用统一 20 KB 阈值会误报缺失；按文件单独设阈值/尺寸断言。
14. **断言 `Matrix` 的 `bounds` 要跟着头部下移更新**：下移 22 mm 后 `z_max` 从 1.449→1.427，断言区间 [1.38,1.50] 仍覆盖，但 docs 里所有高度数字都要以重建后 `logs/validation.json` 为准。

## 10. 复用 vs 新做

| 类别 | 内容 |
|---|---|
| 复用（同仓库自研，`tech_refs`: GT-S01 / GT-T01） | 青禾探针 `build_qinghe.py` 的：场景 reset、toon/Emission/Principled 导出材质模式、反壳描边、`tube/blade/sphere/box/torus`、voxel `join_union`、`weight_nearest/weight_rigid`、22 骨命名与排布思路、GLB 导出参数（`export_apply=False, export_yup=True`）；`render_qinghe.py` 机位/灯光/alpha 剪影思路；`docs/BLINK.md` 的 `export_nla_strips=False` + `frame_start=0` 约定 |
| 新做（本任务） | 角色设计/命名/色板/IP 边界；全部服装与配饰几何；`panel`/`pleated_skirt`/`cloth_bag`/`star_leaf` 四个四边面生成器；ray_cast 面部贴附（`face_patch/face_band` 的 `surf` 参数）；7 张新贴图（青海波/袴纹/帯格/青碧虹膜/新发丝/背景）；25 个新材质参数；新骨架坐标 + A-pose 42°；`build_idle` 动画与导出验证；`render_sister.py` 的线框修改器渲染、剪影、turntable；`make_sheets.py`/`make_turntable.py`/`validate_sister.py`；5 份文档 |
| 未复用 `game-assets/` | `asset_ids=[]`：库内角色（KayKit、桃夭）风格/结构均不匹配，本作全原创 |

## 11. 已知限制 / 下一步

1. Decal 眼无眼球体与眼睑 → 正侧视只见虹膜窄边；眨眼 morph 未做（可选加分项，本轮以 `Idle` 动画满足）。照 `docs/BLINK.md` 加 2 层眼睑 + 投影 Half + `Blink_Half/Closed` 即可。
2. Voxel remesh 头/身无动画级环线；布料/头发无骨骼与物理（双马尾、袖袋、飘带硬随 `head/forearm/spine`）。
3. 反壳描边双倍三角；GLB 含描边壳。Godot 端可按材质名 `OutlineMat` 关闭或出无描边 LOD。
4. 未在 Godot 4.6 导入运行（应为 22 骨 + 1 条 `Idle`，可由 `game-engineer` 接棒验证）；GLB 材质为 Principled 底色近似（非 toon shader）。
5. 头身比 5.4 属区间上沿；若美术总监希望更「妹妹」可把头部放大 6–8%（`FACE_R` 与头组整体 scale + `HDZ` 同步）。
