# TECH · 《流浪地球3》开场镜头程序化复刻（T-20261216-002）

> Blender **3.4.1**（EEVEE Legacy，Intel HD 6000 / macOS 12.7.6）· 纯 `bpy` 程序化 · 0 张贴图 / 0 张外部图片 / 0 个第三方模型
> 参考拆解：[`参考拆解.md`](参考拆解.md) · 来源对照：[`复刻来源与效果对照.md`](复刻来源与效果对照.md) · 许可：[`../CREDITS.md`](../CREDITS.md)

## 0. 一句话

一条命令（`Blender -b -P scripts/build_we3.py`，4–16 s）从零生成 62 个对象 / 155,023 tris 的「03 测地线穹顶 + 发射塔 + A 字吊架 + 行星发动机巨环 + 雪原雾雪」世界，再用 `render_we3.py` 渲 12 张 1280×720 静帧和 144 帧 12.0 s 动画，最后 `validate_we3.py` 做 102 项断言 + GLB 复导入（`WE3_VALIDATE_OK checks=102 failures=0`）。

## 1. 文件

```text
blender-wandering-earth3/
├── scripts/
│   ├── we3_common.py      Geo 累加器（box/beam/cyl/ring_band/annulus_flat/quad/tri）、噪声、材质工厂（Principled/Emission/径向雾片/雪地噪声）
│   ├── build_we3.py       场景构建：地形/穹顶/发射塔/吊架/巨环/车辆/道路/飞行器/雪/雾/世界/灯光/相机/合成器/GLB 导出 + 22 项构建断言 → WE3_REPLICA_OK
│   ├── render_we3.py      渲染：12 静帧 + 144 帧动画（/tmp/we3_frames），记录耗时 JSON；--only test 出 17 张 640×360 低清构图帧
│   ├── make_media.py      ffmpeg MP4（12 fps/1280×720/H.264/crf18）+ GIF（自适应 ≤8MB）+ contact sheet + README 副本 + 本地对比图
│   └── validate_we3.py    .blend 断言 + GLB 复导入 + 文件/媒体/文档/README 链接断言 → WE3_VALIDATE_OK
├── wandering_earth3.blend / wandering_earth3.glb
├── renders/               12 张 1280×720 PNG + we3_12s.mp4 + we3_12s.gif + contact_sheet(.png / _25pct.png)
├── docs/                  shots/（README 用 7 张 1280×720 副本）、参考拆解.md、TECH.md、迭代记录.md、复刻来源与效果对照.md
└── logs/                  build.log / build_report.json / render_stills.log / render_video.log / render_times_*.json / validate.log / media_report.json
```

## 2. 世界布局（米，Z-up；相机朝 +Y）

