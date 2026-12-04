# TECH — 十层光影 · 河谷光照对照

> 任务：T-20261204-004 · 2026-12-04 · three.js **r180**（本地 vendor，MIT）· 无构建、无 CDN、无第三方运行时依赖
> 参考：B 站 **BV1wKkCz7EGF**（90.7 s，UP 做游戏的花生，2026-12-03）。只做机制/视觉语言研究；参考帧只在 `/tmp`，未入库。
> 相关文档：[参考拆解](docs/参考拆解.md) · [复刻来源与效果对照](docs/复刻来源与效果对照.md) · [迭代记录](docs/迭代记录.md) · [CREDITS](CREDITS.md)

## 1. 为什么是 Three.js（默认 Godot 的明确例外）

仓库默认「复刻 / 游戏 Demo 用 Godot 4.6 + GL Compatibility」。本项目明确使用 Three.js，理由：

1. **参考与交付形态都是 Three.js 单页 Web 演示**：用户要直接打开链接比较十层开关、拖滑杆、切换三机位；单页静态站点是最低成本的分发方式。
2. **内容由渲染/后处理/UI 驱动**：十层里 8 层是灯光/后处理/调色，没有物理、导航、场景流、存档等 Godot 优势项；Godot 侧也没有同类的“十层光照对照”方案可复用。
3. **仓库已有 three.js r180 本地 vendor 与真实 GPU 验收模式**：`foliage-forge/vendor/`（r180，MIT）与 `GT-S03` / `GT-R14` / `threejs-marble-race` / `threejs-face-illusions` 的 Playwright + 媒体流程可直接复用，避免 CDN、避免重复造轮子。
4. **参考本身是原创 Three.js 演示**（简介原话），复刻其抽象光照分层时沿用同一渲染栈，行为更可比。

若后续需要把它做成可玩关卡/展馆互动，应按默认路线迁到 Godot 4.6 GL Compatibility，并把程序化场景重新导出为 GLB。

## 2. 复用与新做（tech_refs / asset_ids）

| 类别 | 内容 |
| --- | --- |
| `tech_refs` | **GT-S03**（three.js r180 本地 vendor、程序化资产、无 CDN/无外部请求、Playwright 验收）；**GT-R14**（three.js WebGL2 真实 GPU 截图/性能口径）；**GT-T01**（任务→README 媒体→QA 门禁流程） |
| 参考项目文档 | `threejs-marble-race/TECH.md`（Playwright headful + `--use-angle=gl` + ffmpeg 媒体）；`threejs-water-clouds/TECH.md`（r180 vendor/许可）；`threejs-face-illusions/TECH.md`（多场景 UI + 截图/视频验收） |
| `asset_ids` | **无**。没有引入 `game-assets/` 资产；河谷、角色、灯笼、草树、水、瀑布、天空、云全部运行时程序化生成。 |
| 直接复用 | `foliage-forge/vendor/three.module.js`、`three.core.js`、`LICENSE-three.txt`（r180，MIT）复制到本项目 `vendor/`；**没有 vendor 任何 addons**（EffectComposer/Bloom/SSAO 均未使用）。 |
| 复用模式 | 静态服务器 + headful Chromium（`--use-angle=gl`）+ 真实 GPU + console/外部请求检查 + 1280×720 截图 + MP4/GIF（来自 `threejs-face-illusions`/`threejs-marble-race` 的验收思路，重写为本项目 `tools/verify.cjs`）。 |
| 新做 | 原创低模河谷与角色；十层控制器；自写 HDR 后处理（深度 AO / 阈值+可分离高斯辉光 / ACES / 调色+暗角 / FXAA-lite）；三机位过渡；中文工具 UI；测试钩子与逐层像素差异验收。 |

## 3. 文件与职责

