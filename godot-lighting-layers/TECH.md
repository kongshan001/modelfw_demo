# TECH — 十层光影 · 河谷光照对照（Godot 版）

> 任务：**T-20261205-001**（父线程 **T-20261204-004**，three.js 十层光照）· 2026-12-05
> 引擎：**Godot 4.6 stable** · **GL Compatibility** · 1280×720 · 无第三方运行时依赖
> 参考：B 站 **BV1wKkCz7EGF**（90.7 s，UP 做游戏的花生，2026-12-03）；只做机制/视觉语言研究。
> 相关文档：[参考拆解](docs/参考拆解.md) · [复刻来源与效果对照](docs/复刻来源与效果对照.md) · [GL 探针](docs/gl-probe.md) · [迭代记录](docs/迭代记录.md) · [CREDITS](CREDITS.md)

## 1. 为什么是 Godot 版

1. **用户明确要求**：2026-12-05「用 godot 来复刻」；仓库默认引擎即 Godot 4.6 + GL Compatibility。
2. **便于后续关卡化**：three.js 版是单页演示；Godot 版可直接加角色控制、相机、关卡流与真实灯光路径。
3. **复用父任务抽象**：十层分解、三处观察点、参数重标定、质量档与验收口径；**不复制 three.js 代码/资产**，GDScript/shader/几何全部重写。
4. 本任务只做十层光照；若用户另指 PixelBreath 改 Godot，另行建单。

## 2. 复用与新做（tech_refs / asset_ids）

| 类别 | 内容 |
| --- | --- |
| `tech_refs` | **GT-R16**（十层光照分层 + 逐层对照的参数/顺序/三机位/差异验收）；**GT-T01**（任务→README 媒体→QA 门禁/交付流程）；新增 **GT-R17**（本项目的 Godot GL 十层 fallback 方案） |
| 项目参考 | `threejs-lighting-layers/TECH.md`（父版十层参数、三机位、差异阈值）；`godot-marble-race/TECH.md`（GL Compatibility 直射光失效、unshaded/顶点光、SubViewport 截图/性能/headless smoke/Movie Maker 流程）；`godot-fairway-nine/scripts/main.gd`（GL Environment sky/fog/glow/tonemap 用法与 unshaded 场景）；`godot-garden/docs/2026-10-29-废墟花园技术方案.md` §7.1（同机 GL 直射光失效的最小复现） |
| `asset_ids` | **无**。没有使用 `game-assets/` 的 GLB；河谷、角色、灯笼、草树、水、瀑布、天空全部运行时程序化生成。没有 KayKit/Fox 或外部贴图/字体/音频。 |
| 直接复用 | Godot 4.6 Engine（MIT）；macOS 系统 CJK 字体（运行时回退，不入库）；ffmpeg（仅编码媒体）。 |
| 真新做 | 河谷/小旅人/吊灯的 GDScript 程序化构建；unshaded 自算光照 shader；天空/水/瀑布/草/投影影条带/接触 AO/灯笼玻璃/光晕/调色后处理 shader；十层控制器/三机位/六参数/质量档/中文 UI；headless smoke、逐层截图、差异、性能与媒体工具。 |
| 未使用 | 不使用参考视频的角色/场景/材质/UI/品牌/帧；不导入 three.js 版代码/素材；无 CDN；无 addons。 |

## 3. GL Compatibility 关键发现（本机）

探针环境：Godot 4.6 / **OpenGL API 4.1 INTEL-18.8.16** / **Intel HD Graphics 6000** / GL Compatibility。完整命令与证据见 [docs/gl-probe.md](docs/gl-probe.md)。

| 项 | 结果 | 结论 |
| --- | --- | --- |
| `DirectionalLight3D` + `StandardMaterial3D` + cast shadow | 无方向性、无影子；加 ambient 后只剩平光 | 本机 GL 直射光不可用（与 godot-garden/godot-fairway-nine 记录一致） |
| 自写 spatial `light()` + `DIFFUSE_LIGHT` | 无可测直射贡献（加 ambient 后仍平） | 不能靠引擎 light 路径；必须自算 |
| `Environment.ssao_enabled` | 无画面变化、无报错（GL 不支持 SSAO） | AO 用顶点烘焙 + 接触贴片 |
| `Environment.glow` + HDR 自发光 | 可用（probe 中强发光） | 第 8 层用原生 glow + additive 光晕球 |
| `shader_type sky` 自定义天空 | 可用 | 第 2 层用 sky shader |
| `Environment.tonemap_mode` ACES | 可用 | 第 5 层切换 ACES/LINEAR |
| `canvas_item` `hint_screen_texture` | 可用（probe 的暗角生效） | 第 10 层用 CanvasLayer 屏幕后处理 |
| `Environment` 深度雾 | 探针可见（第一版 probe 草地远处退淡） | 自定义 unshaded shader 不自动接收雾；统一改 shader 距离雾 |

