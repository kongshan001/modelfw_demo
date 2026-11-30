# GT-R13 · 溪流完整渲染对照（Mobile/Vulkan）

- 领域：rendering · 3D 场景 / 完整渲染
- 引擎/版本：Godot 4.6 stable · **Forward Mobile (Vulkan)** · 1280×720 / 1920×1080
- 来源任务：T-20261130-001（failed：API timeout）→ T-20261130-004（续跑，done）→ T-20261130-002（独立美术复评，done）
- 状态：**已实现；内部演示 APPROVE WITH CONCERNS；外放 5.6/10 REJECT**
- 适用：同一低模场景的“纯模型 vs 完整渲染”对照；暖阳/软阴影/树冠投影、雾/光束/DOF 近似、溪水/火/风动/光尘、Filmic 调色；Intel 集显 30fps+。
- 不适用：必须 GL Compatibility 的环境（本机 GL 直射光/阴影异常）；需要真实体积光/体积雾/SSR/真实 DOF 的写实场景。

## 1. 问题

参考视频展示“纯 albedo 模型 → 加材质/日光 → 加分屏景深 → 加水/火完整渲染”的过程。要在同一个原创低模场景、同一相机下用 `M` 键切换纯模型/完整渲染，并证明每个效果层都是真实增量，而不是单纯加亮/调色。

## 2. 方案 / 公式 / 参数

### 2.1 渲染器决策（关键）

- 任务首选 GL Compatibility；本机 **Godot 4.6 + Intel HD Graphics 6000 + macOS** 实测 GL 直射光/点光对地/盒无贡献、阴影不可见；同一最小场景切 **Mobile (Vulkan)** 立即正常。
- 最小复现：新空项目、同一脚本、环境光 0.05、DirectionalLight3D energy=3.0、OmniLight3D energy=3.0；GL 无直射贡献，Mobile 正常。
- 因此交付用 **Mobile (Vulkan)**；GL 的其余限制（无体积雾/SSAO/SSR/环境 DOF）仍按近似方案处理并逐项标注。
- 这是**本机/驱动/4.6 组合**的实测现象，不代表所有平台；若换 GL 正常的环境，把 `project.godot` 的 `renderer/rendering_method` 改回 `gl_compatibility` 即可，但真实直射光/阴影仍可能不可用。

### 2.2 场景构成

- 地形 84×84 m、100×100 网格、~20k 三角；高度函数 + 逐面顶点色（河槽/坡/林间空地/路）。
- 溪水/河床/焦散：水面宽 6.3 m、60+ 段；程序化 ribbon + `water.gdshader` / 焦散 ribbon。
- 木桥 14 块拱形桥板 + 横梁/栏杆/桥墩；树 20 棵（7 团树冠/棵）；草 2200 簇 MultiMesh（3 叶/簇，1 dc）；地面覆盖 130 处；石头 26 个（3 个 MultiMesh 变体）；蘑菇 15；倒木/火堆底座各 1；框景树冠 3 组；只投影叶隙 2 层圆盘 + 3 组稀疏树冠（layer 2，相机不可见）。
- 坐标：溪流沿 Z 轴蜿蜒，水面 `y=-0.42`，木桥 `z≈3.4`。

### 2.3 效果真实/近似/关闭

