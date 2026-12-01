# TECH — PRISM VESSEL · 玻璃烟雾实时着色

> 任务：`T-20261201-003` · 复刻 B 站 BV1mF1ozBEeH 第 30 期 Top 20 的 **Top 19**（04:10–04:24）
> 技术参考：`docs/workflows/game-replication-playbook.md`、`game-tech/INDEX.md`（`GT-T01`、`GT-S03`）、`threejs-water-clouds/TECH.md`、`threejs-marble-race/TECH.md`、`foliage-forge/README.md`
> 实现日期：2026-12-01 · 引擎：three.js **r180**（本地 vendor，MIT）· 无构建、无 CDN、无第三方运行时依赖
> 例外说明：参考与交付形态都是 Web/WebGL 着色器实验，必须单页浏览器运行；因此使用 Three.js 而非默认 Godot 4.6，符合“用户明确/参考形态必须是 Web”的例外条件。

## 1. 参考与 IP 边界

| 项 | 内容 |
| --- | --- |
| 视频 | B 站 **BV1mF1ozBEeH**《AI & Three.js & 3D 每日精选 Top 20（第30期）》，UP **Web3D朋友圈**，276.644 s / 1920×1080 / 30 fps，2026-11-30 发布 |
| 条目 | **Top 19 · WebGL & WebGPU**，作者 **Luis Bizarro / @LuisBizarro**，04:10–04:24 |
| 字幕原文 | “Luis Bizarro 在 WebGPU 与 WGSL 中推出烟雾与镜面玻璃实时着色器实验，黑色镜面空间内透光几何体包裹着随指针扰动翻涌的红紫绚丽烟雾。” |
| 参考观察 | 黑色镜面房间；5 组玻璃几何体（三角屋形 / 圆环 / 六边形 / 球 / 细柱）；内部紫/蓝/橙烟雾；细亮玻璃边缘；地面低亮度反射；机位固定、烟雾缓动、指针扰动 |
| 只提取的抽象 | 玻璃包裹体积烟、黑镜房间、地面反射、指针扰动、冷暗背景 + 高饱和烟雾 |
| 明确没有复制 | 参考的 WGSL/JS 代码、几何排列、色板、噪声图、模型、贴图、UI、品牌、字幕/文案；参考帧只放 `/tmp/top20-recon/`，仓库 0 参考帧 |
| 原创内容 | 5 组 SDF 几何的组合与尺寸、烟噪图集、调色板、镜面地板、泛光/ACES 合成、轨道相机、参数面板、品牌 **PRISM VESSEL / 棱镜容器** |

## 2. 复用与本任务新增

| 类别 | 内容 |
| --- | --- |
| `tech_refs` | `GT-T01`（任务/交付/README 媒体/QA 门禁）；`GT-S03` 已读但未用于本 demo（本 demo 无植物）。 |
| 直接复用 | three.js **r180** 本地 vendor：从 `threejs-marble-race/vendor/` 复制 `three.module.js`、`three.core.js`、`LICENSE-three.txt`（MIT）；无 CDN/网络请求。 |
| 复用模式 | `threejs-water-clouds` 的 **半分辨率 HDR 全屏 pass + 5-tap/tent 合成 + ACES** 思路（TECH §3.1）；`threejs-marble-race/tools/verify.cjs` 的 Playwright 验收/截图/FPS 结构；`foliage-forge/tests/capture-video.mjs` 的 headful 录屏 + ffmpeg 转 MP4/GIF 路径。 |
| 新做 | SDF 玻璃组合、烟噪图集（256² RGBA，4 通道）、折射/色散/烟积分、镜面地板 raymarch、泛光链、轨道相机/指针涡流、中文参数面板、质量档/自适应降档、验收脚本与媒体。 |
| `asset_ids` | **空**。全部为程序化几何/纹理/配色；three.js 单独署名（MIT）。 |
| 未使用 | 无 cannon-es/rapier、无 GLTF、无外部字体/贴图/音频、无后处理库。 |

## 3. 文件与职责

