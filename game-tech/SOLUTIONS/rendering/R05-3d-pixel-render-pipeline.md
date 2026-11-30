# GT-R05 · 3D 低分辨率 RT / 两段式 Viewport / 像素量化

- 领域：rendering · 3D 像素化管线
- 引擎/版本：Godot 4.6 stable · GL Compatibility · 内部 320×180 / 480×270 / 640×360
- 来源任务：T-20261126-008（首版，done）→ T-20261126-018（修复，**failed**）→ T-20261126-019 / 020（**queued**）
- 状态：**首版已验证；修复链未闭环**（黑点/脏噪修复没有 after 验收）
- 适用：3D 场景要低分辨率像素观感；需要顶点像素吸附、描边、调色、抖动/量化；GL Compatibility / Intel 集显。
- 不适用：需要屏幕空间深度/法线描边、实时阴影/SSR/SSAO 的写实 3D；需要高清 UI 与像素世界分离（本项目 UI 已分离，但 HUD 固定像素尺寸）。

## 1. 问题

把 3D 相机渲染到低分辨率 `SubViewport` 再放大，能快速得到像素观感；但在 GL Compatibility 下直接采样屏幕深度/纹理会出现两个硬坑：`hint_depth_texture` 恒 0、后期与水面抢 backbuffer 导致水面消失。需要一套可复现的两段式 Viewport 管线，并把描边/调色/量化放在合成阶段。

## 2. 方案 / 公式 / 参数

### 2.1 两段式 Viewport（关键兼容性坑）

```text
root Window（1280×720；可 1920×1080）
├─ Display TextureRect ← CompositeViewport.get_texture()，NEAREST，整数倍居中
├─ WorldViewport (SubViewport 640×360, UPDATE_ALWAYS, MSAA/AA/TAA 全关)
│   └─ Node3D 世界：Camera3D + DirectionalLight3D + WorldEnvironment + 地形/水/鱼
├─ CompositeViewport (SubViewport 640×360, UPDATE_ALWAYS)
│   └─ ColorRect + canvas_item 后期（采样 WorldViewport 纹理）
└─ HUD (CanvasLayer, 全分辨率)
```

- **WorldViewport 只渲染 3D**；它的最终纹理包含水面。
- **CompositeViewport 用 `canvas_item` shader 采样 WorldViewport 的纹理**（不是 `hint_screen_texture`），做描边/调色/抖动/量化。
- 深度/法线调试改为**场景材质覆盖**（`debug_depth.gdshader` / `debug_normal.gdshader`）+ 后期直通；不依赖不可用的屏幕深度。
- 显示缩放 `scale = max(1, min(floor(win_w/rt_w), floor(win_h/rt_h)))`；1280×720 → 2×，1920×1080 → 3×；不匹配时黑边居中，不做小数缩放。

**为什么不能单 Viewport**：实测 GL Compatibility + SubViewport 下：

1. `hint_depth_texture` 采样恒 0：深度调试整屏纯色；水面“厚度 = 场景深度 - 水面深度”恒 0，接触泡沫铺满；
2. 后期四边形与水面都读屏幕纹理时，后期复用**早于水面**的 backbuffer，水面在最终画面消失（调色/描边都看不到水）。

### 2.2 顶点像素吸附

所有 3D shader（地形/岛/岩石/草/水草/鱼/水面/光柱）在 vertex 阶段共用：

```glsl
vec4 snap_clip(vec4 clip) {
    if (g_pixel_snap > 0.5) {
        vec2 grid = vec2(g_res_x, g_res_y) * 0.5;   // 640×360 → 320×180
        clip.xy = round(clip.xy / clip.w * grid) / grid * clip.w;
    }
    return clip;
}
```

等价于把顶点吸附到虚拟低分辨率像素中心；相机缓慢移动时轮廓不抖成蚂蚁线。`g_pixel_snap` 可在 UI 关闭，默认开。

### 2.3 合成后期

- 描边：上下左右 4 邻居（1 个 640×360 像素宽），`lmax = max(|luma(neighbor)-luma(center)|)`，`cmax = max(length(neighbor-center))`，`edge_raw = max(lmax, cmax*0.2)`，`de = smoothstep(0.11, 0.34, edge_raw)`；正常画面把 `de` 与描边色 `(0.045,0.09,0.10)` 混合，强度 ×0.7；调试视图用更敏感的 `smoothstep(0.04,0.22,...)`。
- 调色：`c = clamp(c*exposure + lift,0,1)`（lift=0.008）→ `mix(luma(c), c, saturation)`（1.06–1.12）→ `mix(c, c*c*(3-2c), 0.14)` → 轻微暗角 `c *= 1 - dot(uv-0.5,uv-0.5)*0.16`。
- 抖动/量化：

```glsl
float th = bayer4(FRAGCOORD.xy) * dither * 0.7
         + (hash12(FRAGCOORD.xy * 1.37 + time) - 0.5) * dither * 0.65;
```

默认 `levels=12`、`dither=0.20`；调色板模式转亮度/色度，亮度 6 级、色度每轴 5 级（约 36 色），仍带同一抖动。
- 调试视图：1 低分辨率 RT / 2 深度（材质覆盖）/ 3 法线（材质覆盖）/ 4 描边 / 5 水面 Mask；深度/法线覆盖会临时隐藏水面/光柱/气泡/花，并替换所有 `GeometryInstance3D.material_override`，退出恢复。
- 水下：后期额外叠屏幕空间竖光带；雨天：屏幕竖线 + 水面雨滴环 + 更厚雾/更暗光。

