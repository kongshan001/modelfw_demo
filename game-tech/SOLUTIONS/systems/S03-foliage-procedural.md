# GT-S03 · Foliage Forge：程序化植被 / LOD / GLB 导出

- 领域：systems · 程序化资产 / 植被
- 工具/版本：three.js **r180**（本地 vendor，MIT）、Blender 4.2（导入检查）、Godot 4.6（导入检查）、Chromium/Playwright
- 来源任务：T-20261129-001（done）
- 状态：**已验证**（45/45 Web 检查；headful 58–60 FPS；GLB/JSON/Blender/Godot 导入）
- 适用：浏览器内一键生成风格化树/竹/灌木/草/花/岩石；参数/预设/随机/实时预览/LOD0–2/GLB 导出；可进 Godot 的低模植被。
- 不适用：需要贴图/UV/风动/描边写入 GLB（这些只在预览，不导出）；需要森林散布/生态/地形适配；WebGL1/无 WebGL2 环境。

## 1. 问题

风格化植被资产常见问题：手工建模慢；不同树种/灌木/草/岩石的生成器割裂；LOD 与导出格式不统一；参考工具是非商业许可，不能复制代码/资产/预设。需要一套**净室原创、参数化、可导出、可验证**的生成器。

## 2. 方案 / 公式 / 参数

### 2.1 架构

```text
index.html / styles.css
└─ src/main.js（UI/相机/场景/后处理/画廊/导出）
   ├─ generator.js（4 类生成器 + 预设 + schema + LOD + 高度归一化）
   │  ├─ geometry.js（管状枝/叶卡/草叶/花/凸包岩石/accumulator）
   │  ├─ materials.js（MeshToonMaterial/色板/风动 inject/导出材质）
   │  ├─ rng.js（mulberry32 + 结构/细节独立随机流）
   │  └─ color.js（sRGB HSL 调色）
   ├─ exporter.js（GLTFExporter 合并/分部件 + JSON）
   └─ vendor/（three.js r180 + addons，MIT）
```

- 无打包步骤；`<script type="importmap">` 映射 `three`/addons；无运行时网络请求（不加载外部字体/贴图/CDN）；WebGL2-only，失败显示降级面板。

### 2.2 生成器

- **树**：主干 4 段；`levels` 控制层级；主干 0.5/0.75/1.0 高度放 2–3 个侧枝层 + 顶部 leader（避免对称“烛台”形）；每层 2–3 孩子，方向绕父方向旋转 `branchAngle` + 向上偏置（垂柳向下）；每段 `bend` 扰动；`weep=1` 累积向下弯曲。
- **随机流分离**：`structRng = hash(seed ^ 0x51ed270b)` 管骨架；`detailRng = hash(seed ^ 0x9e3779b9)` 管叶/花；LOD 只改细节，不改骨架。
- **叶簇**：终止枝端/层级末端；每簇叶数 `(12 + 叶密度×22) × leafFactor × 权重`；位置 ±0.9×叶大小；方向沿枝 + 随机横向。
- **花**：`flowerAmount>0` 时端点点缀 1–3 朵星花；树也可开花。
- **合并**：每层枝干合并成 `Trunk/Branch_L1..L4`；三种叶色合并为 `Leaves_A/B/C`；高度归一化到 `params.height`（保留宽高比），同步 `uWindHeight`。
- **竹**：`culms` 根竹秆，根部半径 `0.2 + height×0.13`；每根 `nodes` 节，节间短管做节环（半径 ×1.24、宽 ±0.03m）；上部 30% 每节 1–3 细枝；枝端 3–8 片长/窄叶卡；顶部冠叶 + 可选小穗；竹秆半径 `thickness×0.52`。
- **草**：`culms` 草叶数，基部分布 `0.24 + height×0.4`；叶长 0.5–1.08 倍株高；16–34 张低位 rosette 叶补剪影；穗为 16–24 窄粒叶卡 + 细支撑秆。
- **灌木/花**：`stems` 根主枝从中心扇形；42%/68% 高度分 2 侧枝；叶沿主枝/侧枝上部成簇（每点 3–10 片）；花型 `cluster` 绣球（7–12 小花/点，5 瓣+花心）、`star` 星花（2–4 朵五瓣）、`bell` 铃花（3–5 个倒钟形）。
- **岩石**：凸包（20–30 个带抖动点：底面/低腰/中腰/上腰/顶部/离群点）+ three.js `ConvexHull`；`cuts` 控制采样扇区/切面；苔藓朝上面（法线 y>0.04）按 `moss` 概率整面/局部覆盖，偏移 9–15mm；积雪朝上面（法线 y>0.28）按 `snow` 概率整面覆盖，偏移 8–12mm；基部 8–38 草丛 + 2–4 碎石（LOD2 不生成）。
- **叶卡/花**：叶卡 6 三角尖椭圆 + 中脊折角 + 纵向弯曲；草叶沿 +Y 带状收尖；星花 5 菱瓣 + 中心凸台；铃花 4 圈五边形环倒钟形。所有部件通过 `createAccumulator()` 直接写位置数组，最后一次性合并几何/平直法线——6k–15k tri 仍快速重建。