```text
threejs-top20-lab/
├── README.md                     # 效果展示 / 运行 / 控制 / 性能 / 结构
├── TECH.md                       # 本文件
├── CREDITS.md                    # 许可与参考边界
├── docs/TOP20拆解.md             # 20 条索引、评分、选中/被否理由
├── docs/迭代记录.md              # 视觉调参过程与 before/after 数据
└── demo/
    ├── index.html                # import map + HUD/参数面板/加载/降级
    ├── style.css                 # 原创深色玻璃 UI
    ├── src/main.js               # 渲染器、RT、相机、输入、UI、质量、测试钩子
    ├── src/shaders.js            # 全屏 raymarch / 泛光 / 合成 GLSL
    ├── src/noise.js              # 256² 可平铺 4 通道烟噪图集（CPU 生成）
    ├── vendor/                   # three.js r180 + MIT LICENSE
    ├── tools/verify.cjs          # Playwright 验收 + 8 截图 + 10s MP4/7s GIF
    ├── shots/                    # 证据截图 + verify-report.json（视频 raw 可清理）
    └── media/                    # 交付 MP4/GIF
```

## 4. 渲染管线

```text
scene RT (HalfFloat, renderScale 0.46–0.62, 无深度)
  └─ 全屏 fragment raymarch：
       相机射线 → SDF 场景（5 玻璃 + 地板平面）
       命中玻璃：Fresnel 反射 + refract + 内部烟积分 + 色散 + 高光/边缘
       命中地板：反射射线 × 降步数 raymarch + Fresnel + 接触 AO
       未命中：暗室环境函数 env(rd) + 屏幕空间微光
bright pass (阈值 1.2) → bloom RT (scene/3)
  → 水平 5-tap 高斯 → 垂直 5-tap 高斯
composite（scene + bloom × 0.30 → exposure 0.95 → ACES → 暗角 → grain → sRGB）
```

- Renderer：WebGL2、`antialias:false`、`depth:false`、`stencil:false`、`pixelRatio=1`、`outputColorSpace=LinearSRGBColorSpace`、`NoToneMapping`（在合成 shader 里手写 ACES + sRGB）。
- 全屏 pass 用 `PlaneGeometry(2,2)` + 顶点 shader `gl_Position=vec4(position.xy,0,1)`；每个 pass 一个 `ShaderMaterial`，共 5 个 draw calls（scene / bright / blurH / blurV / composite）。
- 无阴影贴图、无 MSAA、无 HDR 文件；泛光只做 2 次 5-tap，成本可忽略。

## 5. 场景与材质参数

### 5.1 SDF 几何（世界单位：米；地板 y=0）

| # | 形状 | 中心 / 参数 | 说明 |
| ---: | --- | --- | --- |
| 1 | 拉长八面体（水晶碑） | (-1.18, 0.76, 0.02)，半轴 (0.44, 0.76, 0.44)，绕 Z 0.20 rad | 左侧主形 |
| 2 | 球（烟球） | (1.05, 0.40, 0.28)，r=0.40 | 右侧前景 |
| 3 | 立式圆环 | (0.12, 0.82, 0)，R=0.60，r=0.22，绕 X −0.05 / Y 0.10 | 视觉中心 |
| 4 | 六棱柱 | (-0.62, 0.17, 0.62)，半径 0.30，半高 0.17，横放 | 左前低点 |
| 5 | 圆角薄柱 | (1.52, 0.62, −0.02)，半尺寸 (0.15, 0.62, 0.28)，圆角 0.04，绕 Z −0.08 | 右侧高柱 |
| — | 地板 | y=0 无限平面 | 解析平面 + 反射 raymarch |

所有玻璃体都“坐”在 y=0（八面体/球/环/六棱柱/薄柱的最低点 ≈ 0）；无底座，靠镜面反射与接触 AO 落地。原参考里的“玻璃底座 + 三角屋”没有照搬。

### 5.2 烟噪图集

- `src/noise.js` 生成 **256×256 RGBA** 可平铺 value-noise FBM（周期 8/16/8/32，4/3/3/3 阶）：
  - R：低频形状；G：细节；B：billow `1−|2n−1|`；A：domain-warp。