**设计决策**：真实 `DirectionalLight3D`、`OmniLight3D` 节点照常创建并配置（cast shadow / 4-split PSSM / bias / normal bias / 角直径 / 灯笼点光），作为规范路径与换机复测入口；在**本机**视觉由 unshaded 自算光照承担。所有不可用效果都有明确 fallback，不静默跳过。

## 4. GL Compatibility 限制与 fallback

### 4.1 太阳 + 影子

- **规范路径**：`Sun`（DirectionalLight3D）`light_energy=3.4`、`shadow_enabled=true`、`shadow_bias=0.05`、`shadow_normal_bias=1.5`、`shadow_blur=1.0`、`light_angular_distance=1.0`、`directional_shadow_mode=SHADOW_PARALLEL_4_SPLITS`、`directional_shadow_max_distance=55`、`blend_splits=true`；项目设置 shadow map 1024、soft filter quality 2；灯笼 `OmniLight3D` energy 7 / range 9 / attenuation 2。
- **本机 fallback**：所有世界材质使用 `lit_lowpoly.gdshader`（`render_mode unshaded`），在 fragment 自算 `N·L`；太阳方向/颜色/能量由滑杆驱动，水面 shader 单独计算太阳高光。
- **影子**：`shadow_strip.gdshader` + 每个投影物一条 8 段、**贴合地形/水面**的条带（`height_at` 采样 + 0.12 偏移；水面 0.055）。树/灌木/岩石/踏脚石/桥柱/桥面/灯柱/角色都有；角色影单独一个 quad 每帧更新，跳到踏脚石上方时影子落在石面（y=0.375）并随跳跃缩小。
- **限制**：没有真实遮挡（角色影不会投到树上），桥底/树冠只在材质自身受光；换支持直射光的驱动时可改回标准材质并启用引擎阴影，但需要重新调光。

### 4.2 天光 / 天空

- `WorldEnvironment`：`BG_SKY` + `Sky` + 自定义 `sky.gdshader`（`top_color/horizon_color/ground_color/sun_dir/sun_color/sun_glow`）。
- 天光不是引擎 ambient（因为世界材质 unshaded），而是 shader 内的 hemisphere 近似：`mix(ambient_ground, ambient_sky, N.y*0.5+0.5) * ambient_energy`。
- 第 2 层：天空从灰平 ↔ 蓝顶/暖地平线；ambient_energy 0.30 → 0.64；与第 3 层联动做冷暖。

### 4.3 AO

- SSAO 在 GL Compatibility 不可用（探针无变化）。
- **顶点烘焙**：构建地形时按遮蔽体（树/灌木/岩石/踏脚石/桥柱/灯柱）计算 AO 写入顶点色 alpha（0.28–1.0）；shader 用 `mix(1, COLOR.a, ao_strength)`。
- **接触贴片**：48 个接地物各一圈径向暗斑（MultiMesh），半径=`max(0.34, r*1.45) * (0.70+1.50*aoRadius)`；颜色 `#030407` alpha 0.92。
- 第 4 层开/关：顶点 AO 强度 + 接触贴片可见性。质量低：贴片关闭，顶点 AO 强度降到 0.35。

### 4.4 色调映射 / 辉光 / 雾 / 轮廓光 / 动起来 / 调色

