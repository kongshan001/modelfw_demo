# GT-R09 · 日月接力 + 顶点坍缩并集影 + R8 高度图 2.5D 遮挡

- 领域：rendering · 2D 光照 / 动态影子
- 引擎/版本：Godot 4.6 stable · GL Compatibility · 1280×720 / 1920×1080
- 来源任务：T-20261126-002（done）
- 状态：**已验证**（280 项 smoke；真实 GPU 720/1080；零叠黑/遮挡热力/像素探针）
- 适用：2D 俯视/等轴场景，需要太阳/月亮接力、长影、多个投影体重叠不叠黑、屋顶/高墙对影子的截断；不依赖逐物 Light2D。
- 不适用：需要真实 3D 阴影/体积光；需要逐像素 caster 高度（本项目并集块高度取 max）。

## 1. 问题

2D 动态影子常见问题：多个影子贴片重叠处 alpha 叠黑；不同高度的接收面（屋顶/墙/桶）不截断影子；日月切换时主光方向翻转导致整屏影子瞬移；黄昏影子无限长。需要一套几何 + 高度图 + 软膝的完整方案。

## 2. 方案 / 公式 / 参数

### 2.1 日月模型

- 太阳：05:00 日出、19:00 日落、12:00 最高 **68°**、半日弧 7h：`sun_arc = (h-12)/7`，`sun_elev = 68·cos(sun_arc·π/2)`。
- 月亮：18:30 升、06:30 落、00:30 最高 **52°**：`moon_progress=(h-18.5)/12`，`moon_arc=2p-1`，`moon_elev=52·cos(moon_arc·π/2)`。
- 方位角按“从东起算”：`az = 90° + arc·90°`，日出/月出 0°（东）、正午/午夜 90°（南）、日落/月落 180°（西）。
- 影向（屏幕 3/4 俯视，地面 y 压缩）：`shadow_dir = normalize(vec2(-arc, 0.55))`；`light_dir = -shadow_dir`。
- 主光接力：太阳强度 `smoothstep(0,10°,elev)`；黄昏 `moon_handoff = smoothstep(19:00,20:00,h)`；黎明 04:30–05:00 淡出月亮，05:00 切太阳，`sun_handoff = smoothstep(5:00,6:00,h)`。交班点附近可见影 alpha 接近 0，避免“整屏影子瞬移”。
- 色温：05:00 暖橙红 → 06:30 金 → 12:00 中性暖白 → 17:30 橙 → 19:00 深橙红；阴影 alpha 0.42–0.46。月亮 `(0.62,0.75,1.00)`、强度上限 0.55、月影环境扣除 alpha 0.46。

### 2.2 3 个全局 Shader 向量

| 名称 | 类型 | 语义 |
| --- | --- | --- |
| `u_light_dir` | vec4 | `(光向.x, 光向.y, 高度/90, 夜权重)` |
| `u_light_color` | vec4 | `(主光 RGB, 强度)` |
| `u_ambient_sub` | vec4 | `(环境扣除/阴影 RGB, 扣除强度)` |

- 通过 `RenderingServer.global_shader_parameter_set()` 写入；没有逐物 light uniform；`lit_sprite/ground_lit/sky` 都声明这三个 global uniform；`shadow_union` 用 `u_ambient_sub` 做 alpha/颜色。
- 路灯/窗光/角色小灯是局部加法光源（`lamp_glow`），不混入日月主光通道。

### 2.3 顶点坍缩 + 并集影（零叠黑）

`shadow_builder.gd::update()`：

1. 每个投影体读取贴地足迹 + 高度层 `bands[]`（树干、树冠 62/104/138px、屋檐、灯罩等）；`L = soft_knee(H/tan(elev))`。
2. 第 i 层高度 `h_i` 的顶点沿影向平移 `L·h_i/H`；越高偏移越大。
3. 足迹（h=0）+ 所有平移后的高度层求 `Geometry2D.convex_hull`。
4. 每个投影体得到一个凸包；所有凸包进入并集。
5. `_merge_items()` 两两检查面积交叠，有则 `Geometry2D.merge_polygons` 合并，高度取 max；重复直到互不相交。
6. 每个多边形 `Geometry2D.triangulate_polygon` 写入同一个 `ArrayMesh`；`MeshInstance2D` 一个 surface、一个共享 shadow 材质、`z_index=30`；顶点色 R = `caster_height/160`。

