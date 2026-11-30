# GT-R06 · 像素海面：3 层 Gerstner + 动态镜像相机 + 碎金

- 领域：rendering · 3D 像素水面 / 倒影
- 引擎/版本：Godot 4.6 stable · GL Compatibility · 世界 640×360，2×/3× 最近邻
- 来源任务：T-20261120-002（水面/木筏，done）→ T-20261120-005（倒影/水线修复，done）
- 状态：**已验证**
- 适用：低分辨率 3D 海面 + 木筏/船的第一人称/跟随视角；需要波面、浮力、倒影、碎金、透明、昼夜，但不想上 SSR/平面反射。
- 不适用：写实海面、需要精确物理/大范围流体、需要水下体积折射。

## 1. 问题

低分辨率 3D 海面若只做一张平色平面，浪、倒影、船水线会互相“漂”；倒影若用固定 y=0 镜像，波浪抬高水面时船与倒影之间会露一条水，看起来像“船飞起来”。需要一套 CPU/GPU 同构的波形 + 动态镜像平面 + 像素化采样。

## 2. 方案 / 公式 / 参数

### 2.1 管线

```text
窗口 1280×720（canvas_items）
├─ WorldViewport 640×360, MSAA off
│   └─ 天穹 / 太阳 / 补光 / 海床 / 海面 / 木筏 / 相机
├─ WorldDisplay TextureRect 全屏，NEAREST
├─ ReflectionViewport 320×180（共享 world_3d，镜像 Camera3D，cull_mask=1）
└─ HUD CanvasLayer 1280×720
```

- 海面 `layers=1<<1`、海床/水下石头 `layers=1<<2`，因此不进入倒影。
- 主相机 FOV 46°，near 0.05，far 700；天穹半径 320 大球（内部观看）。

### 2.2 海面网格与 3 道 Gerstner 波

- `PlaneMesh` 140×140，细分 219（220×220 四边形，48,841 顶点，约 9.7 万三角形）；顶点 shader 直接输出世界坐标，`VERTEX`、`v_world` 与 CPU 采样同一坐标系。
- 每道波：

```text
k = 2π / λ
ω = sqrt(9.81 * k) * wave_speed_i * u_wave_speed
f = k * dot(D, p) - ω * t
height += A * sin(f)
horiz  += D * (chop * A * cos(f))
```

| 波 | 相对方向 | 波长 λ | 振幅 A | 速度倍率 | chop |
| --- | --- | ---: | ---: | ---: | ---: |
| 0 | -0.38 rad | 15.0 | 0.62 | 1.00 | 0.90 |
| 1 | +0.72 rad | 7.0 | 0.30 | 1.25 | 0.80 |
| 2 | +1.90 rad | 4.6 | 0.16 | 1.50 | 0.70 |

- 法线 `N = normalize(cross(dP/dz, dP/dx))`，顶点解析求出、逐像素插值。
- 拉长：`p.x *= lerp(1.0,0.55,stretch)`；拧弯：`p.y += sin(p.x*0.055 + t*0.18)*2.0*stretch`；浪群：`env = 0.5+0.5*sin(dot(p,vec2(0.055,0.031))-t*0.24)`，`gmul = lerp(1.0,0.62+0.72*env,grouping)`。
- 浪尖挤尖/泡沫判据：`J = (1+∂Px/∂x)(1+∂Pz/∂z) - (∂Px/∂z)²`，`v_crest = clamp((1-J)*3.0,0,1)`。
- 海面边缘：`max(|x|,|z|)` 52→66 把波幅收回 0，颜色 32→58 融入天际色，避免露出锯齿“小岛”。

### 2.3 动态镜像相机（T-005 修复重点）

- `ReflectionViewport` 320×180，`world_3d` 指向主 3D 视口世界。
- **镜像平面 `plane_y` 不固定 y=0**，取木筏所在水面的五点平均高度（`raft.get_waterline_y()`，随浮力平滑），并 clamp 到主相机下方 0.35。
- 镜像相机位置 `(x, 2*plane_y - y, z)`；forward/up 都做 y 取反，用 `Transform3D(...).looking_at()` 构造；水面 shader 用 `vec2(1.0 - SCREEN_UV.x, SCREEN_UV.y)` 采样（水平镜像）。
- 采样加 `normal.xz*0.012` 与少量正弦抖动；`filter_linear` 让 320×180 倒影在 640×360 水面上自然过渡；再对倒影做 3 次纵向采样平均（±0.0035 uv），让倒影更软、略透明。
- 反射权重 `clamp(fres*1.15+0.24,0,1)*reflection_strength`；基础 0.24 保证低机位也能看到木筏/帆倒影；Fresnel `pow(1-N·V,3)` 在掠射角增强。
- 颜色乘 `mix(1,sun_color,0.22)*0.70`，晚霞偏金、夜里偏冷。
- 水线接缝：水面 shader 用与船体一致的圆角矩形 SDF（半尺寸 1.13×1.55）画紧贴船体的亮沫线（带宽 0.04、世界哈希打碎）+ 向外 0.30 压暗 32% 的接触阴影；不需要额外贴图。
- 关闭倒影时视口 `UPDATE_DISABLED`，`u_reflection_on=0`。
- 残余误差：水面局部高度与木筏水线差 Δh 时，倒影约 2Δh 竖直偏移；木筏附近 Δh 通常 <0.15，肉眼不可见。