- **色调映射**：`Environment.tonemap_mode = ACES`（开）/ `LINEAR`（关）；`tonemap_exposure` = 曝光滑杆，默认 0.90；`tonemap_white=1.0`。
- **辉光**：`Environment.glow_enabled`、`glow_intensity=(0.20+0.80*bloomStrength)*quality_factor`、`glow_strength=1.0`、`glow_bloom=0.08`、`glow_hdr_threshold=0.90`、`GLOW_BLEND_MODE_ADDITIVE`；灯笼玻璃 emission 1.10、灯芯 2.40（HDR 自发光），另有半径 0.48 的 additive 光晕球。质量低 factor 0.45。
- **雾**：所有世界/草/水/瀑布 shader 内 `1-exp(-density²·dist²)`，颜色随冷暖 `#afc0c4 → #c6bda3`；密度滑杆 0–0.05 默认 0.016。关闭时 density=0。
- **轮廓光**：`pow(1-dot(N,V), 3.2) * #cfe8ff * 1.05`；只给角色（base 1.0）、灯笼框架/玻璃（1.0/1.2/0.8）、桥木/绳（0.7）；地形/树叶/岩石/草不注入。
- **动起来**：水 3 组正弦 + 流动带；瀑布滚动；草顶点风摆；灯笼 ±0.075 / ±0.045 rad；小旅人 10 段踏石路径（0.95 s/段、跳高 0.30）；26 个 CPUParticles 光点。关闭时 `anim_time=0`、角色回位、水面/瀑布/草冻结、光点隐藏。
- **调色 + 暗角**：CanvasLayer（layer=1）全屏 ColorRect + `post_grade.gdshader`（`hint_screen_texture`）；饱和 0.88、对比 1.08、冷暗部/暖高光、vignette 0.55、dither 0.006；UI 在 layer=2，不受影响。

## 5. 十层参数映射（three.js → Godot）

| # | 层 | three.js 父版 | Godot 版 |
| --- | --- | --- | --- |
| 01 | 太阳和影子 | DirectionalLight 3.4 + 1024 PCFSoft；方位 150°/仰角 33° | 自算 sun energy 1.70（默认）；方位 0–180°/仰角 33°；投影影条带 + 规范 DirectionalLight 参数；`sunAngle` 滑杆 |
| 02 | 天光 | Hemi 0.78 + sky dome | sky shader + ambient_energy 0.64（开）/0.30（关）；hemisphere 近似 |
| 03 | 冷暖分离 | 暖主 + 冷补 `#5e94d8`；warmth 0.76 | 同色；补光能量 0.36+0.42×warmth；ambient sky `#a9c0cc→#86c3ef` / ground `#7a7468→#6a5238` |
| 04 | 环境光遮蔽 | 深度 SSAO 8 采样，半径 0.45 | 顶点 AO + 48 个接触贴片；aoRadius 0.15–1.2 默认 0.45 |
| 05 | 色调映射 | 自写 ACES + 黑位 0.028；曝光 0.95 | Environment ACES + exposure 0.90；无额外黑位（由 shader/grade 处理） |
| 06 | 雾 | FogExp2 0.016 | shader 距离雾 0.016；滑杆 0–0.05 |
| 07 | 轮廓光 | Fresnel 3.2 / `#cfe8ff` / 1.05，只作用角色/灯笼/桥木 | 同参数；空间 shader 内实现 |
| 08 | 辉光 | 自写阈值 0.82 + 高斯 0.80 | Environment glow threshold 0.90；强度滑杆 0–1.8 默认 0.80；additive 光晕球 |
| 09 | 动起来 | 6 段踏石 0.95 s/跳高 0.30、26 光点 | 10 段路径 0.95 s/跳高 0.30、26 CPUParticles；全部可冻结 |
| 10 | 调色 + 暗角 | 饱和 0.94/对比 1.10/vignette 0.50 | 饱和 0.88/对比 1.08/vignette 0.55 + split tone + dither |

### 5.1 六参数

| 参数 | 范围 / 默认 | 接入 |
| --- | --- | --- |
| 曝光 | 0.45–1.8 / 0.90 | `Environment.tonemap_exposure`（仅第 5 层开时） |
| 雾密度 | 0–0.05 / 0.016 | 所有世界 shader `fog_density` |
| 辉光强度 | 0–1.8 / 0.80 | `Environment.glow_intensity` + 光晕球强度 |
| AO 半径 | 0.15–1.2 / 0.45 | 接触贴片半径 |
| 太阳角度 | 0–180° / 150° | 太阳方向 + 投影影条带重建 + 水面高光 |
| 冷暖色温 | 0–1 / 0.76 | 太阳/补光/ambient/天空/雾色 |

### 5.2 质量档

