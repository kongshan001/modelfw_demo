# 十层光影 · 河谷光照对照（Godot 版）

**同一座原创低模河谷，十个可开关的光照/后处理层。** 用 Godot **4.6 / GL Compatibility** 重做仓库里的 three.js 十层光照 demo：从「基础环境光 + 顶光」的灰平基线开始，逐层叠出太阳与影子、天光、冷暖分离、AO、色调映射、雾、轮廓光、辉光、动画、调色与暗角；三处机位分别看影子落点、桥脚接触暗部、提灯轮廓光与辉光。

> 参考：B 站 **BV1wKkCz7EGF**《AI做游戏  3D画面怎么做出高级感》（UP 做游戏的花生，2026-12-03，90.7 s）。
> 本文是父任务 `T-20261204-004`（[three.js 版](../threejs-lighting-layers/README.md)）的 **Godot 移植**；只复用十层分解 / 三处观察点 / 参数重标定，场景/角色/UI/代码为本项目重写，没有导入参考或 three.js 版素材。
> 全部几何程序化生成；无第三方运行时依赖、无 CDN、无外部模型/贴图/字体文件。

## 效果展示

### 全关 vs 全开（同一机位、隐藏界面）

![全关：基础环境光 + 顶光](shots/00_clean_all_off.png)

![十层全开：暖阳、蓝影、接触 AO、雾、辉光、调色](shots/07_clean_stones.png)

### 提灯特写（轮廓光 + 辉光）

![提灯特写](shots/09_clean_lantern.png)

![10 秒演示 GIF](media/lighting-layers-godot-10s.gif)

[完整视频（MP4，10 s，1280×720）](media/lighting-layers-godot-10s.mp4)

> 截图/视频来自真实 GPU（Intel HD Graphics 6000 / OpenGL 4.1 / GL Compatibility），不是 mockup。
> 视频序列：全关 → 十层逐个打开（UI 同步）→ 隐藏 UI → 桥脚 → 提灯 → 踏脚石。
> 截图右上角/视频里的 FPS 药丸是录制瞬间读数，**不是性能结论**；性能见下方独立采样。

## 快速开始

```bash
cd godot-lighting-layers
godot --path . --resolution 1280x720
```

