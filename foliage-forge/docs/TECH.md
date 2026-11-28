# Foliage Forge · 技术说明

版本：1.0（2026-11-29）
目标：在浏览器里做“一键、参数化、可导出、可进 Godot”的风格化植物生成器；净室原创，不复用参考工具的非商业代码或资产。

---

## 1. 架构

```
index.html / styles.css
   │
   └─ src/main.js ──────────────── UI、相机、场景、后处理、画廊、导出接线
        ├─ generator.js ────────── 4 类生成器 + 预设 + schema + LOD + 高度归一化
        │    ├─ geometry.js ────── 管状枝 / 叶卡 / 草叶 / 花 / 凸包岩石 / accumulator
        │    ├─ materials.js ───── MeshToonMaterial、色板、风动 inject、导出材质转换
        │    ├─ rng.js ─────────── mulberry32 + 独立结构/细节随机流
        │    └─ color.js ───────── sRGB HSL 调色、叶/花/岩/树皮调色板
        ├─ exporter.js ─────────── GLTFExporter（合并/分部件）+ JSON
        └─ vendor/ ─────────────── three.js r180、GLTFExporter、OrbitControls、
                                    ConvexGeometry、ConvexHull（均 MIT）
```

- 无打包步骤。`<script type="importmap">` 把 `three` 映射到 `vendor/three.module.js`，addons 映射到 `vendor/addons/`。
- 无运行时网络请求：不加载外部字体/贴图/CDN。
- WebGL2-only；构造 `WebGLRenderer` 失败时显示降级面板（`#fallback`）。

---

## 2. 程序化生成

所有几何均为 **非索引三角形**（flat normals），便于低模观感与 GLB 直出；所有随机由种子驱动。

### 2.1 分枝树（tree）

- **骨架**：主干 4 段；`levels` 控制总层级。主干上按 0.5 / 0.75 / 1.0 高度放置 2–3 个**侧枝层**，再从主干顶部生成一根偏上的 **leader**，避免单一对称分叉造成的“烛台”形。
- **分叉**：侧枝/leader 之后每层 2–3 个孩子；方向绕父方向旋转 `branchAngle`，并加入向上偏置（垂柳为向下）。
- **弯曲**：每段加入与 `bend` 成正比的随机扰动；`weep=1` 的预设（垂柳）累积向下弯曲，叶方向也更下垂。
- **随机流分离**：`structRng = hash(seed ^ 0x51ed270b)` 管骨架；`detailRng = hash(seed ^ 0x9e3779b9)` 管叶/花。LOD 只改细节，不改变骨架。
- **叶簇**：在终止枝端与层级末端生成叶簇；每簇叶数 `(12 + 叶密度×22) × leafFactor × 权重`，位置在枝端 ±0.9×叶大小内，方向沿枝方向加随机横向偏移。
- **花**：`flowerAmount>0` 时有概率在端点点缀 1–3 朵星花（树也可开花，作为额外参数组合）。
- **管线**：每层枝干分别合并成 `Trunk` / `Branch_L1..L4`；三种叶色分别合并为 `Leaves_A/B/C`。
- **高度归一化**：构建后按包围盒等比缩放到 `params.height`（保留宽高比），并同步更新风动 uniform 的 `uWindHeight`。

### 2.2 竹 / 草（bamboo）

**竹形（style=bamboo）**
- `culms` 根竹秆，根部撒在半径约 `0.2 + height×0.13` 的圆盘内；每根有轻微倾斜和二次弯曲。
- 每根 `nodes` 节；节间用短管做出更深色的节环（半径 ×1.24、宽 ±0.03 m）。
- 上部 30% 起每节 1–3 条**细枝**；枝端生成 3–8 片长/窄叶卡（叶面朝向随机，带外展/下垂）。
- 顶部额外一圈“冠叶”与一个可选的小穗（`flowerAmount`，用窄粒卡）。
- 竹秆半径 = `thickness × 0.52`，`thickness` 更接近“直径”语义，避免竹秆过粗。

**草形（style=grass）**
- `culms` 作为草叶数；基部分布更宽（`0.24 + height×0.4`），叶长在 0.5–1.08 倍株高之间变化。
- 每片叶是一张弯曲收尖的带状几何；另加 16–34 张更宽的低位 **rosette** 叶，补充剪影。
- 穗：每根 `flowerAmount` 选择一定概率的草尖生成 16–24 个窄粒叶卡组成羽状穗，并加细支撑秆。
- LOD 只减少叶/穗的数量和枝管径向段；骨架保持一致。

### 2.3 灌木 / 花（bush）

- `stems` 根主枝从中心向外扇形生长，倾斜角由 `branchAngle` 决定；每根在 42% / 68% 高度分 2 条侧枝。
- 叶片沿主枝与侧枝的上部节点成簇分布（每点 3–10 片），使灌木呈团状。
- **花型**：
  - `cluster` 绣球：每个花点 7–12 朵小花按半球分布，每朵 5 瓣 + 花心，形成球状花团；
  - `star` 星花：2–4 朵平面五瓣花；
  - `bell` 铃花：3–5 个向下悬垂的低模铃形（5 边形分环 + 花心）。