- 运行时 `RepeatWrapping` + `LinearMipmapLinearFilter`；每个烟采样 3 次纹理读取（xz 两层 + xy 一层），并用 A 通道扭曲 B 层坐标。
- 采样频率在 0.55/1.05/0.85 数量级（相对世界米），加 `sin/cos` 垂直 ribbon 与指针涡流；`texture2D(..., 1.0)` 取 mip 1 做平滑，避免“胡椒噪点”。
- 密度 `shape = smoothstep(0.50, 0.64, base)`，`vein = (1−|2·(0.6G+0.4A)−1|)²`，`dens = shape·(0.45+0.55·vein)·(0.4+0.6·detail)·0.7`；边缘 `smoothstep(0,0.055,−sd)` 让玻璃表面保持清晰。
- 烟色：深蓝 → 紫 → 橙/白热核；三段调色板（极光/冰蓝/余烬），通过 `warm = smoothstep(0.68,0.92,…)` 把橙色限制在热核；HDR 颜色值 >1，交给泛光/ACES。

### 5.3 玻璃与地板

- 玻璃：`fres = 0.035+0.965(1−N·V)^5`；`refract` IOR 1.46；沿折射方向做 10–18 步内部烟积分（步长 `clamp(−sd·0.55+0.028, 0.032, 0.10)`），`a=1−exp(−dens·0.40)`，吸收 + 自发光；R/G/B 三方向微偏移做色散；Fresnel 反射 + 150 次幂高光 + 双层边缘（tint + 冷蓝 + 窄白）。
- 地板：反射射线对同一 SDF 做 0/28/32 步低精度 march（低画质跳过），命中后按烟色 × 密度给反射；`fres=0.10+0.90(1−N·V)^5`；5 个高斯接触 AO 压暗物体落点；极低亮度径向 spill。
- 环境：暗室渐变 + 背后紫光 + 左暖/右冷侧光 + 顶部柔光 + 两条极弱竖向 strip，供玻璃折射/反射读取。

## 6. 相机、交互与 UI

- 相机：自写球面轨道（非 OrbitControls），`target=(0.03,0.84,0)`，半径 4.30，极角 1.50 rad，FOV 40°；方位角默认 0.08；闲置 6 s 后缓慢自转（0.045 rad/s）。
- 输入：Pointer Events 统一鼠标/触摸；单指拖拽环绕、双指捏合缩放、滚轮 `exp(deltaY·0.0012)` 缩放（3.3–8.5）；指针位置映射到 z=0.55 平面，驱动烟雾涡流（旋转 + 径向推开 + 衰减）。
- 键盘：`Space` 暂停/继续、`R` 重置、`H` 隐藏 HUD、`1/2/3` 低/中/高、`C` 循环配色。
- UI：原创深色玻璃面板；画质（低/中/高）、配色（极光/冰蓝/余烬）、烟雾浓度、流动速度、折射强度、泛光、渲染倍率、自动降档、暂停/重置；FPS/倍率/步数 HUD；加载遮罩与 WebGL2 降级面板。
- 自适应：每 2.8 s 检查；低于 27.5 FPS 且 scale>0.44 → 降 0.05；高于 56 FPS 且 scale<0.68 → 升 0.03（带冷却，避免抖动）。验收/出片时关闭自适应，固定档位。

## 7. 性能与验收【事实】

**设备/口径**：Intel HD Graphics 6000（ANGLE OpenGL 4.1）、Chromium headful、1280×720、DPR 1、1280×720 CSS；采样 4 s rAF，页面独立（非录屏页）。最终验收时 `loadavg ≈ 6.8–8.8`；早期高负载调参时 loadavg 曾到 11–13.7。数字为真实窗口值。

| 档位 | 渲染倍率 | 步数（物体/烟/反射） | 平均 FPS | P95 帧时间 | P99 | Draw calls | 结果 |
| --- | ---: | --- | ---: | ---: | ---: | ---: | --- |
| 高 | 0.62 | 104 / 18 / 32 | **60.0** | **18.6 ms** | 19.9 ms | 5 | 过 30fps 硬线 |
| 中（默认） | 0.58 | 96 / 16 / 28 | **59.5** | **18.6 ms** | 19.3 ms | 5 | 过 |
| 低 | 0.46 | 64 / 10 / 0 | ≈60 | ≈18.7 ms | — | 5 | 过 |
| 中（关 vsync / 关限帧） | 0.58 | 96 / 16 / 28 | **358.9** | 2.79 ms | 20.1 ms | 5 | 余量极大 |

