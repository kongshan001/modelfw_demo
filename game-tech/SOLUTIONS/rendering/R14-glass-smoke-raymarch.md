# GT-R14 · 玻璃烟雾实时 raymarch + 黑镜地板 + 半分辨率泛光

- 领域：rendering · 玻璃/体积烟/镜面地板
- 引擎/版本：three.js **r180**（本地 vendor，MIT）/ WebGL2 GLSL；无第三方后处理库
- 来源任务：T-20261201-003（done）
- 状态：**已验证**（19/19 Playwright 检查；Intel HD 6000 / 1280×720 中画质 ≈59.5 FPS，高画质 ≈60 FPS；0 console）
- 适用：单页 Web 视觉 demo / 产品页 hero / 抽象静物；黑背景 + 高饱和烟雾 + 镜面地板；Intel 集显 30fps+。
- 不适用：需要真 3D 体积（本文是 2D FBM 三投影近似）；需要玻璃折射其他场景物体（无屏幕空间折射）；WebGPU compute/手机低端；需要真实照片级反射。

## 1. 问题

传统做法要么用 MeshPhysicalMaterial + transmission（真实玻璃但烟体积难做、传输 RT 成本高），要么用 3D 纹理体积烟（视觉好但内存/带宽大、iGPU 易掉帧）。参考是一条 WebGPU/WGSL 抽象着色器：5 组玻璃体包裹紫/橙烟，黑镜地板，指针扰动，无模型/贴图。需要一套**零资产、单页可运行、Intel 集显 30fps+、可调参**的净室方案。

## 2. 方案 / 公式 / 参数

### 2.1 管线

```text
scene RT (HalfFloat, renderScale 0.46–0.62, no depth)
  fullscreen raymarch:
    camera ray → SDF scene (5 glass + floor plane)
    glass: Fresnel reflect + refract (IOR 1.46) + interior smoke march
           + RGB dispersion + pow-150 specular + 2-layer rim
    floor: reflection ray × reduced-step SDF march + Fresnel + contact AO
    miss: dark studio env(rd) + screen-space halo
bright pass (threshold 1.2) → bloom RT (scene/3)
  → 5-tap blur H → 5-tap blur V
composite: scene + bloom×0.30 → exposure 0.95 → ACES → vignette → grain → sRGB
```

- 5 个 draw calls / 4 个 program；几何在 fragment 里解析，draw calls 不随物体数量增长。
- 无阴影贴图、无 MSAA、无 HDR 文件；全屏 quad 顶点 shader 忽略相机。
- Renderer：`antialias:false, depth:false, pixelRatio=1, outputColorSpace=LinearSRGBColorSpace, NoToneMapping`；ACES/sRGB 手写在 composite。

### 2.2 SDF（参数起步值，米制）

| 形状 | 中心 | 参数 |
| --- | --- | --- |
| 拉长八面体 | (-1.18, 0.76, 0.02) | 半轴 (0.44, 0.76, 0.44)，rotZ 0.20 |
| 球 | (1.05, 0.40, 0.28) | r 0.40 |
| 立式圆环 | (0.12, 0.82, 0) | R 0.60 / r 0.22，rotX −0.05、rotY 0.10 |
| 六棱柱 | (-0.62, 0.17, 0.62) | 半径 0.30、半高 0.17、横放 |
| 圆角薄柱 | (1.52, 0.62, −0.02) | 半尺寸 (0.15, 0.62, 0.28)、圆角 0.04、rotZ −0.08 |
| 地板 | y=0 | 无限解析平面 |

用 `opU` 做精确并集，返回 `vec2(distance, id)`；法线用 4 次 SDF 的四面体差分，epsilon 0.0015；主 march 步进系数 0.72，命中阈值 0.0012，最多 64/96/104 步。

### 2.3 烟：2D FBM 图集三投影

- **CPU 生成 256² RGBA 可平铺 value-noise FBM**（周期 8/16/8/32；4/3/3/3 阶）：
  - R 低频形状、G 细节、B billow `1−|2n−1|`、A domain warp。
  - 生成 ~0.1–0.3 s，运行时只采样，不加载外部纹理。