### 2.3 风格化管线

| 元素 | 实现 |
| --- | --- |
| 低模 | 非索引三角形 + 平直法线；管状枝径向 3–6 段 |
| 色彩量化 | 叶色 3 阶、花色 2 阶 + 花心；岩石/苔/雪独立材质 |
| Toon | `MeshToonMaterial` + 4 像素 `DataTexture` 色阶（148/198/234/255，Nearest） |
| 光照 | Hemisphere + 暖主光（阴影）+ 冷补光 + 轮廓光；PCFSoft 1024² |
| 描边 | 全屏后处理：带深度纹理的 `WebGLRenderTarget`，8 邻域相对深度差 `smoothstep(0.01,0.045)`，混深绿色；**不写入 GLB** |
| 背景 | 天穹 shader + 花粉 Points + 舞台圆盘 + 背景草/石（不属于导出资产） |
| 色域 | 线性渲染 → 后处理手写 sRGB；不用 tone mapping，保持平涂 |

### 2.4 LOD / 导出

- LOD0：径向 6（树）/5（竹草灌木），叶系数 1.0，花 1.0，全部地被/碎石。
- LOD1：径向 5/4，叶 0.55，叶尺寸 ×1.16，花 0.5。
- LOD2：径向 4/3，叶 0.22，叶尺寸 ×1.42，花 0.12，竹枝 1 条，岩石无碎石。
- 自动 LOD：相机距离/植物高度比 >3.4 → LOD1，>6.4 → LOD2；重建保持相机。
- 实测（春榉，seed 10241）：LOD0 **6,432** / LOD1 **4,154** / LOD2 **2,308** tri。
- 导出 GLB（合并/分部件）+ JSON；GLB 是静态 PBR 资产；风动/描边/粒子只存在预览，不写入 GLB。

## 3. 参考实现

| 文件 | 作用 |
| --- | --- |
| [`foliage-forge/src/generator.js`](../../../foliage-forge/src/generator.js) | 4 类生成器、预设、schema、LOD、高度归一化 |
| [`foliage-forge/src/geometry.js`](../../../foliage-forge/src/geometry.js) | 管状枝/叶卡/草叶/花/凸包岩石/accumulator |
| [`foliage-forge/src/materials.js`](../../../foliage-forge/src/materials.js) | Toon 色阶、风动 inject、导出材质 |
| [`foliage-forge/src/rng.js`](../../../foliage-forge/src/rng.js) | mulberry32 + 结构/细节独立随机流 |
| [`foliage-forge/src/exporter.js`](../../../foliage-forge/src/exporter.js) | GLTFExporter 合并/分部件 + JSON |
| [`foliage-forge/src/main.js`](../../../foliage-forge/src/main.js) | UI/相机/场景/后处理/画廊/导出 |
| [`foliage-forge/tests/verify.mjs`](../../../foliage-forge/tests/verify.mjs) | 45 项 Playwright 检查 |
| [`foliage-forge/tests/blender_check.py`](../../../foliage-forge/tests/blender_check.py) | Blender 4.2 导入检查 |
| [`foliage-forge/godot-preview/tools/check_import.gd`](../../../foliage-forge/godot-preview/tools/check_import.gd) | Godot 4.6 headless 网格/材质/UV/尺度检查 |
| [`foliage-forge/docs/TECH.md`](../../../foliage-forge/docs/TECH.md) | §1–§10 架构/生成/风格/LOD/导出/性能/许可 |
| [`foliage-forge/CREDITS.md`](../../../foliage-forge/CREDITS.md) | three.js MIT / 参考边界 |