### 2.4 场景参数

- 相机 FOV 48°（水上）/ 58°（水下）；无实时阴影；纯色天空 + 环境光。
- 鱼 20 条原创低模；世界 draw ~48–60（地形 1、岛 4、岩 7、草 1 MultiMesh、水草 1、藻丘 1、水 1、光柱 1、装饰 1、气泡 3、鱼 20、后期 1）。
- 内部 640×360 只有 ~230k 像素；主要成本是 2D HUD 控件与 3D 低模绘制，不是填充率。

## 3. 参考实现

| 文件 | 作用 |
| --- | --- |
| [`godot-3d-pixel-water-fish/scripts/main.gd`](../../../godot-3d-pixel-water-fish/scripts/main.gd) | 两段式 Viewport、缩放、输入/调试 |
| [`godot-3d-pixel-water-fish/shaders/post_pixel.gdshader`](../../../godot-3d-pixel-water-fish/shaders/post_pixel.gdshader) | 描边/调色/抖动/量化/调色板 |
| [`godot-3d-pixel-water-fish/shaders/scene_toon.gdshader`](../../../godot-3d-pixel-water-fish/shaders/scene_toon.gdshader) | 顶点像素吸附、场景 toon |
| [`godot-3d-pixel-water-fish/shaders/debug_depth.gdshader`](../../../godot-3d-pixel-water-fish/shaders/debug_depth.gdshader) / [`debug_normal.gdshader`](../../../godot-3d-pixel-water-fish/shaders/debug_normal.gdshader) | 材质覆盖调试 |
| [`godot-3d-pixel-water-fish/tools/smoke_water_fish.gd`](../../../godot-3d-pixel-water-fish/tools/smoke_water_fish.gd) | headless smoke |
| [`godot-3d-pixel-water-fish/docs/TECH.md`](../../../godot-3d-pixel-water-fish/docs/TECH.md) | §1–§3 管线、§9 性能、§10 限制 |
| [`godot-3d-pixel-water-fish/docs/verification.txt`](../../../godot-3d-pixel-water-fish/docs/verification.txt) | 启动/smoke/性能原始日志 |

## 4. 性能与证据【事实】

| 场景 | 平均 FPS | draw calls | 说明 | 来源 |
| --- | ---: | ---: | --- | --- |
| 1280×720，内部 640×360，HUD 开 | **64.3** | 137 | 世界 ~48 dc + HUD | T-20261126-008 / verification |
| 1920×1080 合成（3× + 1920 HUD） | **44.4** | 232 | 真实 GPU SubViewport 合成 | 同上 |

- 1920 是真实 1920×1080 SubViewport 合成（开发屏 1440×900）；draw 232 含两个 HUD，世界层 ~48–60。
- headless 600 帧、真实 GPU 600 帧均 0 SCRIPT ERROR/ERROR；smoke 全 PASS。
- 首版截图 11 张 before；T-018 只留下 `docs/shots_before_t018/` 与后处理/水下探针改动，**没有 after 验收**。

## 5. 坑 / 限制

1. **GL SubViewport 无可用屏幕深度**：`hint_depth_texture` 恒 0；不要做深度/法线屏幕描边；换 Forward+/Mobile 才可用 MRT/深度。
2. **backbuffer 顺序**：后期与水面都读屏幕纹理会让水消失；必须两段式 Viewport。
3. **接触泡沫铺满**：水体厚度恒 0 的连锁反应；深度调试先确认。
4. **无实时阴影/SSR/SSAO**：岛影/焦散是风格化近似。
5. **HUD 固定像素尺寸**：1920 下相对较小；需要 DPI 缩放开关。
6. **截图/视频读回**：1920 截图用 CaptureViewport（屏幕只有 1440×900）；视频 1280 录后最近邻放大，世界内部始终 640×360。
7. **T-018 failed**：续跑前先盘点残留与 `git status`，不要重写可用部分。

## 6. 复用 checklist

- [ ] 先确认目标渲染器：GL Compatibility 下不要依赖屏幕深度/法线。
- [ ] 两段式 Viewport：World 只 3D，Composite 用 canvas_item 采样 World 纹理做后期。
- [ ] 深度/法线调试用材质覆盖，不用 `hint_depth_texture`。
- [ ] 所有 3D shader 共享顶点像素吸附；UI 不经过 RT。
- [ ] 描边阈值先用调试视图标定，避免把抖动/草叶描成脏边。
- [ ] 抖动用 Bayer4 + hash；量化级别/调色板可调。
- [ ] 截图/录屏不当作性能；独立 probe 测 720/1080。
- [ ] 失败任务先盘点残留，再决定续跑范围。

## 7. 许可 / 来源

- 代码/几何/shader/程序化贴图：本项目原创；参考视频只研究 t3ssel8r 风格的抽象概念，未复制素材/代码（项目 `CREDITS.md`）。
- Godot 4.6 MIT；无第三方运行库。
- 复用两段式结构/参数时，在目标项目 `CREDITS.md` 注明 `game-tech/GT-R05` 与 T-20261126-008；不要声称修复链已验收。