| 资产 | 位置 / 尺寸（实测） | 说明 |
| --- | --- | --- |
| 03 穹顶 `Dome_Panels` | 圆心 (−75, 60, 46)，**R=23 m**（直径 46 m） | 二十面体细分 4 = **1280 三角面板**；每片朝质心内缩 4.5% 后归一化到 R，露出内部 `Dome_Core`（R×0.982，深灰 `#4b5860`）形成分格缝 |
| `Dome_Text` | 球面法向 `(0.30,−0.95,0.06)` 朝南偏东；字高 7.6 m，宽度 **9.71 m** | Bfont → MESH，逐顶点按球面包裹到 R+0.32；副标 `PLANETARY ENGINE 03 UEG` 字高 0.85 m；1013 faces |
| `Dome_Platform` | 甲板 32×32×2 m，顶面 z=23；4 立柱 3.4×3.4×21 m @ (±11,±11)；X 撑；设备箱 5 个；桅杆；引桥 + L 平台（塔前 64×16 m @ z=21.2，引桥 7×40 m） | 塔前平台上有 1 台履带车 |
| 发射塔 `Tower_Truss` | 中心 (−175, 115)，脚 14.8×14.8 m，**高 96 m**（含顶帽/吊臂到 ~115 m） | 4 根 1.7 m 立柱 + 12 层（每 7.3 m）横梁 + 每面 X 斜撑；3 层 24×24 m 平台 @ z=38/62/84 带栏杆；顶帽 + 吊臂（伸到 +13.5,+5,+117.5）+ 3 组垂缆吊钩；2,420 tris |
| `Tower_Lights` | 13 颗红航标（0.9³）+ 18 颗白工作灯 | 纯 Emission 材质（红 7.5 / 冷白 4.2），配 EEVEE Bloom |
| `Crane_AFrame` | 中心 (−75, 245)，高 44 m，跨 11.2 m，前伸臂 25 m | 两榀 A 架 + 每腿 3 段交叉格构 + 顶部横梁 + 机房 11.5×6.5×4.6 + 配重 + 前臂 + 后拉杆 + 缆索 + 吊钩；整体绕 Z 旋转 32° 以在 3/4 视角读出 A 形；648 tris + 6 红 1 冷白灯 |
| 行星发动机巨环 `Ring_Wall/Ribs/Crown/OuterWall` | 圆心 **(20, 900)**；内壁 r **350→362**、高 **92 m**；齿冠 r 350→420（120 根 **8 m 高**齿肋）；环沿 420→432；外壁 r 426→436（120 外肋，4 排灯）；地形雪堤 r 436→478→610 | 内壁 192 段 + 120 竖肋（2.6×1.7×86 m）+ 6 道水平凸带（z=15,28,41,54,67,80）+ 顶部亮边；`Ring_Crown` = 环冠平台 + 120 齿肋 + 暗色槽 |
| `Ring_Lights` | **2080 个 quad**：内壁 6 排×240（z=18.5..84.5，r=348.45 朝内）+ 外壁 4 排×160（z=24/42/60/78，r=439 朝外） | 每 5–6 颗混 1 颗冷白，其余暖白；quad 0.62–0.72 m 见方；Emission 5.5 / 4.2 + Bloom |
| `Ring_Towers` / `Ring_TowerLights` | **26 座独石塔** @ r=312±6：11×15 m 底，高 **58–86 m** + 顶帽 + 底座 + 内侧面 2 条竖肋；顶部灯块 2.0³ + 2 条竖缝灯带；**8 座门墩** 10×22×94 m @ r=346 | 1,656 + 1,032 tris |
| `Crater_Core` | 环心双圆盘 r=128（`#4f5e65`）+ r=128→175（`#84949a`），z≈1.3 m | 顶视/斜俯视时的「暗核」，对应原片环心深色雾眼 |
| `Vehicles` / `Crawlers` / `Roads` | 车辆：环底散布 78 + 环形车道 22 + 平原 34（每辆 = 车体 + 舱盖两盒，5 种配色）；履带车 ×2（22×7×5 m，黄 `#c39a35`）；道路 6 条贴地条带（采样 `terrain_h`） | `Vehicles` 3,168 tris；`Crawlers` 272 tris；`Roads` 358 tris |
| `Terrain_Near` / `Terrain_Far` | 近景 x[−520,520]·y[−420,1420]，140×236 网格（**65,330 tris**）；远景 5.8×6.1 km，145×153 网格（跳过近景矩形 → 41,616 tris） | 高度函数 `terrain_h()`：fbm 起伏 ±3.2 m + 北侧山脊（y>1480，最高 ~330 m）+ 东西侧山脊（|x|>560）+ 西侧前景雪脊（−262,−15，+17 m）+ 环内压平（|r−圆心|<335..360）+ 环外雪堤；**按坡度分材质**（法线 z<0.80 → 岩石 `#3d484e`，否则雪地） |
| `Aircraft_×6` | 翼展 13.5 m 倾转旋翼机（机身 + 翼 + 2 旋翼舱 + 尾翼 + 红灯），z 128–192 m，x 速度 ±40–70 m/12 s 线性 | 6 个独立对象（为动画），每个 88 tris |
| `SnowField_×6` | 共 **2550** 片拉长菱形 quad（10% 大拉丝 L 1.5–2.6 m × W 0.16–0.26；其余 L 0.32–0.75 × W 0.09–0.15），分 6 个体积场沿相机路径分布；整体 12 s 线性位移 (dx 4–8, dy 0–2, dz −14/−15) | 纯 Emission 灰白 `#e1e8ea` × 0.95；`fc.extrapolation='LINEAR'` |
| `Mist_×13` | 13 张水平雾片（A 段 7 张、B 段 6 张），尺寸 250–560 m，z 13–52 m | 专用材质量产 `make_mist_mat()`：Generated 坐标 → 径向渐变(0.22→0.88) × Noise ColorRamp(0.30→0.66) × alpha_max(0.38–0.78)，Emission(`#97a6ac`–`#d7dfe2`) 与 Transparent BSDF 用 Mix Shader，`blend_method='BLEND'`、`shadow_method='NONE'` |