**零叠黑**：并集块互不相交，一个屏幕像素最多落在一块并集多边形里；即使原始投影重叠，最终也只有一次 `u_ambient_sub.a` 的 alpha 混合。

实测（08:00，oak+pine）：原始 12 个凸包 → 6 个并集块；顶点 327；原始面积 38614 px² → 并集 35982 px²。18:20：7 块，82317 → 76867 px²；21:00：5 块。并集多边形两两 `intersect_polygons` 面积 <0.25 px²（smoke）。GPU 探针反解 alpha：单影点 0.443、重叠点 0.431、配置 0.444。

### 2.4 R8 高度图与 2.5D 遮挡

- `Image.create(640,360,false,FORMAT_R8)`，初始 0；所有带高度像素图按 z_index 从后往前盖章；每个不透明像素（alpha≥0.35）写 `(base_y - pixel_y)/160`；前面的物体覆盖后面的高度（当前可见表面高度）。地面 0。
- 覆盖房屋 150、橡树 140、松树 124、路灯 104、角色 38、木桶 32、前景草最高 ~62；归一化上限 160px。
- `shadow_union.gdshader`：

```glsl
float receiver_h = texture(height_map, SCREEN_UV).r;
float caster_h   = COLOR.r; // 并集多边形顶点色 = 投影体高度/160
float pass_mask  = smoothstep(receiver_h + bias - softness,
                              receiver_h + bias + softness, caster_h);
if (pass_mask <= 0.001) discard;
COLOR = vec4(u_ambient_sub.rgb, u_ambient_sub.a * pass_mask);
```

- 接收面低（地面/矮墙）→ caster 高 → 落影；接收面高（屋顶/高楼）→ caster 更低 → 截断。
- 前景草 z=25 接收影子，底部 30px 的 `ForegroundFringe`（z=58）盖在影子上，作为“前景高草遮挡其后影子”的证据。
- 调试：G 高度图、O 遮挡热力、B 网格线框、V 重叠采样（单影/重影十字 + coverage）。

### 2.5 60% 软膝限长

```text
raw   = H / tan(clamp(elev, 1°, 89.5°))
cap   = 3H
knee  = 0.6·cap = 1.8H
span  = cap - knee
if raw <= knee: L = raw
else: t = (raw - knee)/span; L = knee + span·(1 - exp(-t))
```

- raw=knee 时 L=knee、斜率 1；raw→∞ 时 L→cap=3H，渐近不硬切；二阶导连续，避免二次式膝点折角。
- 数值（H=100）：knee=180，raw=600 时 soft=296.4（hard=300），raw=2000 时 soft≈299.9；18:20 橡树 soft=412.7、hard=420、raw=779.2。
- UI 曲线图：横轴 0–45°、纵轴 0–3.15H，画软/硬曲线、1.8H 膝线、3H 上限、当前高度角；B 键实时对比。

### 2.6 夜景：冷蓝月影 + 暖黄路灯

- 21:00：月亮主光 31.66°/方位 38.3°；`u_light_color=(0.62,0.75,1.0)·0.55`；`u_ambient_sub=(0.05,0.10,0.28)·0.46`。
- 阴影 z=30；地面灯池/窗光 z=44；灯罩光晕 z=45；角色灯 z=46；萤火 z=55；前景草缘 z=58。路灯加法层不会把月影 tint 成蓝色，月影也不会把灯光染冷。
- 灯池 `(1.0,0.67,0.28)`、光晕 `(1.0,0.80,0.42)`、窗光 `(1.0,0.75,0.38)`；夜里随 `night` 提升，白天自动关闭。

## 3. 参考实现

