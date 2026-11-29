# 植造工坊 · Foliage Forge

**一键生成风格化低模植物：分枝树、竹 / 草、灌木 / 花、岩石 / 地被。**
参数实时重建，LOD0–2、风动、深度描边、会话画廊，一键导出 Godot 可直接导入的 GLB / seed JSON。

## 效果展示

![Foliage Forge 桌面版](media/foliage-forge-tree-1920x1080.png)

> 净室原创：只参考“一键生成风格化植物”的抽象功能，不包含参考工具的非商业代码、模型、贴图、预设或 UI。
> 运行时无 CDN、无网络请求、无第三方贴图；three.js r180 本地 vendored（MIT）。

![foliage-forge-bamboo-1920x1080](media/foliage-forge-bamboo-1920x1080.png)

![foliage-forge-bush-1920x1080](media/foliage-forge-bush-1920x1080.png)

![演示 GIF](media/foliage-forge-10s.gif)

[完整视频（MP4）](media/foliage-forge-10s.mp4)

---

## 快速开始

```bash
cd foliage-forge
python3 -m http.server 8000
# 浏览器打开 http://127.0.0.1:8000/
```

- 无构建步骤；`index.html` + 原生 ES modules。
- 必须通过 **HTTP** 打开（ES module + import map 在 `file://` 下会被浏览器拦截）。
- 需要 **WebGL2**。不支持时会显示中文降级说明（见 `validation/fallback-webgl2.png`）。
- 推荐 Chrome / Edge / Firefox / Safari 最新版；桌面真实 GPU 下 1920×1080 实测 60 FPS。

---

## 功能

| 模块 | 内容 |
| --- | --- |
| 4 类植物 | 分枝树、竹 / 草、灌木 / 花、岩石 / 地被；每类 3 个原创预设 |
| 一键 | `生成`（当前 seed + 参数）、`随机一套`（换 seed + 配色 + 结构）、种子骰子 |
| 参数 | 高度、分枝层级、枝角、弯曲、粗细、叶密度、叶大小、叶色、花色、花量、风动；竹草形态、茎数、节数；岩石切面、苔藓、积雪、岩色、地被 |
| 实时 | 拖动滑块即重建（约 60–140 ms / 次，含重建 + 首帧） |
| 风格 | 低模平直法线、叶卡、四阶 toon 色阶、3 色叶板量化、深度描边后处理 |
| 预览 | 轨道相机、场景光影、地面舞台、背景草石、花粉粒子、FPS / 三角面 / draw calls |
| LOD | LOD0 / LOD1 / LOD2 手动；“自动”按相机距离切换（比率 3.4 / 6.4） |
| 画廊 | 本次会话内存缩略图（最多 9 张），点击恢复当时的类型 / seed / 参数 |
| 导出 | GLB 合并 / 分部件、JSON + seed、JSON 参数完整可复现 |

### 预设

| 类别 | 预设 |
| --- | --- |
| 分枝树 | 春榉 / 赤枫 / 垂柳 |
| 竹 / 草 | 青玉竹 / 芦雪 / 金穗芒 |
| 灌木 / 花 | 绣球 / 野莓 / 金铃 |
| 岩石 / 地被 | 苔岩 / 雪冠石 / 裂岩 |

### 参数

**分枝树**：高度 1.4–4.2 m、分枝层级 2–5、枝角 12–72°、弯曲 0–1、粗细 0.06–0.30 m、叶密度 0–1、叶大小、叶卡颜色、花量、花色、风动强度。

**竹 / 草**：形态（竹 / 草）、高度 0.7–3.6 m、茎数 / 草叶数 3–160、节数 3–10、粗细、弯曲、叶密度、叶大小、叶色、穗 / 花量、穗 / 花色、风动。

**灌木 / 花**：高度 0.35–2.2 m、主枝数 3–9、枝角、弯曲、粗细、叶密度、叶大小、叶色、花型（绣球 / 星花 / 铃花）、花量、花色、风动。

**岩石 / 地被**：尺寸 0.45–2.6 m、切面数 5–11、苔藓 0–1、积雪 0–1、岩色、地被密度、地被叶大小、地被颜色、小花费、小花色、风动。

> 高度经过统一归一化：树 / 竹 / 灌木的导出高度等于参数高度（±1%）；岩石的尺寸是整体包围高度目标，地被叶片可能略超出。单位为米，Y 轴向上。

---

## 导出

### GLB