**对象统计（实测 `logs/build_report.json`）**：62 objects / 48 meshes / 33 materials / **155,023 tris** / images **0** / fonts 1（Bfont）。`.blend` 2.73 MB，`.glb` 4.00 MB（17 个不透明 hero 网格）。

## 3. 材质（全部节点程序化）

| 材质 | 参数 | 用于 |
| --- | --- | --- |
| `MAT_TerrainSnow` | Noise(scale 0.022, detail 4) → ColorRamp `#93a1a7`↔`#cfd6d8`；rough 0.82 | 地形雪面 |
| `MAT_Rock` `#3d484e` rough 0.9 | 地形陡坡（法线 z<0.80） |
| `MAT_IceDark` `#4e5c63` rough 0.8 | 备用（未直接用于最终环，环外壁用钢） |
| `MAT_SteelDark/Mid/Light` | `#2b353a`（metal 0.65）/ `#46545b`（0.55）/ `#7c8a91`（0.35），rough 0.5–0.55 | 桁架、环、独石塔、门墩 |
| `MAT_DomePanel` `#c5cdd0` rough 0.42 metal 0.12 / `MAT_DomeCore` `#4b5860` / `MAT_TextDark` `#14191b` | 穹顶面板 / 内球 / 字 |
| `MAT_MachineryYellow` `#c39a35` / `Orange` `#b25a2a` / `VehicleGray` `#5b676d` / `VehicleWhite` `#aab4b8` / `TrackDark` `#3a444a` | 履带车 / 车辆 / 道路 |
| `MAT_CraterCoreDark/Mid` `#4f5e65` / `#84949a` | 环心暗核 |
| `MAT_EmitWarm` `#fff2d8`×5.5 / `Cool` `#d9efff`×4.2 / `Red` `#ff2a1c`×7.5 / `Snowflake` `#e1e8ea`×0.95 | 纯 Emission（不经深度雾） |
| `MAT_Mist_*` ×13 | 见上 |

**深度雾（核心做法）**：EEVEE Legacy 没有距离雾，这里用 `ShaderNodeCameraData → View Z Depth` 在每个不透明材质的 Principled `Base Color` 前插一个 MixRGB：`fac = clamp((z−start)/(end−start),0,1)^0.72 × 0.88`，混入雾色 `(0.40,0.47,0.50)`。普通材质 start=70/end=1500，地形 120/1900。自发光与雾片不接雾（灯点保持通透）。实测有效（远山/环墙随距离变灰白）。

## 4. 灯光 / 世界 / 色彩