- 花器按 2 个花瓣材质 + 1 个花心材质合并，颜色来自 `flowerColor` 的离散色阶。

### 2.4 岩石 / 地被（rock）

- 岩石不是 lathe/球体，而是 **凸包**：在若干“腰带”和“峰点”上采样 20–30 个带抖动的点（底面、低腰、中腰、上腰、顶部、离群点），调用 three.js 的 `ConvexHull`（MIT addon）生成平整切面。`cuts` 控制采样扇区数，直接决定切面数量。
- **苔藓**：
  - 对朝上面（法线 y>0.04）按 `moss` 概率覆盖整面（缩小 0.97）或 2–4 个局部小三角（缩小 0.60–0.95），沿法线偏移 9–15 mm；
  - 另在真实朝上三角面的重心上生成少量苔藓小叶簇；
- **积雪**：朝上面（法线 y>0.28）按 `snow` 概率整面覆盖白色层，偏移 8–12 mm。
- **地被**：岩石基部 8–38 个草丛，每丛 3–5 片草叶 + 1–2 张宽叶，另按 `flowerAmount` 点缀小星花。
- **碎石**：2–4 个更小的凸包；LOD2 不生成碎石。
- 整体高度归一化到 `params.size`（含地被时可能有约 1% 的包围盒偏差）。

### 2.5 叶卡与花几何

- 叶卡：6 个三角形组成的尖椭圆，带中脊折角与轻微纵向弯曲；非索引、双面材质。
- 草叶：沿 +Y 的带状收尖网格，带曲率；宽高独立缩放。
- 星花：5 个菱瓣 + 中心凸台；铃花：4 圈五边形环组成的倒钟形。
- 所有部件通过 `createAccumulator()` 直接写入位置数组，避免为每片叶子创建 `BufferGeometry`；最后一次性生成合并几何并计算平直法线。这是保证 6k–15k 三角面仍能快速重建的关键。

---

## 3. 风格化管线

| 元素 | 实现 |
| --- | --- |
| 低模 | 全部非索引三角面 + 平直法线；管状枝径向 3–6 段 |
| 色彩量化 | 叶色 3 阶、花色 2 阶 + 花心；岩石/苔/雪为独立材质 |
| Toon | `MeshToonMaterial` + 4 像素 `DataTexture` 色阶（148/198/234/255，Nearest） |
| 光照 | Hemisphere + 暖色主光（阴影）+ 冷色补光 + 轮廓光；PCFSoft 阴影 1024² |
| 描边 | 全屏后处理：渲染到带深度纹理的 `WebGLRenderTarget`，8 邻域相对深度差 `smoothstep(0.01, 0.045)`，混入深绿色；不写入 GLB |
| 背景 | 天穹 Shader 渐变 + 花粉 Points + 舞台圆盘 + 背景草/石（不属于导出资产） |
| 色域 | 场景线性渲染 → 后处理手写 sRGB 转换（`lin2srgb`）；不使用 tone mapping，保持平涂颜色 |

后处理管线：

```
scene → WebGLRenderTarget(color + DepthTexture, samples=0)
      → fullscreen quad (depth edge + vignette + dither + lin2srgb)
      → canvas
```

关闭描边时 `uStrength=0`，仍走同一后处理路径，保证画面一致。

---

## 4. LOD

- **LOD0**：管径向 6（树）/5（竹草灌木），叶系数 1.0，花系数 1.0，全部地被/碎石。
- **LOD1**：径向 5/4，叶系数 0.55，叶尺寸 ×1.16，花系数 0.5。
- **LOD2**：径向 4/3，叶系数 0.22，叶尺寸 ×1.42，花系数 0.12，竹枝 1 条，岩石无碎石。
- 自动 LOD：相机距离 / 植物高度比 > 3.4 → LOD1，> 6.4 → LOD2；重建时保持相机。
- 实测（春榉，seed 10241）：LOD0 **6,432** / LOD1 **4,154** / LOD2 **2,308** tris。

---

## 5. 风动

- 每个 toon 材质用 `onBeforeCompile` 注入顶点位移；统一 uniform `uTime`、`uWindStrength`、`uWindHeight`。
- 位移权重 `pow(clamp(y / height), 1.55)`，在世界（植株局部）高度越高摆动越大；叶材质额外有高频 flutter。
- 风动只在预览渲染器生效；GLTFExporter 导出的是原始 `MeshStandardMaterial`，不含注入的 shader。
- 拖动风动滑块只更新风动强度，不重建几何。

---

## 6. 导出（GLB / JSON）

- 预览材质为 `MeshToonMaterial`；导出前 `toExportMaterial()` 转成 `MeshStandardMaterial`（保留颜色、`side`、名称、平直法线，roughness .86）。
- **合并**：按材质把多个网格的 position/normal 合并到一个 `BufferGeometry`，用 group 区段 + material 数组输出；GLTFExporter 产出 **1 个 Mesh、4–9 个 primitive/surface**。
- **分部件**：按原 Mesh 名创建扁平节点（`Trunk`、`Leaves_A`…），保持语义。
- 叶片材质 `doubleSided: true`；其他面材质单面。
- 无纹理、无 UV、无顶点色、无骨骼、无动画；GLB 是标准 glTF 2.0。
- 高度归一化在构建阶段直接烘焙到几何，因此导出根节点 scale=1.0。
- GLTFExporter 使用 `{ binary:true, onlyVisible:true }`；导出当前 LOD；风向/描边/粒子/地面不导出。
- JSON 由 `exportJSON(state)` 生成，包含 format、type、preset、seed、lod、完整 params、stats、时间戳。