| 效果 | 状态 | 实现 |
| --- | --- | --- |
| 暖色方向光 | **真实** | `DirectionalLight3D`，15:30 默认，仰角约 44°，方位约 -59° |
| 软阴影 | **真实** | Mobile shadow map 1024，1 split，角直径 0.25°，blur 0.5，opacity 1.0 |
| 树冠林间投影 | **真实为主 + 辅助** | 树冠实时投影；layer 2 只投影叶隙面 + 地面烘焙叶影 0.38 + 低频斑驳 |
| 天空/环境光 | **真实** | 自定义 sky shader + `WorldEnvironment` 环境色；Filmic tonemap |
| 深度雾 | **真实** | `Environment` 深度雾，density 0.0042，暖色 |
| 高度雾/体积雾 | **关闭** | Mobile 不提供；低层雾用 3 张雾片近似 |
| 体积光束/丁达尔 | **近似** | 3 组 × 2 张宽软边 additive 交叉面片 + 流动噪声 + 近相机淡出；非体积光 |
| 雾片 | **近似** | 3 张软边世界面片，透明度 0.06 |
| 景深 DOF | **近似** | 全屏 canvas_item：屏幕纹理 4-tap 径向模糊，按屏幕半径加权；无深度 CoC |
| 溪水流动/泡沫 | **真实（程序化）** | 世界坐标双层 fbm + 顺流相位，岸边/细纹泡沫 |
| 水面折射 | **近似** | `hint_screen_texture` 后缓冲 UV 位移（0.012），偏青染色，6% 混合 |
| 水面反射 | **近似** | 菲涅耳 + 解析天空色 + 太阳高光/碎钻；无平面反射/SSR |
| 焦散 | **近似（程序化）** | 河床 additive 焦散网 + 水面微弱同频闪烁 |
| 火苗 | **真实（shader）** | 5 张交叉面片 + 泪滴形 alpha + 向上流动色带 + additive |
| 余烬/烟 | **真实（CPU 粒子）** | 36 余烬 + 16 烟，`CPUParticles3D` 软纹理 billboard |
| 火光 | **真实** | 1 个 `OmniLight3D`，range 8.5，能量 2.0 闪烁；无阴影 |
| 风动草/树冠 | **真实（顶点 shader）** | 草 UV 高度权重、树冠世界位置相位；纯模型下陶土覆盖关闭 |
| 风动光尘 | **真实（CPU 粒子）** | 90 个 additive 软光点，盒形发射区 |
| 调色/对比 | **真实（后处理）** | 冷暗部/暖高光、对比、饱和、暗角、细颗粒 |
| Glow | **关闭** | 用火堆光晕面片代替；避免额外全屏 pass |
| SSAO/SSIL/SSR/SDFGI | **关闭** | Mobile 不提供或成本过高 |

### 2.4 关键参数

- 相机 FOV 36°，默认 yaw 33°/pitch 25°/dist 24/focus (0.4,1.45,1.6)；左键环绕、滚轮 8–36 m。
- 日光 08:00–18:00，默认 15:30；颜色 `#ffc985 → #fff0cf`，能量 1.62–2.00；环境色 `#b7c4b8`，能量 0.22–0.28；冷补光 0.12；Filmic 曝光 1.09。
- 雾：深度指数雾 density 0.0042；fog light `#e6c28f`；sun scatter 0.18；sky affect 0.20；aerial 0.12。
- 伪光束：3 个锚点 × 2 张交叉面片，长 10.5 m、宽 1.45–2.10 m、强度 0.075；近相机 2.2–6.5 m 淡出。
- 阴影：`directional_shadow/size=1024`，`SHADOW_ORTHOGONAL`，max distance 62，caster mask layers 1+2；相机 cull mask=1。
- 水面：deep `#0a2833`、shallow 青绿、foam 0.30、opacity 0.92、flow_speed 1.0、wave_strength 0.42、refraction 0.012。
- 火堆 (-5.2, terrain, 4.8)，暖色 `#ff9a45`，火苗 0.52/0.62；草 2200/树 20/石 26/蘑菇 15/地面覆盖 130。
- 后处理：DOF 4 taps，径向 0.7–3.6 px、边缘权重上限 0.80；对比 +18%，饱和 ×1.25，暖高光 `(1.09,1.00,0.88)` + 暖偏 `(1.03,1.005,0.965)`，暗角 0.22，颗粒 0.004。
- 分辨率策略：宽度 <1600 开 2× MSAA；≥1600 关 MSAA。

## 3. 参考实现

| 文件 | 作用 |
| --- | --- |
| [`godot-forest-stream-render/scripts/main.gd`](../../../godot-forest-stream-render/scripts/main.gd) | 太阳/阴影/相机/模式切换 |
| [`godot-forest-stream-render/scripts/world_builder.gd`](../../../godot-forest-stream-render/scripts/world_builder.gd) | 地形/树/草/石/蘑菇/桥/火堆 |
| [`godot-forest-stream-render/shaders/water.gdshader`](../../../godot-forest-stream-render/shaders/water.gdshader) | 流动/泡沫/折射/反射/焦散 |
| [`godot-forest-stream-render/shaders/post_fx.gdshader`](../../../godot-forest-stream-render/shaders/post_fx.gdshader) | DOF/调色/暗角/颗粒 |
| [`godot-forest-stream-render/scripts/fx.gd`](../../../godot-forest-stream-render/scripts/fx.gd) | 火/余烬/烟/光尘 |
| [`godot-forest-stream-render/tools/probe_forest_stream.gd`](../../../godot-forest-stream-render/tools/probe_forest_stream.gd) | 真实 GPU 720/1080 性能 |
| [`godot-forest-stream-render/tools/smoke_forest_stream.gd`](../../../godot-forest-stream-render/tools/smoke_forest_stream.gd) | 77 checks |
| [`godot-forest-stream-render/docs/TECH.md`](../../../godot-forest-stream-render/docs/TECH.md) | §1–§10 决策/效果/参数/性能/限制 |
| [`godot-forest-stream-render/docs/art-review-final-T-20261130-002.md`](../../../godot-forest-stream-render/docs/art-review-final-T-20261130-002.md) | 5.6/10 REJECT、P0/P1、参考对照 |
| [`godot-forest-stream-render/docs/fps.txt`](../../../godot-forest-stream-render/docs/fps.txt) | 原始帧率 |