| 档 | 辉光 | 阴影 | AO | 说明 |
| --- | --- | --- | --- | --- |
| 高 | 100% | 完整投影影（约 50 条） | 顶点 AO + 接触贴片 | 默认 |
| 中 | 85% | 完整投影影（减灌木/岩石/石） | 顶点 AO + 接触贴片 | 减细节 |
| 低 | 45% | 仅桥 + 角色 | 关接触贴片，顶点 AO 0.35 | 降负载 |

## 6. 场景 / 程序化资产

- **地形**：左右两岸各 26×52 段高度场，非索引三角面、逐面颜色/法线（低模）；按高度/坡度/噪声分沙、土、苔、草色；顶点 alpha 写烘焙 AO。
- **水**：14×60 段水面；顶点 3 组正弦 + 解析法线；菲涅尔/岸浅色/流动带/太阳高光/距离雾。
- **瀑布**：4×6 m 竖直 PlaneMesh（Godot PlaneMesh 默认水平，已旋转 -90° X）；滚动条纹 + 边缘 alpha + 雾。
- **桥**：20 块桥板 + 梁 + 4 根桥柱 + 斜撑 + 两段下垂绳（分段圆柱）；合并为 2 个网格。
- **踏脚石**：6 个六边柱，高度 0.36，半径 0.51–0.58；角色路径 6 个石点（10 段往返）。
- **岩石/崖壁/渡槽**：低段数 SphereMesh 抖动 + Box 组合；远景石桥/渡槽形成剪影层次。
- **树/灌木**：程序化树干/枝 + 6–8 个抖动叶团；秋色 6 色板；合并为树干/树叶 2 个网格。
- **草/花**：每实例 3 片交叉草叶（6 tris）的草丛，2600 实例（MultiMesh）；90 个小花球。
- **小旅人**：草帽、皮肤球头、芥黄外套、青绿围巾、背包、四肢枢轴；约 1.5 m 高；按身体/双臂/双腿 5 个网格。
- **灯笼**：木柱 + 横臂 + 绳；灯笼框架/6 边玻璃/3 道箍/HDR 灯芯 + 暖色 OmniLight3D；玻璃/灯芯为 HDR 自发光。
- **投影影**：贴合地形/水面的 8 段条带；角色影单独每帧更新。
- 角色/场景/配色/文案全部原创；没有复用参考或 three.js 版素材。

## 7. 机位

| 机位 | 位置 | 目标 | FOV | 观察点 |
| --- | --- | --- | ---: | --- |
| 踏脚石 `stones` | `(2.0, 2.35, 12.6)` | `(0.05, 0.55, 2.4)` | 46 | 小旅人/踏脚石/桥/瀑布/吊灯同框；影子落点 |
| 桥脚 `bridge` | `(0.9, 1.38, 4.5)` | `(3.1, 0.50, 1.60)` | 36 | 木柱/岩石接触；AO 与桥影 |
| 提灯 `lantern` | 灯笼中心 + `(-1.25, 0.30, 1.75)` | 灯笼中心 + `(0, 0.02, 0)` | 33 | 轮廓光/辉光；深色树丛背景 |

- 1.15 s smoothstep 位置/目标/FOV 过渡；`1/2/3` 快捷键。
- 默认 stones；重置回 stones + 高质量 + 默认参数。

## 8. UI

- 左侧面板：十层 CheckButton（每层标题 + 一句说明）、全关/全开/重置、三机位、质量档、层计数。
- 底部面板：6 条滑杆（值实时显示）。
- 右上：FPS/ms、dc/tris、`GL fallback · 质量 …`、隐藏界面。
- Toast 提示层名/参数。
- 中文 SystemFont 回退（PingFang SC / Hiragino Sans GB / Heiti SC / Microsoft YaHei / Noto Sans CJK SC）。
- 隐藏 UI 后仅 H 恢复；截图工具的干净图用它。

## 9. 性能（真实 GPU）

采样：**Intel HD Graphics 6000 / OpenGL 4.1 / GL Compatibility / SubViewport 1280×720 / vsync off / 预热 75 + 采样 300 帧**；UI 与十层全开；loadavg 2.75/2.87/2.88。

| 质量档 | 平均 FPS | 平均 | P95 | P99 | 最大 | dc | tris |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 高 | **112.8** | 8.87 ms | **14.31 ms** | 23.27 ms | 26.92 ms | 122 | 40,270 |
| 中 | **114.7** | 8.72 ms | **15.57 ms** | 19.26 ms | 26.64 ms | 122 | 40,264 |
| 低 | **107.3** | 9.32 ms | **16.30 ms** | 22.63 ms | 30.01 ms | 121 | 39,484 |