- **合并**：所有部件按材质合并为 1 个 Mesh（Godot 中为 1 个 Mesh、多个 surface）。文件更紧凑，适合直接摆放。
- **分部件**：保留命名节点，适合在 Godot/Blender 里继续替换或拆分：
  `Trunk`、`Branch_L1..L4`、`Leaves_A/B/C`、`Flowers_A/B`、`Flower_Centers`、`Culms`、`Nodes`、`Stems`、`Rock`、`Moss`、`Snow`、`GroundCover_A/B/C`、`Pebbles`。
- 材质：`Bark` / `Culm` / `Node` / `Stem` / `Rock` / `Moss` / `Snow` / `Leaf_A/B/C` / `Flower_Petal(_B)` / `Flower_Center`。
- 叶片为 **doubleSided** 平面卡片；没有贴图、没有 UV、没有骨骼。颜色来自 PBR 基色材质，Godot 导入即可见。
- 导出的为当前选择的 LOD；导出按钮旁会显示 `LOD0/1/2 · 米制`。
- 风动与描边是**预览效果**，不写入 GLB（GLB 是静态、无 shader 的标准 PBR 资产）。
- 文件命名：`foliage-<type>-<seed>-lod<N>-<merged|parts>.glb`。

### JSON

`JSON + seed` 导出 `foliage-<type>-<seed>.json`：

```json
{
  "format": "foliage-forge/v1",
  "generator": "Foliage Forge · 植造工坊 (clean-room)",
  "type": "tree",
  "preset": "春榉",
  "seed": 10241,
  "lod": 0,
  "params": { "height": 2.9, "levels": 4, "...": "..." },
  "stats": { "triangles": 6432, "meshes": 7, "bounds": { "...": "..." } },
  "exportedAt": "2026-11-29T..."
}
```

同样的 seed + 参数可在工具内完全复现一棵植物（结构随机流与细节随机流分离，LOD 不改变骨架）。

### 样例文件

`samples/`：

| 样例 | 三角面 | 合并 GLB | 分部件 GLB |
| --- | --- | --- | --- |
| 春榉 tree | 6,432 | 492 KB | 458 KB |
| 青玉竹 bamboo | 4,746 | 365 KB | 338 KB |
| 绣球 bush | 6,672 | 512 KB | 476 KB |
| 苔岩 rock | 1,462 | 116 KB | 112 KB |

`samples/example-seed.json` 为一次真实导出的 seed/参数记录。

---

## Godot 4.6 导入

![Godot 4.6 导入预览](godot-preview/media/godot-showcase-1280x720.png)

`godot-preview/` 是一个独立 Godot 4.6 项目（GL Compatibility），把 **tree（合并） / bamboo（分部件） / bush（合并）** 三个 GLB 摆在同一个场景里，附 1 m 标尺、尺寸标签和地台。

```bash
# 1) 导入（首次或资源变更后）
godot --headless --path foliage-forge/godot-preview --import

# 2) 检查网格 / 材质 / UV / 尺度
godot --headless --path foliage-forge/godot-preview -s tools/check_import.gd

# 3) 生成 1280×720 预览截图（会短暂打开窗口）
godot --path foliage-forge/godot-preview -s scripts/screenshot_showcase.gd
```

实测结果（Godot 4.6 stable / GL Compatibility / Intel HD Graphics 6000）：

- tree：1 个 Mesh，4 个 surface，6,432 tris，尺寸 `2.682 × 2.900 × 2.655 m`
- bamboo：5 个 Mesh，5 个 surface，4,746 tris，尺寸 `1.419 × 2.400 × 1.352 m`
- bush：1 个 Mesh，7 个 surface，6,672 tris，尺寸 `1.377 × 1.000 × 1.420 m`
- rock：1 个 Mesh，9 个 surface，1,462 tris，尺寸 `3.002 × 1.191 × 3.666 m`（含地被占地）
- 全部导入成功；材质名、doubleSided 叶片、米制尺度正确；**无 UV**（本工具不带贴图，使用色板材质）。
- 完整日志：`validation/godot-check.txt`；Blender 4.2.9 交叉检查：`validation/blender-check.txt`。

---

## 验收与证据

```bash
# Playwright 全流程（无头 CI；会自起 http.server，45 项检查）
PLAYWRIGHT_MODULE=/path/to/playwright/index.mjs node tests/verify.mjs

# 真实 GPU、关垂直同步的 FPS（headful）
PLAYWRIGHT_MODULE=/path/to/playwright/index.mjs node tests/fps-headful.mjs

# 交付用 1920×1080 / 1080×1920 截图（headful，HUD 显示 60 FPS）
PLAYWRIGHT_MODULE=/path/to/playwright/index.mjs node tests/capture-media.mjs

# 交付用 10 s 视频 / GIF（headful）
PLAYWRIGHT_MODULE=/path/to/playwright/index.mjs node tests/capture-video.mjs

# GLB Blender 交叉检查
/Applications/Blender-4.2.app/Contents/MacOS/Blender -b --python tests/blender_check.py -- samples/*.glb
```