- 每个采样 3 次纹理读取：`xz×0.55`（形状）、`xz×1.05`（A/R warp + 垂直 shear）、`xy×0.85`（细节）；`texture2D(..., 1.0)` 用 mip 1 平滑，避免高频“胡椒”。
- 指针扰动：屏幕坐标 → z=0.55 世界平面 → 对 `q.xz` 做旋转 + 径向推开，强度按 `exp(−r²·1.7)` 局部化，1–2 s 内衰减。
- 密度：
  - `base = 0.60·R + 0.25·G + 0.15·B`
  - `shape = smoothstep(0.50, 0.64, base)`
  - `vein = pow(1−|2·(0.60·G+0.40·A)−1|, 2)`
  - `dens = shape·(0.45+0.55·vein)·(0.40+0.60·detail)·0.7`
  - 边缘 `smoothstep(0, 0.055, −sd)`，保持玻璃表面清晰。
- 内部积分：10/16/18 步；`a = 1−exp(−dens·0.40)`；`acc += color·a·trans·1.05`；`trans *= 1−a·0.45`。
- 颜色：深蓝 → 紫 → 橙/白热核；`warm = smoothstep(0.68,0.92,0.55·shape+0.45·detail)`；热核值 >1，交给泛光。三套调色板（极光/冰蓝/余烬）。

### 2.4 玻璃 / 地板

- 玻璃：`fres = 0.035 + 0.965(1−N·V)^5`；IOR 1.46；色散 `disp = uRefraction·0.035`，R/G/B 三方向采样环境；150 次幂主光高光；边缘 = tint·pow(1−N·V,3)·0.34 + 冷蓝·pow(…,5)·0.42 + 窄白·pow(…,10)·0.16。
- 地板：反射射线 march 同一 SDF，0/28/32 步（低画质跳过）；命中按 `smokeColor × density` 着色；`fres=0.10+0.90(1−N·V)^5`；5 个高斯接触 AO 压暗落点；极低亮度径向 spill。
- 环境：暗室渐变 + 背后紫光 + 左暖/右冷 + 顶部柔光 + 两条极弱竖条；供折射/反射读取。

### 2.5 画质/降级

| 档位 | renderScale | 物体步 | 烟步 | 反射步 | 说明 |
| --- | ---: | ---: | ---: | ---: | --- |
| 低 | 0.46 | 64 | 10 | 0 | 跳过地板反射 |
| 中（默认） | 0.58 | 96 | 16 | 28 | 目标 60fps |
| 高 | 0.62 | 104 | 18 | 32 | 目标 30fps+ |

自动降档：每 2.8 s 检查；<27.5 FPS 且 scale>0.44 → −0.05；>56 FPS 且 scale<0.68 → +0.03（带冷却）。录屏时关闭自适应。

## 3. 参考实现

| 文件 | 作用 |
| --- | --- |
| [`threejs-top20-lab/demo/src/shaders.js`](../../../threejs-top20-lab/demo/src/shaders.js) | 全屏 raymarch / 玻璃 / 烟 / 地板 / 泛光 / 合成 |
| [`threejs-top20-lab/demo/src/noise.js`](../../../threejs-top20-lab/demo/src/noise.js) | 256² 可平铺 4 通道 FBM 图集 |
| [`threejs-top20-lab/demo/src/main.js`](../../../threejs-top20-lab/demo/src/main.js) | RT/相机/输入/UI/质量/自适应/测试钩子 |
| [`threejs-top20-lab/demo/tools/verify.cjs`](../../../threejs-top20-lab/demo/tools/verify.cjs) | Playwright 18 项验收 + 截图 + MP4/GIF |
| [`threejs-top20-lab/TECH.md`](../../../threejs-top20-lab/TECH.md) | 参考拆解、参数、性能、坑、许可 |
| [`threejs-top20-lab/docs/TOP20拆解.md`](../../../threejs-top20-lab/docs/TOP20拆解.md) | 20 条来源索引与评分 |
| [`threejs-water-clouds/TECH.md`](../../../threejs-water-clouds/TECH.md) | 半分辨率 HDR 全屏 pass + ACES 的思路来源（模式复用） |
| [`threejs-marble-race/tools/verify.cjs`](../../../threejs-marble-race/tools/verify.cjs) | Playwright 验收/截图/FPS 结构来源 |

## 4. 性能 / 证据【事实】

设备：Intel HD Graphics 6000（ANGLE OpenGL 4.1）、Chromium headful、1280×720、DPR 1、vsync 开；4 s rAF 采样；最终验收 loadavg ≈6.8–8.8；早期高负载调参时 11–13.7。