```text
threejs-lighting-layers/
├── index.html                # 画布 + 十层面板 + 机位 + 底栏滑杆 + 导入映射
├── styles.css                # 深色工具 UI；1280×720 与 <920px 响应式
├── src/main.js               # 渲染器/相机/灯光/十层状态/机位过渡/UI/主循环/测试钩子
├── src/world.js              # 程序化河谷/角色/灯笼/水/瀑布/草树/云/动画
├── src/post.js               # 自写后处理：AO / Bloom / ACES / 调色+暗角 / FXAA
├── vendor/                   # three.js r180（MIT，本地，无 CDN）
├── tools/verify.cjs          # Playwright 验收 + 逐层截图 + 三机位 + MP4/GIF
├── tools/image_diff.py       # 逐层/动起来截图差异（Pillow + NumPy）
├── verify.sh                 # 一键：本地服务器 → 验收 → 差异报告
├── shots/                    # 23 张 1280×720 + verify-report.json + diff-report.json
├── media/                    # 10 s MP4 + 10 s GIF（GIF ≤8MB）
└── docs/                     # 参考拆解 / 来源对照 / 迭代记录
```

- 无打包步骤；`<script type="importmap">` 只映射 `three` 到 `./vendor/three.module.js`；无外部字体/贴图/请求。
- 需要 WebGL2（HDR HalfFloat 渲染目标 + DepthTexture）；无 WebGL1 回退。

## 4. 十层实现

### 4.1 基础状态（全关）

- **AmbientLight** `#dde6e8`，强度 **0.30**。
- **顶光** DirectionalLight `#ffffff`，强度 **0.48**，位置 `(1.5, 12, 3.5)`，目标 `(0,0,2)`，不投影。
- 天空穹顶用灰色渐变（zenith `#9aacb4` / horizon `#b6c0c2`），水面用基础青绿+岸线色，无雾、无 AO、无 Bloom、无轮廓光、无动画、无调色。
- 全关截图：`shots/01_all_off.png`；全开：`shots/03_all_on.png`。

### 4.2 十层参数（默认值）

| # | 层 | 实现 | 默认参数 / 开关 |
| --- | --- | --- | --- |
| 01 | 太阳和影子 | `DirectionalLight` + 阴影贴图 | 强度 **3.4**；颜色随冷暖 `#fff2dd → #ffb160`；方位滑杆 0–180°（默认 **150°**），仰角 **33°**；`shadow.mapSize` **1024²**；`PCFSoftShadowMap`；bias **−0.0006**、normalBias **0.035**、radius **3.0**；正交相机 ±16，near 1 / far 55；`shadowMap.autoUpdate=false`，动画时每 3 帧刷新一次 |
| 02 | 天光 | `HemisphereLight` + 天空穹顶 shader | 强度 **0.78**；sky `#86c3ef` / ground `#6a5238`（随冷暖滑杆）；天空穹顶 zenith `#4f8fc9` / horizon `#e9cfa4`，含太阳辉光（随太阳开关） |
| 03 | 冷暖分离 | 暖主光 + 冷补光 + 半球色温 | 补光 DirectionalLight `#5e94d8`，强度 **0.36 + 0.42×warmth**，位于主光反向；`warmth` 滑杆 0–1（默认 **0.76**）；关闭时主光回到 `#fff2dd`、补光 0、天光中性 |
| 04 | 环境光遮蔽 | 自写 depth-only SSAO（半分辨率） | 8 采样黄金角螺旋；半径滑杆 0.15–1.2（默认 **0.45** world）；合成强度 **0.80**；深度差 bias **0.035**；2×2 像素共享旋转 + 合成 5-tap 模糊降噪；低质量档关闭 |
| 05 | 色调映射 | 合成 pass | ACES 拟合 + 黑位 **0.028**（避免 ACES 抬黑）；曝光滑杆 0.45–1.8（默认 **0.95**）；关闭时线性 `clamp(0,1)`，亮部死白 |
| 06 | 雾 | `FogExp2` + 水/瀑布手写雾 | 颜色 `#afc0c4`（暖时 `#c6bda3`）；密度滑杆 0–0.05（默认 **0.016**）；关雾时密度 0（材质不重编译）；天空/云不受雾影响 |
| 07 | 轮廓光 | `onBeforeCompile` 注入 Fresnel | `pow(1−dot(N,V), 3.2)`；冷白 `#cfe8ff`；强度 **1.05**；**只注入角色、灯笼、桥木/灯柱**（地形、树叶、草、岩石不注入，避免“白描边”） |
| 08 | 辉光 | 自写阈值 + 可分离高斯 | 场景 HDR HalfFloat → 阈值 **0.82** → 1/4 分辨率（低质量 1/8）→ 2 轮 H/V 9-tap 高斯 → 合成加色；强度滑杆 0–1.8（默认 **0.80**） |
| 09 | 动起来 | 时间 uniform + 程序化动画 | 水面 3 组正弦；瀑布滚动条纹；草簇风摆；灯笼 ±0.075 rad 摆动；小旅人 6 段踏石循环（0.95 s/段，跳高 0.30）；26 个 HDR 光点；关闭时 `animTime=0`，角色回位，水面/瀑布静止，光点隐藏 |
| 10 | 调色 + 暗角 | 合成 pass 最后 | 饱和 **0.94**；对比 **1.10**；冷暗部 `(-0.014,+0.012,+0.030)` / 暖高光 `(+0.034,+0.014,-0.018)`；vignette **0.50**；关闭时不做调色/暗角 |