## 4. 性能与证据【事实】

| 场景 | 分辨率 | avg FPS | p95 | draws | tris | 来源 |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| 完整渲染 | 1280×720 | **54.7** | 26.5 ms | 79 | 105,324 | T-20261130-004 / fps.txt |
| 纯模型 | 1280×720 | **125.2** | 13.8 ms | 30 | 78,228 | 同上 |
| 完整渲染 | 1920×1080 | **32.3** | 37.0 ms | 79 | 105,324 | 同上 |

- 720p 完整渲染稳定 30+；1080p 平均过 30，但 **p95 37.0ms ≈ 27fps**，不满足严格 30fps 峰值要求；共享主机历史采样 720p 46.7–60.9、1080p 28.7–34.6。
- Smoke：`checks=77 failures=0 / FOREST_STREAM_SMOKE_OK`；headless/真实 GPU 300/600 帧 0 脚本/着色器错误。
- 美术复评：**5.6/10 REJECT（外放）**，内部演示 APPROVE WITH CONCERNS。P0：水面 3m 云斑且不接树影；树冠 1–2px 屏幕门/摩尔纹。P1：影调压缩 + 过饱和（L* p95 51.6 vs 参考 77.6；饱和 >0.7 占 10.6% vs 参考 0.4%）；1080p p95 37.0ms。
- before/after 是真实增量：纯模型 L* 83.1 / 饱和 0.04 / 30 dc → 完整 L* 38.9 / 0.58 / 79 dc；阴影、水、火、雾、粒子、调色都实际增加。

## 5. 坑 / 限制

1. **GL Compatibility 直射光/阴影异常**：本机实测；若验收强制 GL，需要另做纯 shader 伪光/伪影。
2. **1080p p95 失守**：平均 32.3 但 p95 37.0ms；要么降效果/分辨率，要么明确标“平均达标、峰值不达标”。
3. **DOF 不是真实 CoC**：全屏 4-tap 径向模糊，边缘柔化；不能宣称“浅景深”。
4. **反射/折射是近似**：无平面反射、无深度/法线正确的真实折射。
5. **光束/雾/焦散是程序化面片**：大角度侧看会偏“面片感”；不是体积渲染。
6. **水面是 P0**：云斑方向不对 + 不接树影；参考的叶片形斑驳没有完全复现。
7. **树冠摩尔纹**：1–2px 屏幕门/摩尔纹需要改叶片几何/AA/密度，不是调色能修。
8. **draws 口径**：probe 79 与窗口 HUD 131 不同（HUD/2D/后处理/测量视口），报告时要写清是哪个口径。

## 6. 复用 checklist

- [ ] 先做“纯模型 vs 完整”同机位对照；确保差异来自效果层，不是单纯加亮。
- [ ] 在目标机先验证 GL 直射光/阴影；异常就切 Mobile，并记录是环境相关。
- [ ] 效果分“真实/近似/关闭”，在 TECH/README 逐项标注，不把近似说成真实。
- [ ] 阴影 1 split 1024 起步；树冠用实时影 + 叶隙面 + 烘焙斑驳。
- [ ] 水/火/雾/粒子/调色按层加；每层单独截图/性能对照（至少 720p）。
- [ ] DOF/反射/折射/光束写清近似方式；不要宣称体积光/真实 DOF。
- [ ] 1080p 报 avg + p95；p95 不达标就如实写。
- [ ] 外放前做 25%/100%/4× 与 L*/饱和/白斑统计；P0 全关才签样。

## 7. 许可 / 来源

- 代码/场景/几何/贴图：本项目原创；参考视频只研究“纯模型→完整渲染”的抽象流程与视觉语言，未复制素材/代码。
- Godot 4.6 MIT；无第三方运行库。
- 复用参数/效果分层时，在目标项目 `CREDITS.md` 注明 `game-tech/GT-R13` 与 T-20261130-004；外放结论引用 T-20261130-002。