- 世界 `WE3_OvercastSky`：TexCoord.Generated.Z → MapRange(−0.06..0.55) → ColorRamp `#bcc8cc`(地平) → `#87969d`(0.40) → `#56666f`(天顶)，Strength 0.92。
- Sun：`Sun_Key` 2.3（自 (−0.55,−0.42,0.72)，angle 12°，投影开）；`Sun_Fill` 0.55（反向，无影）；`Sun_Rim` 0.7（北侧，无影）。
- 色彩管理：**Filmic + High Contrast**，gamma 1.0，曝光由合成器节点控制。
- 合成器：`Render Layers → Exposure → Composite`，Exposure 关键帧 `f0 0.0 → f24 −0.10 → f44 −0.22 → f62 −0.38 → f83 −0.52 ｜ f84 −0.30 → f110 −0.46 → f143 −0.60`（对齐原片从 `#7e898c` 压暗到 `#3b4549`）。
- EEVEE：Bloom on（threshold 0.9 / knee 0.5 / radius 6 / intensity 0.09）、GTAO on（distance 6）、SSR off、软阴影、shadow cascade 2048。

## 5. 相机与时间线（12 fps，帧 0–143 = 12.0 s）

- 动画相机用 **Track To 约束 + 动画 Target 空物体**（不叠加父子动画，避免轨道错位）。
- 时间线标记绑定相机：`shotA`@f0 → **CamA**；`shotB`@f84（7.0 s）→ **CamB**（硬切，对齐原片 13.8 s 切点）。注意：渲染单帧时标记帧会覆盖 `scene.camera`，`render_we3.py` 在渲染额外机位时临时解绑标记相机。
- **CamA**（lens 30 mm 恒定，9 个关键帧）：

| 帧 | 时间 | 位置 | 注视 | 画面 |
| --- | --- | --- | --- | --- |
| 0 | 0.0 s | (−35,−165,42) | (−90,70,42) | 雾中 03 穹顶远景（中右 54%）、发射塔左（27%）、环壁在地平线右后 |
| 14 | 1.17 s | (−30,−100,46) | (−100,76,43) | 推进 |
| 24 | 2.0 s | (−28,−35,50) | (−128,85,44) | 穹顶右前景大特写 + 塔左 + 吊架中右 |
| 34 | 2.83 s | (−60,−6,55) | (−152,122,46) | 穹顶滑出右下、塔近占左 |
| 44 | 3.67 s | (−105,20,62) | (−165,175,44) | 塔左 1/3 + 黄履带车 + 吊架 + 巨环外壁 |
| 54 | 4.5 s | (−106,55,68) | (−150,240,48) | 塔出画左缘、吊架居中、巨环渐满 |
| 64 | 5.33 s | (−100,90,74) | (−120,300,50) | 巨环外壁 + 雪原 |
| 74 | 6.17 s | (−92,120,80) | (−80,360,48) | 同上推进 |
| 83 | 6.92 s | (−80,150,86) | (−45,420,46) | 环外壁占 44% 画高（灯点 4 排 + 齿冠） |

- **CamB**（lens 28 mm，3 个关键帧，帧 84–143）：(10,760,104)→(8,850,96)→(6,940,88)，注视 (10,1040,46)→(12,1110,45)→(14,1180,44)。环内壁 + 6 排点灯 + 独石塔列 + 门墩 + 环形车道 + 车队 + 风雪。
- **静帧机位**（不绑定标记）：`CamOblique` (20,430,480)→(20,900,25) 24 mm；`CamTop` (20,900,1250) 竖直向下 36 mm；`CamDome` (14,−40,50)→(−71,60,47) 48 mm（帧 24）；`CamTower` (−62,−12,40)→(−168,112,55) 34 mm（帧 44）；`CamCrater` (−20,590,150)→(40,1120,25) 24 mm（帧 84）。

## 6. 渲染参数与耗时（实测）

- 静帧：1280×720，EEVEE `taa_render_samples=16`，PNG（RGB，compression 60）。
  - 首帧含 shader 编译：**15.99 s**（第一次运行）/ **82.69 s**（第二次运行，机器有并发负载）；其余 11 张 **3.28–4.62 s/张**（`logs/render_times_stills.json`）。总 61.9 s（第一次）/ 126.6 s（第二次）。