- 六条滑杆：曝光、雾密度、辉光强度、AO 半径、太阳角度、冷暖色温；每层有一句中文说明。
- 质量档：高（AO 1/2、Bloom 1/4、FXAA）/ 中（AO 1/4、Bloom 1/4、FXAA）/ 低（关 AO、Bloom 1/8、无 FXAA）。
- 全关/全开/重置；重置 = 十层全开 + 默认参数 + 踏脚石机位 + 高质量。

### 4.3 三机位

| 机位 | 相机位置 | 目标 | FOV | 观察点 |
| --- | --- | --- | ---: | --- |
| 踏脚石 `stones` | `(2.0, 2.35, 12.6)` | `(0.05, 1.15, 2.4)` | 46 | 小旅人/踏脚石/桥/瀑布/吊灯同框；看影子落点 |
| 桥脚 `bridge` | `(1.6, 1.15, 3.3)` | `(3.0, 0.55, 1.85)` | 34 | 木柱与岩石接触；AO 接触暗部 |
| 提灯 `lantern` | `(1.22, 2.17, 7.95)` | 灯笼玻璃中心 `(2.47, 1.87, 6.2)` | 33 | 轮廓光/辉光；背后是深色树丛 |

- 机位切换使用 1.15 s smoothstep 过渡（位置/目标/FOV），键盘 `1/2/3`。
- 快捷键：`A` 全关、`F` 全开、`R` 重置、`H` 隐藏 UI。

## 5. 后处理管线（自写，无 addons）

```text
scene → sceneRT (HalfFloat RGBA + DepthTexture, 1280×720)
      → AO (半分辨率, 8 采样) → aoRT
      → bright pass (阈值 0.82) → bloomA (1/4)
      → 2 × [H 9-tap 高斯 → bloomB; V 9-tap → bloomA]
      → composite:
            color = scene
            color *= mix(1, ao, 0.80)           // AO
            color += bloom × 0.80               // Bloom
            color *= exposure                   // 曝光
            color = ACES + 黑位 0.028           // 色调映射
            color = linearToSRGB
            color = splitTone + saturation + contrast + vignette
            color += 0.006 抖动                  // 防色带
      → FXAA-lite (5 tap) → 屏幕
```

- **线性/HDR**：场景 RT 用 HalfFloat（`EXT_color_buffer_float`，本机 Intel HD 6000 支持），颜色空间 `LinearSRGBColorSpace`；所有材质输出线性，最终 pass 统一 tone map + sRGB。
- **AO**：只用深度，不重建法线（性能优先）；在 2×2 像素内共用旋转角，合成时 5-tap 模糊，减少半分辨率噪点。
- **Bloom**：阈值/模糊都在 tone mapping 之前，灯笼玻璃/内核/水面高光（>1）会进入 Bloom；ACES 只作用于最终显示。
- **FXAA-lite**：5 点亮度边缘检测；低质量关闭。
- **Pass 数**：高质量 9（scene + AO + bright + 4 blur + composite + FXAA）；关闭 AO/Bloom 时 pass 数下降。
- **渲染器**：`toneMapping = NoToneMapping`、`outputColorSpace = SRGB`、`antialias=false`（FXAA 承担）、`shadowMap.type=PCFSoftShadowMap`、`shadowMap.autoUpdate=false`。

## 6. 程序化场景 / 原创资产