### 2.4 碎金 / 透明 / 昼夜

- 太阳路径高光 `sun_path = pow(max(dot(R,sun_dir),0),64)`，`col += sun_color*sun_path*0.16`；世界网格 `cell = floor(world.xz*20 + time*(2.3,-1.7))`，`sparkle = step(0.975,hash(cell)) * smoothstep(0.28,0.75,sun_path+fres*0.2) * amount`。
- 水材质 `render_mode unshaded, blend_mix, depth_draw_never`；`ALPHA = clamp(mix(0.68,1.0,fres)*u_opacity,0.25,1.0)`；透明度滑条 0–1 → `u_opacity = lerp(1.0,0.48,transparency)`。
- 海床 70×70（y=-3.4）+ 5 块小石头提供透水参照；海床 shader 低对比像素焦散。
- 昼夜：0/6.5/9/16/18.4/21.5/24h 关键帧，插值天穹/环境光/水色；太阳方位固定 222°，高度随时间；晚霞逆光；天穹 28 级色阶量化；木筏灯笼夜间 `OmniLight3D` + 自发光球 + 闪烁。

## 3. 参考实现

| 文件 | 作用 |
| --- | --- |
| [`godot-pixel-ocean/scripts/ocean.gd`](../../../godot-pixel-ocean/scripts/ocean.gd) | 海面网格、3 波、CPU 浮力 |
| [`godot-pixel-ocean/shaders/water.gdshader`](../../../godot-pixel-ocean/shaders/water.gdshader) | 波形/色阶/泡沫/倒影/碎金/透明 |
| [`godot-pixel-ocean/scripts/main.gd`](../../../godot-pixel-ocean/scripts/main.gd) | 倒影视口、镜像相机、昼夜关键帧 |
| [`godot-pixel-ocean/scripts/raft.gd`](../../../godot-pixel-ocean/scripts/raft.gd) | 五点浮力、水线高度 |
| [`godot-pixel-ocean/tools/probe_pixel_ocean.gd`](../../../godot-pixel-ocean/tools/probe_pixel_ocean.gd) | 720/1080 性能 probe |
| [`godot-pixel-ocean/docs/TECH.md`](../../../godot-pixel-ocean/docs/TECH.md) | §2–§11 实现/参数/性能 |
| [`godot-pixel-ocean/docs/迭代记录.md`](../../../godot-pixel-ocean/docs/迭代记录.md) | T-005 “船飞起来”根因与修复 |

## 4. 性能与证据【事实】

| 配置 | 平均 FPS | 最低采样 | 来源 |
| --- | ---: | ---: | --- |
| 默认 640×360 + 倒影 320×180 | **111.4** | 95 | T-20261120-002 / TECH §11 |
| 关闭倒影 | 130.8 | 123 | 同上 |
| 倒影 + 512×288 内部 | 103.9 | 99 | 同上 |

- 约 **104,604 primitives / 88 draw calls**；Intel HD 6000 30fps+ 余量充足。
- 主要成本：水面 48,841 顶点 × 3 波三角函数、640×360 水片元、额外一次 320×180 倒影渲染；无阴影/SSR/泛光/后处理。
- 倒影多出的 2 次纹理采样没有可测影响；首版 92 FPS 与 111.4 的差异主要是机器负载波动。

## 5. 坑 / 限制

1. **固定 y=0 镜像会让船“飞”**：波浪抬高水面时，倒影整体下移 2×波高；必须让镜像平面跟木筏水线走。
2. **倒影水平镜像**：镜像相机得到的是水平翻转图，采样要 `1 - SCREEN_UV.x`。
3. **倒影是低分辨率 320×180**：`filter_linear` + 3 次纵向采样软化；不要把它当高清反射。
4. **透明排序**：水面 `depth_draw_never`，木筏/鱼等透明体可能排序差异；水线 SDF 遮住接缝。
5. **CPU/GPU 波形必须同构**：`height_at()` 与顶点 shader 用同一组参数，否则浮力与画面错位。
6. **海面边缘**：必须把波幅收回 0 并融入天空色，否则远处露出网格锯齿。
7. **关闭倒影**：视口设 `UPDATE_DISABLED`，否则仍会付渲染成本。

## 6. 复用 checklist

- [ ] 先统一世界坐标系：顶点 shader、`v_world`、CPU `height_at()` 一致。
- [ ] 3 道波按表起步；先做“无倒影”基线，再加倒影。
- [ ] 镜像平面取载体水线（五点平均/平滑），不要固定 y=0；镜像相机 forward/up 都翻。
- [ ] 倒影采样做水平镜像 + 法线扰动 + 纵向 3 次平均。
- [ ] 水线用与船体一致的 SDF 亮沫/接触阴影遮接缝。
- [ ] 碎金只出现在太阳反射路径附近；世界网格 hash 稀疏。
- [ ] 透明/昼夜/灯笼做开关，便于对比性能和视觉。
- [ ] 720/1080 + 关倒影三档性能都测。

## 7. 许可 / 来源

- 代码/场景/贴图：本项目原创；参考视频只用于机制研究，未复制素材/代码。
- Godot 4.6 MIT；无第三方运行库。
- 复用波形/镜像相机参数时，在目标项目 `CREDITS.md` 注明 `game-tech/GT-R06` 与 T-20261120-005。
