# 溪湾 · 渲染对照 — 技术说明

Godot 4.6 / Forward Mobile (Vulkan) / 1280×720 逻辑画布 / 程序化原创资产。

## 1. 交付结论

- 同一片原创低模溪湾、同一相机，`M` 切换 **纯模型** 与 **完整渲染**。
- 完整渲染包含：真实暖色方向光与软阴影、树冠/叶隙软阴影、天空与环境、深度雾、雾片、additive 伪体积光束、屏幕空间 DOF 近似、溪水（流动/泡沫/屏幕折射/解析反射/焦散）、火（火苗/余烬/烟/暖光）、风摆草与树冠、风动光尘、Filmic tonemap + 调色。
- 纯模型：统一陶土材质、无阴影、无雾/光束/DOF/水/火/风尘、无后处理。
- Intel Iris/HD Graphics 6000 实测（T-20261130-004 复跑）：720p 完整 54.7 FPS、纯模型 125.2 FPS；1080p 完整 32.3 FPS 平均（p95 37.0 ms）。详见 `docs/fps.txt`；共享主机波动范围见第 6 节。

## 2. 渲染器决策（为什么不是 GL Compatibility）

任务首选 GL Compatibility。实际在本机 **Godot 4.6 stable + Intel HD Graphics 6000 + macOS** 上测得：

```text
OpenGL API 4.1 INTEL-18.8.16 - Compatibility
```

最小复现（新空项目、同一脚本、环境光 0.05、DirectionalLight3D energy=3.0、OmniLight3D energy=3.0）：

- GL Compatibility：环境光下地面/盒子可见；**太阳与点光对地/盒无任何直射贡献**，阴影不可见。将同一场景放到已有 GL 项目（`godot-fog-atmosphere`）和全新 GL 项目，结果一致。
- Mobile (Vulkan)：同一脚本立即出现正常直射照明与投影阴影（`Vulkan 1.2.283 - Forward Mobile`）。

因此，为满足“暖阳 + 软阴影 + 树冠投影”的核心验收，交付渲染器为 **Mobile (Vulkan)**；GL 的其余限制（无体积雾/SSAO/SSR/环境 DOF）仍按近似方案处理并逐项标注。GL 直射光异常是**本机/驱动/4.6 组合的实测现象**，不代表所有平台。

若未来在 GL 正常的环境复跑，场景代码无需改；将 `project.godot` 的 `renderer/rendering_method` 改回 `gl_compatibility` 即可，但真实直射光/阴影在该环境仍不可用。

## 3. 场景构成

坐标：溪流沿 Z 轴蜿蜒，水面 `y=-0.42`，木桥在 `z≈3.4` 横跨。

| 元素 | 数量/参数 | 生成方式 |
| --- | --- | --- |
| 地形 | 84×84 m，100×100 网格，~20k 三角 | 高度函数 + 逐面顶点色；河槽/坡/林间空地/路 |
| 溪水/河床/焦散 | 水面宽 6.3 m，60+ 段 | 程序化 ribbon + `water.gdshader` / 焦散 ribbon |
| 木桥 | 14 块拱形桥板 + 横梁/栏杆/桥墩 | 盒体/圆柱合并，`surface.gdshader` 木纹 |
| 树 | 20 棵（含远景/框景），7 团树冠/棵 | 圆柱树干 + 变形 icosphere 树冠，逐面顶点色 |
| 草 | 2200 簇 MultiMesh，3 叶/簇 | 程序化草叶 + 风摆 shader（1 draw call） |
| 地面覆盖 | 130 处低矮叶簇 | 合并单 mesh |
| 石头 | 26 个（3 个 MultiMesh 变体） | 变形 icosphere，实例色变化 |
| 蘑菇 | 15 个 | 茎 + 扁球帽 + 奶油斑点 |
| 倒木/火堆底座 | 1 / 1 | 圆柱、端面年轮、苔藓、石圈、柴火 |
| 画面上缘框景树冠 | 3 组 | 无主干的树冠群，暗色 tint |
| 只投影叶隙 | 2 层圆盘 + 3 组稀疏树冠 | layer 2，相机不可见，只参与阴影 |

## 4. 效果真实 / 近似 / 关闭