| 场景 | 分辨率 | 档位 | avg FPS | P95 | dc | 其他 | 来源 |
| --- | --- | --- | ---: | ---: | ---: | --- | --- |
| 黑镜玻璃静物 | 1280×720 | 高 0.62/104/18/32 | **60.0** | **18.6 ms** | 5 | 4 program；P99 19.9 ms | T-20261201-003 |
| 同上 | 1280×720 | 中 0.58/96/16/28 | **59.5** | **18.6 ms** | 5 | 默认档 | 同上 |
| 同上 | 1280×720 | 低 0.46/64/10/0 | ≈60 | ≈18.7 ms | 5 | 跳过反射 | 同上 |
| 同上 | 1280×720 | 中，关 vsync/限帧 | **358.9** | 2.79 ms | 5 | 余量参考 | 同上 |

- 烟噪 0.25 MiB（含 mip ≈0.33 MiB）；scene RT ≈3.0 MiB；bloom ≈0.34 MiB；总计 <4 MiB。
- Playwright：**19/19 PASS**；console error/warning 0、page error 0、external request 0；8 张截图（7×1280×720 + 1×720×1280）；MP4 10.0 s/4.73 MB；GIF 7.0 s/≈6.70 MB（720×405）。
- 录屏页因 Playwright 录制开销 ~23 FPS，**不作为性能结论**；性能只取独立 headful 页面。

## 5. 坑 / 限制（最重要）

1. **2D 烟噪频率太低 → 粉色牛奶**：`xz×0.135` 时整块物体只采到 0.07 UV，几乎常量；改为 0.55/1.05/0.85 + mip bias 1.0。
2. **阈值太硬 → 彩点/纸屑**：p90–p99 硬阈值把噪声断成点；改为 0.50–0.64 宽过渡 + ridged vein + domain warp。
3. **暖色 mask 过宽 → 橙色泥/熔岩灯**：`warm` 收紧到 0.68–0.92，主色改深蓝→紫；热核值 >1 交给 ACES。
4. **泛光过强 → 整个背景发紫**：阈值 1.2、强度 0.30；先压暗 env，再调泛光。
5. **石台底座抢重心**：删除，物体直接落在镜面地板；接触 AO 替代底座。
6. **地板反射把玻璃 tint 当烟色 → 背景大片红/紫**：反射必须乘烟密度（`s.rgb·s.a`），否则 density=0 时仍有亮斑。
7. **高画质 P95 超 30fps 硬线**：0.70/128/22/44 → 0.62/104/18/32，P95 34.4→18.6 ms。
8. **录屏 FPS ≠ 性能**：Playwright recordVideo 会锁 25fps/增开销；性能单独采样。
9. **WebGL2/HTTP**：ES module + import map 必须 HTTP；不支持 WebGL2 要显示降级面板，不要静默黑屏。
10. **许可**：参考是 WebGPU/WGSL 实验；只提取“玻璃包烟 + 黑镜 + 指针”的抽象，不复制 WGSL/几何/色板/品牌；参考帧只在 `/tmp`。

## 6. 复用 checklist

- [ ] 先确认参考许可；只提取抽象视觉语言，净室实现并记录“没有下载/复制/再分发”。
- [ ] 用 2D FBM 图集而不是 3D 纹理；3 次采样/步 + mip bias；频率 0.5/1.0/0.8 起步。
- [ ] 烟密度宽过渡 + ridged vein；颜色深蓝→紫→橙，热核 HDR；不要把暖色 mask 开太大。
- [ ] 玻璃 IOR 1.46 + RGB 色散 + 双层边缘；主光高光 pow 150。
- [ ] 地板反射乘密度；低画质跳过反射；接触 AO 用 5 个高斯。
- [ ] 半分辨率 HalfFloat scene RT + 1/3 bloom + ACES/sRGB 手写；draw calls 5。
- [ ] 画质三档 + 自适应；性能报 avg/P95/dc/program/loadavg，不只报平均。
- [ ] Playwright 检查：WebGL2、硬件 GPU、拖拽/滚轮/指针/暂停/配色、0 console/0 外链、≥6 张 1280×720、MP4/GIF 尺寸/时长。
- [ ] 录屏页 FPS 不作为性能结论。
- [ ] 复用本条目时，目标项目 `CREDITS.md` 注明 `game-tech/GT-R14` 与 T-20261201-003。

## 7. 许可 / 来源

- three.js r180：**MIT**（`threejs-top20-lab/demo/vendor/LICENSE-three.txt`）。
- 本项目代码、SDF 组合、噪声生成、配色、UI、品牌：原创。
- 参考视频/作者：只做抽象视觉研究；未下载/复制/再分发参考代码、WGSL、模型、贴图、字体、UI、品牌；参考帧只在 `/tmp`。
- 无外部字体/贴图/音频/CDN/付费依赖；运行时 0 外部请求。