- Godot **4.6 stable**；`project.godot` 使用 **GL Compatibility**；1280×720 逻辑画布，`canvas_items` 拉伸。
- 无外部字体文件：运行时用 macOS/Linux 系统 CJK 字体回退（PingFang SC / Noto Sans CJK 等）。
- 本机 GL Compatibility 的直射光/SSAO 不可用；本项目用自算光照 + 投影影贴片 + 顶点/接触 AO，详见 [TECH §4](TECH.md#4-gl-compatibility-限制与-fallback) 与 [GL 探针](docs/gl-probe.md)。

## 操作

| 操作 | 说明 |
| --- | --- |
| 十层开关 | 左侧面板 01–10；每层一行，带一句“它改变了什么” |
| 全关 / 全开 / 重置 | 全关=基础环境光+顶光；重置=十层全开+默认参数+踏脚石机位+高质量 |
| 机位 | 踏脚石（`1`）/ 桥脚（`2`）/ 提灯（`3`），1.15 s 平滑过渡 |
| 参数 | 曝光、雾密度、辉光强度、AO 半径、太阳角度、冷暖色温（实时） |
| 质量档 | 高（全阴影 + AO 贴片 + 全辉光）/ 中（减阴影）/ 低（关 AO 贴片、辉光 45%、阴影精简） |
| 隐藏界面 | `H` 或右上角按钮；H 恢复 |
| 快捷键 | `1/2/3` 机位、`A` 全关、`F` 全开、`R` 重置、`H` 隐藏 UI |

## 十层

| # | 层 | 它改变了什么 | Godot 实现 |
| --- | --- | --- | --- |
| 01 | 太阳和影子 | 给画面方向与落点；长影从角色/树/桥落到地面 | unshaded 自算暖平行光 + 地形贴合的投影影条带；同时保留 `DirectionalLight3D`（cast shadow / 4-split / bias / normal bias）作规范路径 |
| 02 | 天光 | 阴影不再死黑，暗部有天空蓝和地面反弹 | WorldEnvironment sky + 自定义 `sky.gdshader`；自算 ambient sky/ground 能量 |
| 03 | 冷暖分离 | 亮面暖、暗面冷，前后层次被拉开 | 暖主光 + 冷补光 + ambient sky/ground 色温；`warmth` 滑杆 |
| 04 | 环境光遮蔽 | 柱脚/石缝/树根接触处压暗，物件像坐在地上 | GL 无 SSAO → 顶点烘焙 AO + 接地物一圈接触 AO 贴片（MultiMesh，半径可调） |
| 05 | 色调映射 | 高光滚降，瀑布/灯笼亮部不再糊成白块 | `Environment` ACES + exposure；关闭时 LINEAR |
| 06 | 雾 | 近处清晰、远山/瀑布退淡，画面有纵深 | 所有世界 shader 内的距离雾（`1-exp(-d²·dist²)`）；水流/瀑布/草同步 |
| 07 | 轮廓光 | 角色/灯笼/桥木从背景里跳出来 | 空间 shader 的菲涅尔项，只给角色/灯笼/桥木（顶点 alpha 保留 AO） |
| 08 | 辉光 | 灯笼与水面高光外溢，有空气感 | `Environment` glow（HDR 自发光 + additive 光晕球） |
| 09 | 动起来 | 水波/瀑布/草/灯摆/小旅人跳石/尘埃 | time uniform + 程序化动画；关闭即冻结（animTime=0） |
| 10 | 调色 + 暗角 | 绿色降饱和、冷暗部/暖高光、四角压暗 | CanvasLayer 全屏 `canvas_item` 后处理（屏幕纹理），不作用 UI |

### 三处机位

- **踏脚石**：小旅人跳上踏脚石；看影子落在石面/水面，以及桥、瀑布、吊灯同框。
- **桥脚**：贴近木柱与岩石的接触处；看 AO 把接触压暗一圈，以及桥影/柱影在水面与沙地。
- **提灯**：灯笼占画面约 40%，背后是深色树丛；看轮廓光/辉光的边界。

## 性能（真实 GPU）

采样口径：**Godot 4.6 / GL Compatibility / Intel HD Graphics 6000 / OpenGL 4.1 / SubViewport 1280×720 / vsync off / 预热 75 帧 + 采样 300 帧**，UI 与十层全开；loadavg **2.29 / 2.60 / 2.96**（采样时）。

| 质量档 | 平均 FPS | 平均 | P95 | P99 | Draw calls | 三角面 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 高 · 全阴影 + AO 贴片 | **112.8** | 8.87 ms | **14.31 ms** | 23.27 ms | 122 | 40,270 |
| 中 · 减阴影 | **114.7** | 8.72 ms | **15.57 ms** | 19.26 ms | 122 | 40,264 |
| 低 · 关 AO 贴片 / 辉光 45% / 阴影精简 | **107.3** | 9.32 ms | **16.30 ms** | 22.63 ms | 121 | 39,484 |

- 目标 Intel 30fps+，实测三档均远超；低质量档因 GPU 已经轻载，绝对 FPS 受采样噪声影响，数值不代表“降档更慢”的结构结论。
- 原始数据：[`docs/perf.json`](docs/perf.json)。
- 截图里的 FPS/ms 是截图写盘瞬间的读数；本表来自独立 perf 工具。

## GL Compatibility 限制与 fallback

| 项 | 本机探针结果 | 本项目处理 |
| --- | --- | --- |
| 直射光/阴影 | `DirectionalLight3D` / `OmniLight3D` 对 StandardMaterial 与自写 `light()` 都不产生可测照明（Intel HD 6000 / OpenGL 4.1） | 保留规范灯节点与 cast shadow/bias 参数；视觉用 **unshaded 自算太阳/天光/冷暖** + **贴合地形的投影影条带**；TECH/探针留档 |
| SSAO | `Environment.ssao_enabled` 无效果（GL Compatibility 不支持屏幕空间 AO） | **顶点烘焙 AO + 接触 AO 贴片**；AO 半径滑杆控制贴片尺寸 |
| Glow | 可用（HDR 自发光 + `Environment.glow`） | 原生 glow + 灯笼 additive 光晕球 |
| Sky shader | 可用（`shader_type sky`） | 自定义天空 shader（灰平 ↔ 蓝顶暖地平线 + 太阳盘） |
| ACES / exposure | 可用（`Environment.tonemap_mode`） | 第 5 层直接切换 ACES/LINEAR |
| 屏幕纹理后处理 | 可用（`hint_screen_texture`） | 第 10 层 CanvasLayer 调色+暗角 |
| 雾 | 本项目用 shader 距离雾（不依赖 Environment fog） | 第 6 层可开关，水/瀑布/草一致 |
| Engine fog | 可用（探针 1 中可见），但自定义 unshaded shader 不会自动接收 | 统一用自定义距离雾，避免双重雾 |

完整探针命令与结论见 [`docs/gl-probe.md`](docs/gl-probe.md)；映射与参数见 [`TECH.md`](TECH.md)。

## 验收与复现

```bash
cd godot-lighting-layers
# 导入 + headless 600 帧（0 SCRIPT ERROR）
godot --headless --path . --editor --quit
godot --headless --path . --quit-after 600

# 189 项 smoke，末行 LIGHTING_LAYERS_SMOKE_OK
godot --headless --path . -s tools/smoke_lighting_layers.gd

# 真实 GPU 十层/三机位/参数/质量档截图（24 张 1280×720）
godot --path . --resolution 1280x720 --fixed-fps 60 -s tools/screenshot_lighting_layers.gd
python3 tools/image_diff.py

# 真实 GPU 性能（高/中/低，1280×720）
godot --path . --resolution 1280x720 -s tools/perf_lighting_layers.gd

# 10 s 演示（Movie Maker → MP4/GIF）
godot --path . --resolution 1280x720 --fixed-fps 30 --write-movie /tmp/llighting.avi --quit-after 336 -- --autoplay
bash tools/build_media.sh /tmp/llighting.avi
```

最近一次事实：

| 检查 | 结果 |
| --- | --- |
| headless 600 帧 / 真实 GPU autoplay 900 帧 | 0 `SCRIPT ERROR` / 0 `SHADER ERROR` / 0 `^ERROR:` |
| smoke | **189 checks / 0 failures**，`LIGHTING_LAYERS_SMOKE_OK` |
| 截图 | 24 张 1280×720（全关/十层累积/全开/三机位/干净图/低质量/motion 开+关） |
| 逐层像素差 | **10/10 可测**（最小 rim 1.60 mean / 1.90% changed>4） |
| 全开 vs 全关 | mean **43.25** / changed>4 **89.89%**（干净图，隐藏 UI） |
| 动起来 | 开 mean 3.62 / 8.97%；关 mean 0.00 / 0.00% |
| 真实 GPU 性能 | 高 112.8 FPS / P95 14.31ms；中 114.7 / 15.57；低 107.3 / 16.30；122 dc / 40,270 tris |
| 媒体 | MP4 10.0 s / 5.3 MB；GIF 10.0 s / 6.1 MB（≤8 MB） |

原始证据：[`shots/diff-report.json`](shots/diff-report.json)、[`docs/perf.json`](docs/perf.json)。

## 结构

```text
scenes/main.tscn           主场景（Node3D + main.gd）
scripts/main.gd            环境/十层/机位/参数/质量/中文 UI/主循环/autoplay
scripts/world.gd           程序化河谷/小旅人/吊灯/水/瀑布/草树/投影影/接触 AO/动画
shaders/lit_lowpoly.gdshader   主世界自算光照（太阳/天光/冷暖/rim/AO/雾）
shaders/sky.gdshader       天空 shader（灰平 ↔ 蓝顶暖地平线 + 太阳盘）
shaders/water.gdshader     水面波/菲涅尔/高光/流动带/雾
shaders/waterfall.gdshader 瀑布滚动条纹
shaders/grass.gdshader     草风摆 + 自算光照
shaders/decal.gdshader     接触 AO/角色影
shaders/shadow_strip.gdshader 贴合地形的太阳投影影
shaders/lantern_glass.gdshader 灯笼 HDR 玻璃/灯芯
shaders/halo.gdshader      灯笼加法光晕
shaders/post_grade.gdshader 调色 + 暗角（CanvasLayer 屏幕纹理）
tools/smoke_lighting_layers.gd  189 项 headless smoke
tools/screenshot_lighting_layers.gd 真实 GPU 24 张截图
tools/image_diff.py        逐层/全开全关/motion 像素差异
tools/perf_lighting_layers.gd 高/中/低性能采样
tools/build_media.sh       AVI → MP4/GIF
shots/                     24 张 1280×720 + diff-report.json
media/                     10 s MP4 + GIF
docs/                      参考拆解 / 来源对照 / GL 探针 / 迭代记录 / perf.json
```

## 文档

- [参考拆解](docs/参考拆解.md) — 层顺序、三机位、事实/推断/未获取
- [复刻来源与效果对照](docs/复刻来源与效果对照.md) — 来源 → 原效果 → 我们的实现 → 差异
- [GL Compatibility 探针](docs/gl-probe.md) — 直射光/SSAO/glow/sky/ACES/屏幕后处理实测
- [TECH](TECH.md) — Three.js→Godot 映射、参数、性能、验收、许可
- [迭代记录](docs/迭代记录.md) — 参数调整与踩坑
- [场景终审与整改 brief](docs/art-review/场景终审与整改brief.md) — 独立美术复评 **4.53/10（REJECT 外放）**、P0×3/P1×3/P2×2、量化指标与验收线（2026-12-05）
- [CREDITS](CREDITS.md) — 许可与原创声明

## 许可 / 原创边界

- **代码/几何/材质/UI/文案/角色**：本项目原创；没有第三方模型、贴图、字体文件、音频；纹理在运行时程序化生成。
- Godot Engine 4.6（MIT）；系统 CJK 字体仅在运行时回退，不随项目分发；ffmpeg 仅用于媒体编码，不是运行时依赖。
- 参考视频只做机制/视觉语言研究；没有复制其角色/场景/材质/UI/品牌/水印；参考帧不进入本项目。
- 父项目 three.js 版与本项目同属 `T-20261204-004` 线程；本项目是 Godot 重写，不复制 three.js 代码/素材。
- 详见 [CREDITS.md](CREDITS.md) 与 [复刻来源与效果对照](docs/复刻来源与效果对照.md)。

## 已知限制

1. **影子是投影贴片，不是实时 shadow map**：本机 GL 直射光不可用；影子贴合地形/水面且随太阳角度重建，但没有真实遮挡（角色不会被桥/树投到）。真机/其他驱动可切回引擎阴影路径。
2. **AO 是顶点烘焙 + 接触贴片**，不是屏幕空间 AO；大件物体之间的相互遮挡只做了接地一圈。
3. **灯笼光晕球有 facet 感**（低模），Bloom 是 `Environment.glow` 的原生实现，不是自写 mip 链。
4. **水/瀑布是自写 unshaded shader**，没有真实反射/折射；水面高光偏风格化。
5. **性能数字来自共享构建机 + SubViewport**；窗口缩放/HiDPI 下需复测；低质量档的 FPS 受采样噪声影响，不代表降档结构结论。
6. **截图里的 FPS/ms 是截图瞬间**，不是性能结论；正式数据见 `docs/perf.json`。
7. **未做独立美术复评/盲测**；数值和媒体证据 ≠ 外放审美通过。
8. 无音频/手柄/触控/存档；UI 中文依赖系统 CJK 字体。