## 4. 性能与证据【事实】

| 条件 | 分辨率 | FPS | 来源 |
| --- | --- | ---: | --- |
| Headful Chrome，VSync 开 | 1280×720 | **60** | T-20261129-001 / TECH §7 |
| Headful Chrome，VSync 开 | 1920×1080 | **60** | 同上 |
| Headful，`--disable-frame-rate-limit --disable-gpu-vsync` | 1280×720 | 中位 **242**（mean 246.5） | 同上 |
| Headful，关垂直同步 | 1920×1080 | 中位 **116**（mean 145.7） | 同上 |
| Headless Chromium（CI/合成器路径） | 1280×720 | 约 24（21–32） | 同上 |
| Headless Chromium | 1920×1080 | 约 25–27 | 同上 |

- 场景（含装饰）draw calls ≈24；植物本身 5–11 mesh、1.4k–15.4k tri；重建约 60–140ms（几何 + 首帧）；滑块用 rAF 合并更新。
- 45/45 Web 检查：WebGL2、四类 × 三预设、DOM 滑块、随机、生成、LOD 递减、自动 LOD、描边、画廊、GLB 合并/分部件、GLB 结构解析、JSON、1920×1080/1080×1920 截图、无头 FPS、视频、console 0 error。
- LOD 实测：春榉 6,432 / 4,154 / 2,308 tri；Blender 4.2 导入、Godot 4.6 headless 网格/材质/UV/尺度检查通过。
- 无头 Chromium 的合成器路径显著慢于 headful 真实窗口；回归/交付分别记录两种口径。

## 5. 坑 / 限制

1. **非商业参考**：`koerye/foliage-mass-prototype` 是 **Non-Commercial Software License**；只做功能层研究，未下载/复制/改写/再分发其代码/资产/预设/UI/品牌。不要把“参考”写成“基于”。
2. **不提供 WebGL1/Canvas/服务端回退**：无 WebGL2 只显示说明。
3. **无贴图/UV**：需要贴图的用户要在 DCC 补 UV。
4. **风动/描边/粒子不导出**：GLB 是静态 PBR；Godot 预览与网页 toon 外观略有差异。
5. **单株生成器**：没有森林散布/笔刷/地形适配/生态规则。
6. **岩石苔藓/雪是几何叠加**：不可通过贴图控制形状；苔藓小斑块由种子决定。
7. **headless FPS 不代表用户体验**：以 headful 为准；CI 用 headless 只做回归。
8. **three.js r180 ≠ 上游 r187**：`DRACO_GLTF_CONFIG` r185+ 不可用；vendor 版本固定并留 LICENSE。
9. **GLB 导出器**：合并/分部件两种模式；分部件保留材质/结构，合并更省 dc；按目标引擎选。

## 6. 复用 checklist

- [ ] 先确认参考许可；非商业只做功能研究，净室实现并记录“没有下载/复用/再分发”。
- [ ] 三类随机流：种子、结构、细节分离；LOD 只改细节不改骨架。
- [ ] 用 accumulator 一次性合并几何；不要为每片叶创建 BufferGeometry。
- [ ] 管状枝径向 3–6 段 + 非索引三角/平直法线，保持低模。
- [ ] 叶/花/岩石/苔/雪用几何叠加；色阶用 4 像素 DataTexture。
- [ ] LOD0/1/2 三角面递减；自动 LOD 按距离/高度比；重建保持相机。
- [ ] GLB 导出静态 PBR；风动/描边不写入；另存 JSON 参数。
- [ ] 45 项 Web 检查 + Blender/Godot 导入 + headful FPS；headless 只做回归。
- [ ] `CREDITS.md` 记录 three.js MIT 与参考边界；无 CDN/无网络请求。

## 7. 许可 / 来源

- 生成器算法/预设/参数/UI/色板/几何：本项目原创；参考视频与 `koerye/foliage-mass-prototype` 只做功能层研究，未复制/下载嵌入/再分发其代码、资产、预设、UI、品牌。
- three.js r180 及 addons：**MIT**（`vendor/LICENSE-three.txt`，署名见 `CREDITS.md`）。
- 无运行时外部依赖/CDN/付费服务；GLB 是静态 PBR，不含第三方资产。
- 复用生成器/参数时，在目标项目 `CREDITS.md` 注明 `game-tech/GT-S03` 与 T-20261129-001。