GLB 实测（headless Playwright 导出 → 文件解析）：

| 样例 | 合并 | 分部件 | 节点/材质 |
| --- | --- | --- | --- |
| tree 6,432 tris | 504,464 B | 468,996 B | merged: 2 nodes/4 prims；parts: 8 nodes |
| bamboo 4,746 tris | 373,372 B | 346,456 B | 5 个部件 |
| bush 6,672 tris | 524,564 B | 486,976 B | 7 个材质 |
| rock 1,462 tris | 118,976 B | 114,764 B | 9 个材质 |

Blender 4.2.9 LTS 与 Godot 4.6 均成功导入：

- Blender：1 个对象（合并）/5 个对象（分部件），材质完整，无 UV / 无颜色属性，包围盒尺寸与参数一致。
- Godot 4.6 GL Compatibility：见 `validation/godot-check.txt`；tree 1 Mesh/4 surfaces/2.9 m，bamboo 5 Mesh/5 surfaces/2.4 m，bush 1 Mesh/7 surfaces/1.0 m。**无 UV**（色板材质），doubleSided 叶片正常显示。

---

## 7. 性能

测试机：macOS，Intel HD Graphics 6000（ANGLE OpenGL 4.1），Chromium（Playwright），1280×720 / 1920×1080，deviceScaleFactor 1。

| 条件 | 分辨率 | FPS |
| --- | --- | --- |
| Headful Chrome，VSync 开 | 1280×720 | **60** |
| Headful Chrome，VSync 开 | 1920×1080 | **60** |
| Headful，`--disable-frame-rate-limit --disable-gpu-vsync` | 1280×720 | 中位 **242**（mean 246.5） |
| Headful，关垂直同步 | 1920×1080 | 中位 **116**（mean 145.7） |
| Headless Chromium（CI/合成器路径） | 1280×720 | 约 24（21–32） |
| Headless Chromium | 1920×1080 | 约 25–27 |

- 场景（含装饰）draw calls ≈ 24；植物本身 5–11 个 mesh、1.4k–15.4k tris。
- 重建：约 60–140 ms（几何构建 + 重建首帧）；滑块以 rAF 合并更新。
- 性能杠杆：LOD、描边开关、阴影贴图 1024²、无纹理、实例化背景草/石、避免逐叶 BufferGeometry。
- 无头 Chromium 的合成器路径显著慢于 headful 真实窗口，因此回归和交付分别记录了两种口径。

---

## 8. 测试

- `tests/verify.mjs`：Playwright 全流程 45 项：WebGL2、四类 × 三预设、DOM 滑块参数、随机、生成、LOD 递减、自动 LOD、描边、画廊、GLB 合并/分部件、GLB 结构解析、JSON、1920×1080 / 1080×1920 截图、无头 FPS、视频生成、console 0 error。
- `tests/fps-headful.mjs`：headful 实际 GPU、关垂直同步的 FPS 记录。
- `tests/capture-media.mjs` / `tests/capture-video.mjs`：headful 60 FPS 截图与 10 s 视频。
- `tests/blender_check.py`：Blender 4.2 CLI 导入。
- `godot-preview/tools/check_import.gd`：Godot 4.6 headless 网格/材质/UV/尺度检查。
- 证据目录：`validation/`（报告、截图、导入日志、FPS）。临时 webm 转码后已清理。

---

## 9. 原创边界与许可

- 参考视频与 `koerye/foliage-mass-prototype` 只用于功能层调研；该参考工具为 **Non-Commercial Software License**，其代码、资产、预设、UI、品牌没有被复制、下载后嵌入或再分发。
- 本项目的算法、预设名、参数集、UI、色板、几何均原创；没有使用任何参考工具的截图/模型/贴图。
- three.js r180 及其 addons 为 MIT（`vendor/LICENSE-three.txt`，署名见 `CREDITS.md`）。
- 无运行时外部依赖 / CDN / 付费服务。

---

## 10. 已知限制与后续

- 不提供 WebGL1 / Canvas / 服务端回退；无 WebGL2 时只显示说明。
- 无贴图 / UV；需要贴图的用户需在 DCC 中补 UV。
- 风动、描边、粒子不导出；Godot 预览使用 PBR 材质，与网页 toon 外观略有差异。
- 单株生成器；没有森林散布、笔刷、地形适配或生态规则。
- 岩石苔藓/雪是几何叠加，不可通过贴图控制形状；苔藓小斑块由随机种子决定。
- 后续可做：叶卡 alpha 纹理、叶簇 billboard、季节色板、森林笔刷、Godot 风动 shader 模板、更多花型。
