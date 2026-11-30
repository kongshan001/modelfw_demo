# GT-R04 · 2D 雨丝 / 积水 / 双环涟漪 / 离线倒影

- 领域：rendering · 2D 天气 / 水面
- 引擎/版本：Godot 4.6 stable · GL Compatibility · 1280×720 / 1920×1080
- 来源任务：T-20261125-004（done）
- 状态：**已验证**（73 项 smoke + 真实 GPU 720/1080 性能 + 10s 媒体）
- 适用：俯视 2D 像素雨景；需要雨丝/涟漪各 1 draw call、22 s 积水/75 s 渗干、静态倒影、GL Compatibility 无屏幕纹理。
- 不适用：需要实时反射/可破坏地形/动态角色入水；需要 3D 体积雨。

## 1. 问题

2D 像素雨的常见做法是粒子系统 + 多个倒影相机/RT，draw call 高、GL Compatibility 下屏幕纹理/反射受限；积水若逐帧算流体又太贵。目标是用**少量 draw call + 离线烘焙**做出“雨只下在视口里、地面渐湿、积水有倒影”的效果。

## 2. 方案 / 公式 / 参数

### 2.1 渲染管线

```text
窗口 1280×720（canvas_items 拉伸）
├─ WorldViewport 640×360, UPDATE_ALWAYS, disable_3d
│   └─ Ground 1 / WaterLayer 1 / Ripples 1 / Props 4 / LanternGlow 1 / Rain 1 / Foreground 1
├─ WorldDisplay TextureRect 全屏，最近邻
└─ HUD CanvasLayer 1280×720
```

- 世界内部固定 640×360，2×/3× 最近邻放大；UI 原生分辨率。
- `renderer/rendering_method = gl_compatibility`，无 MSAA，纹理过滤 Nearest，`snap_2d_*_to_pixel = true`。
- 实测 draw calls：世界层 **11**（地面 1 + 水面 1 + 涟漪 1 + 道具 4 + 灯辉 1 + 雨 1 + 前景 1 + blit 1）；含 HUD 59；含调试网格 ~121。

### 2.2 雨丝：动态 ArrayMesh（1 draw call，无粒子）

- 每条雨丝 = 1 个四边形（4 顶点 / 6 索引），尾窄头宽：
  - 尾 = `head - dir*length`，尾宽 = `width*0.18`；头宽 = `width`；
  - 宽度 0.8–1.55 px，长度 22–52 px，速度 650–1010 px/s；
  - 尾部 `Color(0.58,0.72,0.92,0)`，头部 `Color(0.76,0.88,1.0,α)`；α = 单条随机 0.40–0.78 × (0.26+0.62×雨强)。
- 风：`drift = wind×300×speed_scale×(0.72+0.45×intensity)` px/s；方向 `(wind×0.9,1)` 归一化；风速 -0.6–0.6。
- 密度 60–600（默认 360），池上限 600；`_rebuild()` 只写 `ARRAY_VERTEX/COLOR/TEX_UV/INDEX`，一个 surface，一次绘制；`rain.gdshader` 只 `COLOR = COLOR`。
- 600 条雨丝世界层仍 **207.9 FPS**（1280×720，VSync off）；每帧 600×4=2400 顶点重建。

### 2.3 低洼盆地场（320×180）+ 水位

- `puddle_field.gd` 生成 320×180 RGBA8（每 texel = 2 世界像素）：
  - R：高度（FBM + 6 个椭圆盆地 + 轻坡度）；
  - G：大占地遮挡（石头/石岸=1；水面 shader 用 `1-G` 掩掉）；
  - B：灯柱 1×1 格标记；
  - A：高频边缘噪声，打碎水线。
- 高度：

```text
h = 0.50 + low_noise*0.26 + fine_noise*0.03 + (x/W - 0.5)*0.03
for basin:
    q = ((x-cx)/rx)^2 + ((y-cy)/ry)^2 + warp*0.11
    h -= depth * (1 - smoothstep(0.05, 1.0, q))
```

- 全满水位取高度分布 **19 百分位**：满水约 **17.2%** 格子有水；半湿 6.8%，1/4 湿 3.5%。
- 时间曲线：`t = pow(clamp(wet,0,1), 0.40)`；`waterline = lerp(waterline_dry, waterline_full, t)`；`0.40` 次幂让前段先漫过深盆、后段慢慢扩张，但**时间口径不变**。
- 雨强 >0.01：`wet += dt*intensity*fill_speed/22`（默认 22 s 满）；雨停：`wet -= dt*drain_speed/75`（默认 75 s 干）；`fill_speed` 0.25–4、`drain_speed` 0.25–12 只改速度。
- 水面 mask：`smoothstep(0,0.010, waterline - h + (edge-0.5)*0.010) * (1-block)`；水线内 1–2 texel 浅青高光；水线外湿边压暗草色。
- 水面 alpha 0.74（浅）→ 0.94（深）。

### 2.4 72 组双环涟漪（MultiMesh，1 draw call）

- 固定池 72，`MultiMesh` + 1 张 32×32 双环贴图；`transform_format=2D`，`use_colors=true`。
- 目标数量 `72×intensity`；`spawn_accum += dt×target/1.55`，每帧最多补 5 个；雨停不再生成，已有自然结束。
- 生命周期 1.1–2.1 s，尺寸 12–30 px，横/纵 1.16–1.50 椭圆；半径 `1-(1-t)^2.3`，透明度 `sin(πt)^0.65×0.52×amp`。
- shader 用 `SCREEN_UV` 采样同一份 puddle field，只在积水内可见；水面边缘自动裁剪。