| 文件 | 作用 |
| --- | --- |
| [`godot-sun-moon-shadows/scripts/light_model.gd`](../../../godot-sun-moon-shadows/scripts/light_model.gd) | 日月模型、接力、色温、状态 |
| [`godot-sun-moon-shadows/scripts/shadow_builder.gd`](../../../godot-sun-moon-shadows/scripts/shadow_builder.gd) | 顶点坍缩、凸包、并集、三角化、顶点高度色 |
| [`godot-sun-moon-shadows/shaders/shadow_union.gdshader`](../../../godot-sun-moon-shadows/shaders/shadow_union.gdshader) | 高度图遮挡、并集 alpha |
| [`godot-sun-moon-shadows/scripts/world.gd`](../../../godot-sun-moon-shadows/scripts/world.gd) | 场景、高度图、灯池/窗光 |
| [`godot-sun-moon-shadows/scripts/main.gd`](../../../godot-sun-moon-shadows/scripts/main.gd) | 3 个全局向量、时间/UI 接线 |
| [`godot-sun-moon-shadows/tools/smoke_sun_moon_shadows.gd`](../../../godot-sun-moon-shadows/tools/smoke_sun_moon_shadows.gd) | 280 项 smoke |
| [`godot-sun-moon-shadows/docs/TECH.md`](../../../godot-sun-moon-shadows/docs/TECH.md) | §3–§9 公式/实测/性能 |
| [`godot-sun-moon-shadows/docs/shots/`](../../../godot-sun-moon-shadows/docs/shots) | 影子/高度图/遮挡热力/UI 证据 |

## 4. 性能与证据【事实】

| 分辨率 | 平均 FPS | 说明 | 来源 |
| --- | ---: | --- | --- |
| 1280×720 | **112.6–183.0** | 世界 2×，HUD 2×；多次采样 | T-20261126-002 / TECH §9 |
| 1920×1080 | **62.6–68.5** | 世界 3×，HUD 3×；离屏 SubViewport | 同上 |

- 12 个投影体，影子并集 5–10 块，mesh 约 300–410 顶点；CPU 更新 1.3–2.6 ms/帧量级。
- 世界 1 个阴影网格 + 约 20 个 Sprite2D + 8 个加法发光 + 天空 + HUD；无 Light2D、无屏幕后处理。
- 280 checks / 0 fail；重叠点 alpha 0.431 vs 单影 0.443 vs 配置 0.444；公开月影点亮差 0.532，灯池内月影仍可见（0.097）。
- 目标 Intel HD ≥30 FPS 已满足（最低采样 62.6/112.6）。

## 5. 坑 / 限制

1. **并集块高度取 max**：同一块里高树和矮桶的影会按高树处理；本场景矮物影在地面/草地不受影响；严格逐像素需额外 shadow-height 通道。
2. **高度图只记录“当前可见表面”**：前面的物体覆盖后面的高度；这是有意的，不是 bug。
3. **避免 Light2D**：内置 2D 阴影多灯/多贴片叠加容易重复 alpha，且无法把“高度层偏移”写进投影几何；本项目 smoke 断言场景 Light2D/LightOccluder2D 数量为 0、只有 1 个 MeshInstance2D。
4. **软膝公式**：不要用二次式，膝点斜率会从 1 跳到 2 出现折角；用 C1 指数饱和。
5. **前景遮挡**：需要额外 FrontFringe 盖在影子上，否则高草看起来不挡影。
6. **R8 精度**：GLES3 无稳定 R16F，R8 640×360 + 线性过滤足够；需要更细高度时换 R16F/Forward+。
7. **日月交班**：主光方向翻转时，可见影 alpha 必须接近 0；否则整屏影子瞬移。
8. **视频参数**：05:00/19:00、68°/52°、60% 膝、3H 上限来自参考帧反推；不是物理日照。

## 6. 复用 checklist

- [ ] 先写 `light_model`：时间→高度/方位/接力/色温；把 `handoff/strength/shadow_alpha` 对测试开放。
- [ ] 3 个全局向量一次注册；材质只读 global uniform，不逐物传参。
- [ ] 投影体先定义贴地足迹 + 高度层；顶点按 `L·h/H` 偏移后凸包。
- [ ] 多个凸包必须 `merge_polygons` 并集；用 intersect 面积 smoke 验证零重叠。
- [ ] 高度图从后往前盖章；R8 640×360/160px 起步。
- [ ] 软膝 `knee=0.6·cap`，C1 指数饱和；UI 画软/硬对比。
- [ ] 夜景局部光放阴影之后（z 更高），避免互相染色。
- [ ] 至少验证：单影/重影 alpha、遮挡截断、月影/灯池共存、交班不跳变。

## 7. 许可 / 来源

- 代码/场景/像素素材：本项目原创；参考视频只研究技术抽象（3 个全局向量、顶点坍缩、并集、高度图、软膝、夜景灯池），未复制 Unity/C# 源码或素材。
- Godot 4.6 MIT；无第三方运行库。
- 复用公式/参数时，在目标项目 `CREDITS.md` 注明 `game-tech/GT-R09` 与 T-20261126-002。