- **地形**：左右两岸各 26×52 段高度场，非索引化 + 逐面颜色 + 平直法线（低模）；按高度/坡度/噪声分沙、土、苔、深草色。
- **水/瀑布**：水面 14×92 段，顶点 3 组正弦波动，片元做 Fresnel/岸浅色/流动带/太阳高光/手写雾；瀑布平面用滚动条纹 + 边缘 alpha；无贴图。
- **桥**：20 块桥板 + 梁 + 4 根桥柱 + 斜撑 + 两条下垂绳（TubeGeometry）+ 绳结；合并为 2 个 mesh。
- **踏脚石**：6 个六边柱，高度 0.36，半径 0.51–0.58，逐面颜色；角色路径 6 个石点。
- **岩石/崖壁/渡槽**：抖动 icosahedron + box 组合；崖壁给瀑布/雾一个背景；远景渡槽形成剪影层次。
- **树/灌木**：程序化树干/枝 + 6–8 个抖动 icosahedron 叶团；秋色 6 色板；合并为树干/树叶 2 个 mesh。
- **草/花**：每实例 3 片交叉草叶（6 tris）的草丛，2600 实例；风力顶点注入；花 140 实例。
- **云**：5 组低模云团（合并 1 个 mesh），MeshBasic + 0.5 透明度，fog off。
- **小旅人**：草帽（帽檐+锥顶）、皮肤球头、芥黄外套、青绿围巾、背包、四肢枢轴；约 1.5 m 高；无骨骼，组节点动画。
- **灯笼**：木柱+横臂+绳；灯笼框架/6 边玻璃/3 道箍/内核（HDR 2.3,1.4,0.5）+ 暖色点光（7.0，距离 9，decay 2）；玻璃半透明 + 核心保证辉光。
- **角色/场景/配色/文案全部原创**；参考的花生小人/护目镜/场景布局没有被复制。

## 7. 性能（真实 GPU）【事实】

采样口径：Playwright **headful Chromium / ANGLE OpenGL 4.1 / Intel HD Graphics 6000 / 1280×720 / DPR 1 / vsync 开 / 3 次采样取中位**；loadavg 记录在 `shots/verify-report.json`。

| 版本 / 条件 | 平均 FPS | P95 | Draw calls | 三角面 | Post passes | 备注 |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| **最终构建 · 干净样本（最近一次完整验收）** | **60.0**（60.0 / 60.0 / 59.0） | **18.5 ms**（18.5 / 18.5 / 19.5） | 52 | 34,070 | 9 | 采样时 loadavg **7.25 / 13.90 / 15.68**；截图/视频阶段外部负载升到 25.7，未计入本次采样 |
| **最终构建 · 低质量（同次验收）** | **59.7**（59.7 / 60.0） | **18.7 ms**（18.7 / 18.3） | 52 | 34,070 | **7** | 关 AO / Bloom 1/8 / 无 FXAA；合成直接上屏省 1 pass |
| 历史高负载重测（perf loadavg 20.0） | 57.2（57.2 / 55.6 / 44.1） | 21.7 ms（21.7 / 21.6 / 38.9） | 52 | 34,070 | 9 | 记录；不用于放行；单次 44.1 FPS 为外部负载尖峰 |

- 干净样本达到 60 FPS 目标、P95 18.5ms；高负载样本仍 >30 FPS 但 P95 波动，只作为负载敏感性记录。
- 截图右上角的 FPS 药丸是截图瞬间读数，**不作为性能结论**（截图写盘会拖低读数）。
- 质量档为性能保底：低质量关闭 AO、Bloom 降至 1/8、关闭 FXAA；场景与 UI 保持可用。
- 预算：dc 52 / 34k tris / 9 pass（低质量 7 pass），远低于 playbook 的低模 3D 基线（≤300 dc）。

## 8. 验收与复现

```bash
cd threejs-lighting-layers
./verify.sh
# 或：
python3 -m http.server 8792 &
DEMO_URL=http://127.0.0.1:8792/ node tools/verify.cjs
python3 tools/image_diff.py
# 无显示环境：HEADLESS=1 ./verify.sh（会记录 SwiftShader，性能结论不适用）
```

`verify.sh` 最近一次（见 `shots/verify-report.json` / `shots/diff-report.json`）：