| 效果 | 状态 | 实现 |
| --- | --- | --- |
| 暖色方向光 | **真实** | `DirectionalLight3D`，15:30 默认，仰角约 44°，方位约 -59° |
| 软阴影 | **真实** | Mobile shadow map 1024，1 split，角直径 0.25°，blur 0.5，opacity 1.0 |
| 树冠林间投影 | **真实为主 + 辅助** | 树冠实时投影；layer 2 只投影叶隙面 + 地面烘焙叶影（0.38）+ 低频斑驳补强（T-004 增强后更可读） |
| 天空 / 环境光 | **真实** | 自定义 sky shader + `WorldEnvironment` 环境色；Filmic tonemap |
| 深度雾 | **真实** | `Environment` 深度雾，density 0.0042，暖色 |
| 高度雾 | **关闭** | `fog_height_density=0`；低层雾改用 3 张雾片近似 |
| 体积雾 | **关闭** | Mobile 不提供；无体积光渲染 |
| 体积光束/丁达尔 | **近似** | 沿太阳方向的宽软边 additive 交叉面片（3 组 × 2 张）+ 流动噪声 + 近相机淡出；非体积光 |
| 雾片 | **近似** | 3 张软边世界面片，透明度 0.06 |
| 景深 DOF | **近似** | 全屏 canvas_item：屏幕纹理 4-tap 径向模糊，按屏幕半径加权；无深度 CoC |
| 溪水流动/泡沫 | **真实（程序化）** | 世界坐标双层 fbm + 顺流相位，岸边/细纹泡沫 |
| 水面折射 | **近似** | `hint_screen_texture` 后缓冲 UV 位移（0.012），偏青染色，6% 混合 |
| 水面反射 | **近似** | 菲涅耳 + 解析天空色 + 太阳高光/碎钻；无平面反射/SSR |
| 焦散 | **近似（程序化）** | 河床 additive 焦散网 + 水面微弱同频闪烁 |
| 火苗 | **真实（shader）** | 5 张交叉面片 + 泪滴形 alpha + 向上流动色带 + additive |
| 余烬/烟 | **真实（CPU 粒子）** | 36 余烬 + 16 烟，`CPUParticles3D` 软纹理 billboard |
| 火光 | **真实** | 1 个 `OmniLight3D`，range 8.5，能量 2.0 闪烁；无阴影 |
| 风动草/树冠 | **真实（顶点 shader）** | 草 UV 高度权重、树冠世界位置相位；纯模型下由陶土覆盖关闭 |
| 风动光尘 | **真实（CPU 粒子）** | 90 个 additive 软光点，盒形发射区 |
| 调色/对比 | **真实（后处理）** | 冷暗部/暖高光、对比、饱和、暗角、细颗粒 |
| Glow | **关闭** | 用火堆光晕面片代替；避免额外全屏 pass |
| SSAO/SSIL/SSR/SDFGI | **关闭** | Mobile 不提供或成本过高 |

## 5. 关键参数

- 相机：FOV 36°，默认 yaw 33° / pitch 25° / dist 24 / focus (0.4,1.45,1.6)；左键环绕、滚轮 8–36 m。
- 日光：08:00–18:00；默认 15:30；颜色 `#ffc985 → #fff0cf` 插值，能量 1.62–2.00；环境色 `#b7c4b8`，能量 0.22–0.28；冷补光 0.12；Filmic 曝光 1.09。
- 雾：深度指数雾 density 0.0042；fog light `#e6c28f`；sun scatter 0.18；sky affect 0.20；aerial 0.12。
- 地面斑驳叶影：`surface.gdshader` 烘焙调制 0.38（配合实时 shadow map 与 layer 2 叶隙面）。
- 伪光束：3 个锚点 × 2 张交叉面片，长 10.5 m、宽 1.45–2.10 m、强度 0.075；宽软边 + 流动噪声 + 近相机 2.2–6.5 m 淡出。
- 阴影：`directional_shadow/size=1024`，`SHADOW_ORTHOGONAL`，max distance 62，caster mask layers 1+2；相机 cull mask=1。
- 水面：deep `#0a2833` 邻域、shallow 青绿、foam 0.30、opacity 0.92、flow_speed 1.0、wave_strength 0.42、refraction 0.012。
- 火堆位置 (-5.2, terrain, 4.8)，暖色 `#ff9a45`，火苗 0.52/0.62 强度。
- 草 2200；树 20；石 26；蘑菇 15；地面覆盖 130；draw calls 79（完整）/30（纯模型）。
- 后处理：DOF 4 taps，径向 0.7–3.6 px、边缘权重上限 0.80；对比 +18%，饱和 ×1.25，暖高光 `(1.09,1.00,0.88)` + 整体暖偏 `(1.03,1.005,0.965)`，暗角 0.22，颗粒 0.004。
- 分辨率策略：宽度 <1600 开 2× MSAA；≥1600 关 MSAA。1280×720 与 1920×1080 共用同一场景。

## 6. 性能

来自 `tools/probe_forest_stream.gd`（真实 GPU、SubViewport、Vsync off、`Engine.max_fps=0`；本机 Intel Iris/HD 6000 + i7-5650U）：

```text
full_1280x720:    avg 54.7 FPS  p95 26.5 ms  draws 79  tris 105,324
base_1280x720:    avg 125.2 FPS p95 13.8 ms  draws 30  tris 78,228
full_1920x1080:   avg 32.3 FPS  p95 37.0 ms  draws 79  tris 105,324
```

