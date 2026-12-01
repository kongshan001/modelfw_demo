# 棱镜容器 · PRISM VESSEL

**把烟封进玻璃里。** 黑镜房间、五组玻璃几何体、翻涌的紫/蓝/橙体积烟——单页 Three.js/WebGL2 实时着色实验。

> 复刻来源：B 站 **BV1mF1ozBEeH**《AI & Three.js & 3D 每日精选 Top 20（第30期）》的 **Top 19**（Luis Bizarro《Glass Smoke》，04:10–04:24）。
> 该合集共 20 条；本仓库先交付 **Top 19**，其余 19 条的逐条拆解、评分与“下一单”建议见 **[docs/TOP20拆解.md](docs/TOP20拆解.md)**。
> 只提取“玻璃包烟 + 黑镜房间 + 指针扰动”的抽象语言；几何、色板、噪声、UI、品牌全部原创，未使用参考代码/模型/贴图。

## 效果展示

![极光 · 主视觉](demo/shots/01_hero_1280x720.png)

![冰蓝 · GLACIER](demo/shots/02_glacier_1280x720.png)

![余烬 · EMBER](demo/shots/03_ember_1280x720.png)

![10 秒演示 GIF](demo/media/prism-vessel-7s.gif)

[完整视频（MP4，1280×720，10 s）](demo/media/prism-vessel-10s.mp4)

---

## 快速开始

```bash
cd threejs-top20-lab/demo
python3 -m http.server 8791
# 浏览器打开 http://127.0.0.1:8791/
```

- **必须用 HTTP** 打开（ES module + import map；`file://` 会被浏览器拦截）。
- 需要 **WebGL2**；不支持时页面显示中文降级说明。
- 无构建、无 CDN、无网络请求；three.js r180 本地 vendored（MIT）。
- 桌面 Chrome / Edge / Firefox / Safari 最新版；1280×720 优先，支持触摸（单指环绕、双指缩放）。

## 操作

| 输入 | 作用 |
| --- | --- |
| 拖拽 / 单指拖动 | 环绕相机 |
| 滚轮 / 双指捏合 | 缩放 |
| 移动指针 | 在玻璃内部制造烟雾涡流（指针扰动） |
| `Space` | 暂停 / 继续烟雾时间 |
| `R` | 重置相机与参数 |
| `H` | 隐藏 / 显示 HUD |
| `1 / 2 / 3` | 低 / 中 / 高画质 |
| `C` | 循环配色（极光 / 冰蓝 / 余烬） |

参数面板另有：烟雾浓度、流动速度、折射强度、泛光、渲染倍率、自动降档、暂停、重置。

## 它是什么

- **5 组原创 SDF 玻璃体**：拉长八面体、球、立式圆环、横放六棱柱、圆角薄柱；没有模型/贴图资产。
- **体积烟**：256×256 RGBA 可平铺 FBM 图集，在折射射线内部沿 10–18 个采样点积分；domain warp + 垂直 ribbon + 指针涡流；HDR 三调色板。
- **玻璃**：Fresnel 反射、IOR 1.46 折射、RGB 色散、双层边缘、主光高光。
- **黑镜地板**：解析平面 + 低步数反射 raymarch + 接触 AO。
- **后处理**：半分辨率 HDR → 阈值泛光 → 双向 5-tap → ACES + 暗角 + grain；不用任何后处理库。
- **性能**：渲染倍率 0.46–0.62 自适应；低/中/高预设；自动降档防掉帧。

## 性能（真实 GPU）

设备：**Intel HD Graphics 6000**（ANGLE OpenGL 4.1），Chromium headful，**1280×720**，DPR 1，vsync 开；4 s rAF 采样，最终验收时 `loadavg ≈ 6.8–8.8`（早期高负载调参时 11–13.7）。

| 档位 | 渲染倍率 | 平均 FPS | P95 帧时间 | 备注 |
| --- | ---: | ---: | ---: | --- |
| 高 | 0.62 | **60.0** | **18.6 ms** | 104/18/32 步 |
| 中（默认） | 0.58 | **59.5** | **18.6 ms** | 96/16/28 步 |
| 低 | 0.46 | ≈60 | ≈18.7 ms | 64/10/0 步 |
| 中（关 vsync/限帧） | 0.58 | **358.9** | 2.79 ms | 余量参考 |

- draw calls = 5，4 个 shader program；几何在 fragment 内解析，不随玻璃数量增长。
- 录屏页因 Playwright 录制开销会掉到 ~23 FPS；性能数字只取独立页面采样。
- 更弱 GPU 上默认“自动降档”会降低渲染倍率；本表只代表本机。

## 验收

```bash
cd threejs-top20-lab/demo
node tools/verify.cjs
```

最近一次结果：**19/19 检查通过**；console error 0 / warning 0 / page error 0 / external request 0；8 张截图（7×1280×720 + 1×720×1280）；MP4 10.0 s / 4.73 MB；GIF 7.0 s / ≈6.70 MB / 720×405。详见 [`demo/shots/verify-report.json`](demo/shots/verify-report.json)。

检查覆盖：WebGL2 + 硬件 GPU、4 个 program、拖拽环绕、滚轮缩放、指针涡流、暂停时间冻结/恢复、配色按钮、FPS 高/中档 30fps+、6 张以上 1280×720 截图、零 console/外链。

## 目录

```text
threejs-top20-lab/
├── README.md                 # 本文件
├── TECH.md                   # 参考拆解、复用、渲染管线、性能、许可
├── CREDITS.md                # 署名与参考边界
├── docs/
│   ├── TOP20拆解.md          # 20 条时间码/技术/评分/选中与被否理由
│   └── 迭代记录.md           # 视觉调参与 before/after
└── demo/
    ├── index.html / style.css
    ├── src/                  # main.js / shaders.js / noise.js
    ├── vendor/               # three.js r180 (MIT)
    ├── tools/verify.cjs      # Playwright 验收 + 截图 + MP4/GIF
    ├── shots/                # 截图 + 验收 JSON
    └── media/                # 10s MP4 / 7s GIF
```

## 已知限制

- 烟是 **2D FBM 图集在三投影平面上的近似体积**，不是真 3D 体积；极端侧视角会有切片感。
- 玻璃折射只采样解析环境 + 色散，不做屏幕空间折射/吸收；地板反射是低步数 raymarch，未做 glossy 模糊。
- 参考是 WebGPU/WGSL；本实现是 WebGL2 GLSL，以覆盖更广的浏览器。
- 无音频、WebGPU 路径、移动端真机回归；触摸已实现但只做了桌面自动化验证。
- 参考机位固定且无 UI；本实现的轨道相机、指针涡流、三套配色、参数面板是主动扩展。

## 原创与许可

- 代码、SDF 组合、噪声生成、配色、UI、品牌“PRISM VESSEL / 棱镜容器”均为本项目原创。
- three.js r180：**MIT**，[`demo/vendor/LICENSE-three.txt`](demo/vendor/LICENSE-three.txt)。
- 参考视频/作者只做抽象视觉研究；参考帧仅在 `/tmp`，仓库 0 参考帧；未下载/复制/再分发参考代码、WGSL、模型、贴图、字体、UI、品牌。
- 无外部字体/贴图/音频/CDN/付费依赖；运行时 0 外部请求。

更多：**[TECH.md](TECH.md)** · **[TOP20拆解](docs/TOP20拆解.md)** · **[迭代记录](docs/迭代记录.md)** · **[CREDITS](CREDITS.md)**