- 三档均 ≥30 FPS；低质量档的绝对 FPS 受采样/共享机噪声影响，不能据此说“低档更慢”；低档确实关闭了 AO 贴片、降低辉光并精简阴影。
- dc 约 122，其中 UI 占大头（世界网格约 25 个 + UI 标签/按钮）；tris 约 40k。
- 原始数据：[`docs/perf.json`](docs/perf.json)。截图里的 FPS 不是性能结论。

## 10. 验收与复现

```bash
cd godot-lighting-layers
godot --headless --path . --editor --quit
godot --headless --path . --quit-after 600
godot --headless --path . -s tools/smoke_lighting_layers.gd
godot --path . --resolution 1280x720 -s tools/perf_lighting_layers.gd
godot --path . --resolution 1280x720 --fixed-fps 60 -s tools/screenshot_lighting_layers.gd
python3 tools/image_diff.py
godot --path . --resolution 1280x720 --quit-after 900 -- --autoplay
godot --path . --resolution 1280x720 --fixed-fps 30 --write-movie /tmp/llighting.avi --quit-after 336 -- --autoplay
bash tools/build_media.sh /tmp/llighting.avi
```

| 检查 | 结果 |
| --- | --- |
| headless 600 / autoplay 900 | 0 SCRIPT ERROR / SHADER ERROR / `^ERROR:` |
| smoke | **189 / 0 failures**，`LIGHTING_LAYERS_SMOKE_OK` |
| 截图 | **24 张** 1280×720 |
| 逐层差异 | **10/10**（最小 rim 1.60 / 1.90%） |
| 全开 vs 全关 | 43.25 mean / 89.89% changed>4 |
| 动起来 | 开 3.62 / 8.97%；关 0.00 / 0.00% |
| 性能 | 高 112.8 FPS / P95 14.31ms；低 107.3 / 16.30ms |
| 媒体 | MP4 10.0 s / 5.3MB；GIF 10.0 s / 6.1MB |

测试钩子：`get_state()` 返回 `layers/params/camera/quality/quality_effective/perf/frames/anim_time/sun_dir/gl`；公开方法 `set_layer/set_all/set_param/set_quality/set_camera/reset_demo/toggle_ui`；`world` 公开材质/网格/投影影/接触 AO。

## 11. 许可与原创边界

- **Godot 4.6** MIT；代码/几何/材质/UI/文案/角色为本项目原创；无第三方模型/贴图/字体文件/音频/CDN/addons。
- 系统 CJK 字体仅运行时回退，不随项目分发；ffmpeg/yt-dlp 只用于研究/验收/编码，不是运行时依赖。
- 参考视频（B 站 BV1wKkCz7EGF）只做机制/视觉语言研究；没有下载/复用/再分发其角色、场景、材质、UI、品牌、水印；参考帧只在 `/tmp`，未入库。
- 父 three.js 版与本项目同属 T-20261204-004 线程；本项目重写，不复制其代码/素材。
- 详见 [CREDITS.md](CREDITS.md) 与 [docs/复刻来源与效果对照.md](docs/复刻来源与效果对照.md)。

## 12. 已知限制 / 风险

1. **影子是投影条带**，没有真实遮挡；贴合地形的采样是 8 段，极陡坡/跨水面仍可能有边缘裁切。
2. **AO 不是屏幕空间**：物件间的相互遮挡只做了接地一圈 + 顶点烘焙；桥底/树冠下方可能偏暗或偏平。
3. **直射光路径未在本机验证**：保留的 DirectionalLight3D/OmniLight3D 在支持直射光的渲染器/驱动上才会产生额外光照；切换后需要重新调曝光/能量。
4. **低质量档 FPS 反而略低**是共享机采样噪声；结构上确实降了 AO/辉光/阴影，需在目标机复测。
5. **UI 是固定 1280×720 布局**，<920px 未做移动端重排；SystemFont 在无 CJK 字体的机器上可能 fallback 到方框。
6. **未做独立美术复评/盲测**；本机视觉以截图/GIF/MP4 为证据，审美仍需外放评审。
7. 截图里的 FPS/ms 是写盘瞬间读数；正式性能以 `docs/perf.json` 为准。
8. 无音频/手柄/触控/存档；水/瀑布无真实反射/折射。