- 720p 完整渲染高于 30；1080p 平均高于 30，p95 约 27 FPS（共享主机有波动；同场景历史采样：720p 46.7–60.9、1080p 28.7–34.6 平均）。T-004 加宽光束后透明 overdraw 增加，720p/1080p 本次均比历史峰值低约 2–6 FPS，仍在 30+ 目标内。
- 1080p 关闭 MSAA；720p 开 2× MSAA。阴影 1 split 1024，比 2 splits 更省。
- 后处理 DOF 4 taps；无 glow/SSAO/SSR/体积雾；draw calls 约 79。
- 纯模型快 2×+，因为无阴影、无后处理、无透明水面/粒子/光束。

## 7. 自测与命令

```bash
godot --headless --path . --quit-after 600
godot --headless --path . -s tools/smoke_forest_stream.gd
# checks=77 failures=0 / FOREST_STREAM_SMOKE_OK

godot --path . --quit-after 300            # 真实 GPU 300 帧，0 脚本/着色器错误
godot --path . --disable-vsync -s tools/probe_forest_stream.gd
# FOREST_STREAM_FPS_OK，写 docs/fps.txt

godot --path . -s tools/screenshot_forest_stream.gd
# 01..06_*.png 1920×1080 / FOREST_STREAM_SHOTS_OK

godot --path . --resolution 1280x720 -s tools/screenshot_hud_window.gd
# 09_debug_window_1280x720.png

godot --path . --fixed-fps 30 -s tools/capture_forest_stream.gd
# /tmp/forest_stream_frames/frame_0000..0299.jpg
```

截图/录屏编码：

```bash
ffmpeg -framerate 30 -i /tmp/forest_stream_frames/frame_%04d.jpg \
  -c:v libx264 -pix_fmt yuv420p -crf 20 -movflags +faststart docs/media/forest_stream_10s.mp4
ffmpeg -i docs/media/forest_stream_10s.mp4 \
  -vf "fps=12,scale=480:-1:flags=lanczos,split[s0][s1];[s0]palettegen=stats_mode=diff[p];[s1][p]paletteuse=dither=bayer:bayer_scale=4" \
  docs/media/forest_stream_10s.gif
```

## 8. 已知限制 / 风险

- **GL Compatibility 不在本机产生直射光/阴影**（见第 2 节）；交付使用 Mobile。若验收环境要求必须 GL，需要另做纯 shader 伪光/伪影方案。
- **1080p p95 约 37.0 ms**（约 27 FPS），平均 32.3 FPS 达标但峰值帧会低于 30；720p 无此问题（p95 26.5 ms）。
- **DOF 不是真实 CoC**：仅屏幕边缘径向模糊，近景中央清晰、边缘柔化；可关闭。
- **反射/折射是近似**：无平面反射、无深度/法线正确的真实折射；水体为半透明 + 后缓冲偏移。
- **光束/雾/焦散是程序化面片**：非体积渲染；相机大角度侧看时光束可能偏“面片感”。
- **树冠林间投影**：实时 shadow map + layer 2 叶隙投影面 + 地面叶影调制；T-004 增强后更可读，但仍比参考视频的强对比树影柔和。
- **光束仍是面片**：加宽 + 软边 + 近相机淡出改善了“细白线”观感，但大角度侧看仍可能露出面片结构；不是体积光。
- **Screenshot SubViewport 的 FPS 数字不代表真实窗口**：截图工具中 HUD 的 FPS 会受离屏截图/窗口调度影响（曾显示 7–23），以 `probe_forest_stream.gd` 与真实窗口截图为准。
- **MoltenVK pipeline cache 写盘警告**：已通过 `rendering/rendering_device/pipeline_cache/enable=false` 关闭并消除；若在别的机器打开缓存，退出时可能看到无关的 `mvk-error`。
- 参考视频只提供视觉语言，没有复制资产/品牌；UI/命名/场景布局均为原创。

## 9. 文件与职责

```text
scripts/main.gd          环境/太阳/时间/两模式/分层/统计/HUD 信号/工具 API
scripts/world_builder.gd 地形/水/桥/树/草/石/蘑菇/倒木/火堆/框景树冠/叶隙投影/陶土覆盖
scripts/fx.gd            火苗/余烬/烟/光晕/地面暖光/光尘/伪光束/雾片
scripts/camera_rig.gd    环绕相机 + R 重置 + 截图瞬移 + layer cull
scripts/hud.gd           中文 HUD、六层开关、日光滑块、模式徽标、FPS/draw calls
scripts/mesh_lib.gd      低模几何工具（平面着色三角/盒/柱/球簇/草/蘑菇）
scripts/post_fx.gd       后处理 CanvasLayer
shaders/                 12 个原创 shader
tools/                   smoke/probe/screenshot/window HUD/10s capture
docs/                    TECH/迭代记录/agency/shots/media/fps.txt
```

## 10. 版权

全部几何、材质、shader、UI、代码为本次任务原创；参考视频仅做视觉研究，未分发/复制任何帧或资产。详见根目录 `CREDITS.md`。