最近一次结果：

- `validation/web-check.json`：**45 / 45 通过，0 console error，0 console warning**；覆盖 4 类 × 3 预设、UI 滑块、随机、生成、LOD0–2、自动 LOD、描边、画廊、GLB 合并/分部件、JSON。
- 真实 GPU（headful，VSync 开）：**58–60 FPS**，1920×1080 与 1280×720（截图 HUD 可见，`validation/capture-media.json`；bush 截图瞬态 58）。
- 关垂直同步（`--disable-frame-rate-limit --disable-gpu-vsync`）：1280×720 中位 **242 FPS**，1920×1080 中位 **116 FPS**（`validation/fps-headful.json`）。
- 无头 Chromium（CI 合成器路径）：约 21–32 FPS，仅作回归参考，不代表真实浏览器（`validation/web-check.json`）。
- 重建耗时：约 **60–140 ms**（取决于类别 / 层级，含几何构建 + 首帧）。
- 无头视频用 `validation/verify-10s.*` 生成后已清理；交付视频为 headful 录制：

| 媒体 | 规格 |
| --- | --- |
| `media/foliage-forge-10s.mp4` | 1280×720，10.0 s，25 fps |
| `media/foliage-forge-10s.gif` | 960×540，10.0 s，12 fps |
| 桌面截图 ×4 | 1920×1080（tree / bamboo / bush / rock） |
| 竖屏截图 ×2 | 1080×1920（bush 主视图 / 参数面板） |
| Godot 截图 | 1280×720 + tree 特写 |

![10 秒演示](media/foliage-forge-10s.gif)

---

## 目录

```
foliage-forge/
├── index.html / styles.css
├── src/
│   ├── main.js          # 场景、相机、描边后处理、UI、LOD/风动、导出接线
│   ├── generator.js     # 4 类植物 + 预设 + 参数 + LOD + 归一化
│   ├── geometry.js      # 管状枝、叶卡、草叶、凸包岩石、花几何
│   ├── materials.js     # toon 材质、颜色量化、风动着色器注入、导出材质
│   ├── rng.js / color.js
│   └── exporter.js      # GLB（合并 / 分部件）+ JSON
├── vendor/              # three.js r180 + MIT addons（本地，无 CDN）
├── samples/             # 4 个 GLB 样例（合并 / 分部件）+ JSON
├── media/               # 桌面/竖屏截图、MP4、GIF、Godot 截图
├── validation/          # 测试报告、FPS、导入日志、证据截图
├── tests/               # Playwright 验收、FPS、截图/视频捕获、Blender 检查
├── docs/TECH.md         # 程序化树/叶卡/LOD/风动/导出/性能/原创边界
├── docs/迭代记录.md
├── CREDITS.md
└── godot-preview/       # 独立 Godot 4.6 导入预览项目
```

---

## 已知限制

- 必须 WebGL2；不支持时只显示说明页，不提供 WebGL1 / Canvas 回退。
- 运行时需要 HTTP 服务（ES modules + import map）；不支持双击 `file://`。
- 导出为**无贴图、无 UV** 的色板 PBR 资产；若要给游戏内贴图，需要在 Blender/Godot 里补 UV。
- GLB 是静态资产；风动、描边、粒子、相机不写入 GLB。Godot 侧可以自行加风 shader / 描边后处理。
- 植物是单株生成器，不是植被散布系统；同屏摆放多株需要游戏/引擎侧组合。
- 叶卡是低模平面；极近距离会看到几何边缘，这是风格选择。
- 无头 Chromium 的合成器路径会拉低 FPS，仓库同时提供 headful 60 FPS 与关垂直同步数据。
- 岩石的苔藓 / 积雪是随机贴面叠加，不模拟生长方向或积雪厚度。

---

## 原创与许可

- 代码、几何、配色、预设命名、UI 均为本项目原创。
- 参考：[B 站 BV1Q614zfEKt](https://www.bilibili.com/video/BV1Q614zfEKt) 与 `koerye/foliage-mass-prototype` 仅用于提取**功能清单**；该工具为 **Non-Commercial Software License**，其代码、资产、预设、UI 与品牌均未下载、复制或再分发。
- `vendor/` 内 three.js r180 及 addons 为 MIT；许可证见 `vendor/LICENSE-three.txt`，署名见 `CREDITS.md`。
- Godot、Blender、Playwright、Chromium、ffmpeg 仅作为开发/验收工具，不随运行时发布。
- 无外部字体、贴图、音频、CDN 或付费依赖。