- 4 个 shader program（scene/bright/blur/composite）；triangles=10（5 个全屏 quad ×2），实际几何在 fragment 内解析，draw calls 不随玻璃数量增长。
- 纹理/RT 内存：烟噪 256² RGBA ≈ 0.25 MiB（含 mip ≈0.33 MiB）；scene RT 819×461 HalfFloat ≈3.0 MiB；两级 bloom ≈0.34 MiB；总计 <4 MiB。
- 录屏页在录制时 FPS 会掉到 ~23（Playwright 录制开销）；**性能结论只取独立页面采样**，录屏页数字不用于验收。
- `tools/verify.cjs` 最近一次：**19/19 检查通过**；console error 0 / warning 0 / page error 0 / external request 0；8 张截图（7 张 1280×720 + 1 张 720×1280）；MP4 1280×720 / 10.0 s / 4.73 MB；GIF 720×405 / 7.0 s / ≈6.70 MB。
- 复现：

```bash
cd threejs-top20-lab/demo
node tools/verify.cjs          # 自起 http.server:8791，跑验收+截图+视频
# 或手动：
python3 -m http.server 8791
# 浏览器打开 http://127.0.0.1:8791/
```

证据：`demo/shots/verify-report.json`、`demo/shots/01–08*.png`、`demo/media/prism-vessel-10s.mp4`、`demo/media/prism-vessel-7s.gif`。

## 8. 与参考的差异 / 已知限制

- 参考是 WebGPU/WGSL；本实现用 WebGL2 GLSL（Three.js ShaderMaterial）以覆盖更广的浏览器，**不是** WebGPU 复现。
- 烟是 **2D FBM 图集在 3 个投影平面上的近似体积**，不是真 3D 体积/网格；沿折射射线采样提供视差，但极端侧视角下会看出平面切片感。
- 玻璃折射只采样解析环境 + 色散偏移；没有屏幕空间折射/吸收，不折射其他玻璃体。
- 地板反射是同一 SDF 的低步数 raymarch，未做模糊/glossy 重要性采样；高光反射较锐。
- 参考的几何排列/色板/机位未复制；本实现增加了轨道相机、指针涡流、三套配色、参数面板、质量档——这些是**主动扩展**，不是参考原样。
- 无音频、无 WebGPU 路径、无移动端真机回归；触摸代码已实现但只在桌面 Chromium 做自动化验证。
- 高画质在更弱 GPU 上可能低于 30fps，默认“自动降档”会降低渲染倍率；验收数值仅代表本机。
- 必须通过 **HTTP** 打开（ES module + import map）；`file://` 不工作；需要 WebGL2。

## 9. 许可

- three.js r180 及核心：**MIT**，`demo/vendor/LICENSE-three.txt`，上游 <https://threejs.org>。
- 本项目代码、SDF 组合、噪声生成、配色、UI、品牌“PRISM VESSEL / 棱镜容器”均为原创。
- 参考视频/作者只做抽象视觉研究；没有下载/复制/再分发参考代码、WGSL、模型、贴图、字体、UI、品牌；参考帧只在 `/tmp`。
- Playwright（Apache-2.0）、Chromium、ffmpeg、Python http.server、yt-dlp、macOS Vision 仅作为开发/验收工具，不随运行时发布。
- 无外部字体/贴图/音频/CDN/付费依赖；运行时 0 外部请求。

## 10. 参考 → 实现映射

| 参考抽象 | 本实现 |
| --- | --- |
| 黑镜房间 | 解析地板 + Fresnel 反射 + 降步数反射 raymarch + 接触 AO |
| 玻璃几何体包裹烟雾 | 5 个原创 SDF（八面体/球/环/六棱柱/薄柱）+ 内部烟积分 |
| 紫/蓝/橙烟 | 256² RGBA FBM 图集 × 3 投影 + ribbon/domain warp + HDR 三调色板 |
| 指针扰动 | 屏幕指针 → z=0.55 世界点 → 烟雾坐标旋转/径向推开/衰减 |
| 镜面地板 | 反射射线 march 同一 SDF，按烟色×密度着色，低画质直接 env 近似 |
| 玻璃边缘高光 | Fresnel 双层边缘 + 150 次幂主光高光 + 色散偏移 |
| 泛光/电影感 | HalfFloat scene RT → 阈值 1.2 → 双向 5-tap → ACES + 暗角 + grain |
| 静态机位 | 球面轨道 + 闲置自转 + 滚轮/双指缩放 + 重置（主动扩展） |
| 无 UI | 原创中文参数面板、三套配色、质量档、暂停/重置、FPS/步数 HUD（主动扩展） |