- 动画：144 帧 1280×720 JPEG q92，`taa_render_samples=8`，帧 0 含编译 **30.55 s**，其余 **1.54–3.6 s/帧**；**总 342.62 s，均 2.379 s/帧**（`logs/render_times_video.json`）。
- 媒体（`logs/media_report.json`）：MP4 **5,603,505 B** / 12.0 s / 1280×720 / 12 fps / H.264 crf18 / 无音轨；GIF **6,509,386 B** / 12.0 s / 10 fps / 480 px 宽 / 96 色（自适应降档：640 px/128 色 12.04 MB、560 px/112 色 9.17 MB 均超 8 MB 门槛 → 480 px/96 色 6.51 MB）；`contact_sheet.png` 2,950,390 B（2560×1080，4×3）；本地对比图 `/tmp/wandering_earth3_ref/compare_local.jpg` 463,901 B（不入库）。

## 7. 复跑

```bash
cd blender-wandering-earth3
B=/Applications/Blender.app/Contents/MacOS/Blender

# 1) 构建 .blend + .glb + 22 项构建断言（4–16 s）
$B -b -P scripts/build_we3.py > logs/build.log 2>&1
grep -E "WE3_BUILD|WE3_REPLICA" logs/build.log      # WE3_REPLICA_OK checks=22 failures=0

# 2)（可选）低清构图检查：17 张 640×360 → /tmp/we3_test
$B -b -P scripts/render_we3.py -- --only test > logs/test_render.log 2>&1

# 3) 12 张 1280×720 静帧（~1–2 min）
$B -b -P scripts/render_we3.py -- --only stills > logs/render_stills.log 2>&1

# 4) 144 帧动画（~7–8 min）→ /tmp/we3_frames
$B -b -P scripts/render_we3.py -- --only video > logs/render_video.log 2>&1

# 5) MP4 + GIF + contact sheet + 本地对比图
python3 scripts/make_media.py

# 6) 断言 + GLB 复导入
$B -b -P scripts/validate_we3.py > logs/validate.log 2>&1
grep WE3_VALIDATE logs/validate.log                 # WE3_VALIDATE_OK checks=N failures=0
```

## 8. 坑（按实际踩坑顺序）

1. **bmesh 二十面体细分级别**：`bmesh.ops.create_icosphere(subdivisions=3)` 只有 320 面（OpenGL 口径 20×4²），要 **subdivisions=4** 才是 1280 面；一开始断言按 1280 写直接失败，改 4 后通过。
2. **背景模式 `bpy.context.depsgraph` 不存在**：`-b` 下取 depsgraph 直接 AttributeError，本工程不需要它，删掉即可。
3. **标记相机绑定会覆盖 `scene.camera`**：带相机绑定的时间线标记在渲染该帧时覆盖手动设的相机，导致 3 个额外机位全渲成 CamB 画面；修法：渲额外机位前临时 `marker.camera=None`，渲完恢复。
4. **雾片「看不见」不是材质坏了**：第一次雾片贴在 z=7–9 m 且径向衰减从中心 0.05 才开始，镜头俯角只有 −8°~0°，近处地面看不到；把雾片抬高到 13–52 m、径向渐变改为 0.22→0.88、贴到相机起幅正前方后才可见（用「把 Emission 涂红」的调试渲染确认材质链路）。
5. **EEVEE Legacy 没有体积雾/距离雾**：试过 Mist pass 合成，但 BLEND 透明物体不写深度会让雪片/雾片像素被误判为最远；改用材质内 `CameraData.View Z Depth` 混色（只挂在 Principled 材质上，Emission 不挂）→ 远山/环壁自动变灰。
6. **环外壁最初是 56° 大斜坡**：远看是一整块蓝色平板（像墙不像环）；改成竖直带肋外壁 + 雪堤埋脚 + 4 排外壁灯点 + 齿冠齿肋高出环沿 4.5 m 后才有原片「齿轮冠 + 灯海」的读感。
7. **相机穿越环沿会撞上齿肋**：把 Shot A 改为始终在环外（y≤150）以中远景看环壁，Shot B 直接在环内起飞（y 760→940），避免低空掠过 8 m 齿肋的穿帮。
8. **穹顶分格缝太黑**：面板内缩 9.5% + 近黑内球时像黑色铁丝网；改内缩 4.5% + 内球 `#4b5860` + 面板 `#c5cdd0` 后才是原片的浅灰分格。
9. **「03」文字与副标重叠**：副标 offset 从 −4.3 改到 −5.0、字高 0.95→0.85。
10. **极坐标 quad 朝向**：灯点 quad 若按内壁逆时针排布法线朝外，EEVEE 双面渲染仍可见，但外壁灯点用反向排布确保朝外、避免被内壁遮挡排序影响。
11. **天光过曝**：初版 High-key 亮灰画面雪面糊成一片；世界强度 0.92 + 主光 2.3 + Filmic High Contrast + 曝光斜坡 0→−0.60 EV 后接近原片的冷灰蓝。
12. **磁盘紧张**（/tmp 分区剩 1.3 GiB）：动画帧用 JPEG q92（约 150–300 KB/帧，144 帧共 ~30 MB），参考视频/抽帧只放 `/tmp/wandering_earth3_ref`。
13. **单机多 worker 抢 CPU**：同一静帧首帧耗时从 16.0 s 波动到 82.7 s（shader 编译 + 负载），耗时报告保留两次实测值。