| 检查 | 结果 |
| --- | --- |
| WebGL2 / 真实 GPU / HDR HalfFloat | PASS（ANGLE Intel HD Graphics 6000 / OpenGL 4.1） |
| 默认十层全开 / 踏脚石 / 高质量 | PASS（10/10） |
| 高质量平均 ≥30 FPS、P95 硬线 | PASS（干净样本 60.0 / 18.5ms；高负载样本按记录处理） |
| 低质量 ≥30 FPS | PASS（59.7 / 18.7ms，7 pass） |
| 场景预算 dc/tris/pass | PASS（52 / 34,070 / 9） |
| 全关 0/10、逐层 10 张累积、全开 | PASS |
| 三机位 + 1.15s 过渡 | PASS（桥脚/提灯/踏脚石；过渡终值 Δ0.000） |
| 六滑杆 + 全关/全开/重置 + 隐藏 UI | PASS |
| 逐层像素差异 | PASS（10/10 层 mean ≥0.8 且 changed>4 ≥1.5%；rim 最小 2.36 / 3.89%） |
| 动起来 temporal | PASS（开：mean 5.15 / changed 19.9%；关：mean 0.41 / 0.00%） |
| 全开 vs 全关 | PASS（mean 25.09 / changed 87.44%） |
| console error / pageerror | 0 / 0（warning 0） |
| 外部请求 / 失败请求 | 0 / 0 |
| 截图 | 23 张 1280×720（全关 + 10 层 + 全开 + 3 机位 + 3 干净 + 低质量 + 4 动起来） |
| MP4 / GIF | 9.97 s / 3.2MB；10.01 s / 6.11MB（≤8MB） |

测试钩子：`window.__demo = { ready, frames, getState, setLayer, setAll, setParam, setQuality, setCamera, reset, toggleUI, showToast, renderer, scene, camera, post, world }`；`getState()` 返回 layers/params/camera/quality/qualityEffective/aoEffective/perf/gpu/frames。

## 9. 许可与原创边界

- **three.js r180**：MIT；`vendor/three.module.js`、`three.core.js`、`LICENSE-three.txt` 从仓库既有 `foliage-forge/vendor/` 复制，无 CDN/网络请求。
- **代码/几何/材质/UI/文案/角色**：本项目原创；无第三方模型、贴图、字体、音频；所有纹理/贴图在运行时程序化生成或不使用。
- **参考视频**：只做机制/视觉语言研究；没有下载/复用/再分发其角色、场景、材质、UI、品牌、水印；参考帧只在 `/tmp`。
- **工具**：yt-dlp/ffmpeg/Pillow/NumPy/Playwright 仅用于研究/验收，不是运行时依赖。
- 详见 [CREDITS.md](CREDITS.md) 与 [docs/复刻来源与效果对照.md](docs/复刻来源与效果对照.md)。

## 10. 已知限制 / 风险

1. **参考参数不可得**：置顶评论/字幕需登录；十层参数是按画面重新标定的，**不是 1:1**。
2. **AO 是深度-only SSAO**：没有 GTAO 的法线/多 bounce 质量；大半径下远景接触暗部会偏重，UI 提供半径滑杆。
3. **Bloom 是自写近似**：阈值+可分离高斯，不是 UnrealBloomPass 的 mip 链；亮部极大时会有轻微阶梯。
4. **阴影 1024 + 每 3 帧刷新**：动态角色阴影有轻微延迟；静止画面只在参数变化时刷新。
5. **性能依赖外部负载**：干净样本 60.0 / P95 18.5ms（loadavg 7.25/13.90/15.68）；perf loadavg 20.0 时中位 57.2 / P95 21.7ms、单次 44.1 FPS。正式性能结论以干净样本为准。
6. **无 WebGL1 / 移动端性能回归**：需要 WebGL2；只做桌面 1280×720 与 <920px 布局回归，未测真机 FPS。
7. **“美”是主观的**：已完成数值验收（逐层差异、动起来 temporal、0 console、0 外部请求），但未做独立美术复评/盲测；构图与配色仍有提升空间。
8. **参考的最终 hero 更暗**（黄昏/夜倾向），我们保留白天金色时刻；可通过冷暖/曝光/雾组合接近，但不是同一张画面。