### 2.5 离线镜像图集 + 统一 mask 裁切

- 启动时生成 640×360 RGBA 图集：把红枫/松树/两盏灯柱按脚底 y 垂直翻转 → 冷色 tint + 行渐隐 → 叠加两层暖光晕。
- 运行时只在 `water>0` 分支采样，因此倒影**必然**被 puddle mask 裁切；涟漪用同一 `rp_water_mask`。
- UV 吸附到 640×360 像素网格；深浅影响倒影强度 0.18（浅）→0.64（深）。
- GL Compatibility 下**不用** BackBufferCopy/screen_texture/SSR；避免跨平台限制。

## 3. 参考实现

| 文件 | 作用 |
| --- | --- |
| [`godot-rain-puddles/scripts/rain_field.gd`](../../../godot-rain-puddles/scripts/rain_field.gd) | 动态 ArrayMesh 雨丝、风/密度/强度 |
| [`godot-rain-puddles/scripts/puddle_field.gd`](../../../godot-rain-puddles/scripts/puddle_field.gd) | 320×180 高度/遮挡/灯柱/边缘噪声、水位 |
| [`godot-rain-puddles/scripts/ripple_field.gd`](../../../godot-rain-puddles/scripts/ripple_field.gd) | 72 实例 MultiMesh 双环涟漪 |
| [`godot-rain-puddles/shaders/water_surface.gdshader`](../../../godot-rain-puddles/shaders/water_surface.gdshader) | 水色/水线/倒影/水际高光 |
| [`godot-rain-puddles/scripts/pixel_art.gd`](../../../godot-rain-puddles/scripts/pixel_art.gd) | 地面/道具/倒影图集/湿气氛 |
| [`godot-rain-puddles/tools/smoke_rain_puddles.gd`](../../../godot-rain-puddles/tools/smoke_rain_puddles.gd) | 73 项 smoke |
| [`godot-rain-puddles/docs/TECH.md`](../../../godot-rain-puddles/docs/TECH.md) | §1–§6 实现、§8 验收 |

## 4. 性能与证据【事实】

| 场景 | 平均 FPS | 最低 FPS | draw calls | 来源 |
| --- | ---: | ---: | ---: | --- |
| 720p 世界层 | **217.9** | 211.4 | 11 | T-20261125-004 / TECH §8 |
| 720p 含 HUD | 180.8 | 178.8 | 59 | 同上 |
| 1080p 离屏世界层 | 153.8 | 134.7 | 11 | 同上 |
| 1080p 离屏含 HUD | 141.0 | 140.6 | 59 | 同上 |

- Smoke：`RAIN_PUDDLES_SMOKE_OK checks=73`；headless/真实 GPU 600 帧 0 SCRIPT ERROR/ERROR。
- 9 张 1920×1080 截图；10.0s MP4 1280×720@30 / GIF 800×450@15。
- 600 雨丝世界层 207.9 FPS（雨丝 1 dc + 涟漪 1 dc）；没有粒子节点。

## 5. 坑 / 限制

1. **倒影不是实时**：静态离线图集，移动角色/可破坏物不会自动入水；需要动态角色时改为每帧重烘或镜像 SubViewport + mask。
2. **水洼是静态 mask**：低洼场 seed 固定；运行时改地形需重建 `PuddleField` 与贴图。
3. **灯柱 1×1 规则是简化**：不是完整 TileMap 占用，只覆盖本 demo 的 2 灯/2 组石头/1 段石岸。
4. **1080p 是离屏**：macOS 窗口被裁到 1440×762，用 1920×1080 SubViewport 强制渲染；数值略保守。
5. **HUD draw calls 高**：59 总调用里约 48 来自 UI 控件；世界层只有 11。严格压总调用需合并 UI/自绘面板。
6. **视频里不显示 FPS/dc**：逐帧抓图会拉低实时 FPS；正式性能用独立 probe。
7. **像素尺度**：世界 640×360，1080p 是 3× 最近邻；不追求高清纹理。
8. **无音频**：符合“无第三方运行库”约束。

## 6. 复用 checklist

- [ ] 先定世界 RT（640×360）与像素吸附；UI 不经过 RT。
- [ ] 雨丝用动态 ArrayMesh 单 surface；不要每滴一个节点/粒子。
- [ ] 积水用低分辨率高度场 + 百分位水位 + `pow(wet,0.40)`；先做干/半/满三态截图。
- [ ] 涟漪用固定池 MultiMesh + 32×32 双环；生成节奏按雨强。
- [ ] 倒影用离线镜像图集 + 与水面同一个 mask；GL 下不要依赖屏幕纹理。
- [ ] 水面/涟漪/倒影共用 `rp_water_mask`，保证裁切一致。
- [ ] 世界层 dc 目标 ≤15；HUD 单独统计，不要混在一起。
- [ ] 600 雨丝/72 涟漪做上限压测；截图/录屏不当作性能。

## 7. 许可 / 来源

- 代码/场景/贴图：本项目原创；参考视频只用于机制研究，未复制 Unity 工程/素材。
- Godot 4.6 MIT；无第三方运行库。
- 复用参数/曲线时，在目标项目 `CREDITS.md` 注明 `game-tech/GT-R04` 与 T-20261125-004。