## 9. 复用 / 新做

- **复用（tech_refs）**：
  - `docs/Blender-Godot-FX-pipeline.md`（GT-S01 的 Blender 3.4.1 侧）：headless `bpy` 构建 → `.blend` → 渲染 → ffmpeg 封装流程；GLB 导出 `export_yup=True`、`export_apply=True`（静态网格）、`frame_start=0`；「3.4.1 EEVEE Legacy 可用、4.2 EEVEE Next 在 Intel HD 6000 崩溃」的版本结论。
  - `game-tech/INDEX.md` → GT-S01（Procedural Blender → GLB 管线与复导入断言）、GT-T01（任务/README 媒体/断言交付纪律）。本任务为纯 Blender 渲染，不涉及 Godot 运行时，因此不引 Godot 渲染条目。
  - 同仓库 `blender-wukong/`（程序化 Blender + EEVEE 渲染脚本结构、`render.sh` 的 MP4/GIF 封装）、`blender-anime-sister/`（静帧/耗时 JSON/断言脚本/README 结构）。
  - Skills：`gamedev-router`（路由）→ `create-game-assets`（资产清单/许可/QA 门禁）→ `camera-systems`（运镜/相机关键帧/平滑与构图）。
- **asset_ids**：`[]`（无共享资产库条目；全程序化原创）。
- **真新做**：全部 62 个对象/155,023 tris 的几何生成器（`Geo` 累加器 + 12 个构建函数）、33 个程序化材质、Camera Data 深度雾、径向噪声雾片材质、曝光斜坡合成器、7 个相机位与 12 s 两段式时间线、3 个新脚本 + 2 个文档/媒体脚本、参考拆解与对照文档。
- **未复用**：未使用 Tripo、未使用任何生成式模型、未复制任何已有项目代码（仅沿用流程与约定）。

## 10. 已知限制 / 下一步

- 画面风格是「程序化中低模 + 大气」而非原片影视级写实：几何棱角（远山、独石塔）偏硬，材质细节（面板铆接、管线、积雪贴地）少。
- S4–S6 的下坠动画、S7–S10（地球弧线、青色光球、标题）未复刻；主镜头 S1–S3 为 12 s、对齐原片 0–11.9 s 的节奏但做了两处简化：S1→S2 的连续横移合并成 9 关键帧连续轨迹；Cut 点由原片 13.8 s（相对 6.7 s）移到 7.0 s。
- 雾是平面片非体积雾、雪是静态场线性下落非粒子模拟（EEVEE Legacy 性能/稳定性取舍）。
- 本任务角色是 game-artist：以上为**实现者自测**（构建/渲染/断言），独立 QA/美术复评未进行（应按流程另派 `game-qa-lead` / `game-art-director`）。
