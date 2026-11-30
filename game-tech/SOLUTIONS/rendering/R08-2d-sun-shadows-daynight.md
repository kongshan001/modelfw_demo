# GT-R08 · 2D 日照 / 影长公式 / 两段树影 / 昼夜窗户

- 领域：rendering · 2D 光照 / 昼夜
- 引擎/版本：Godot 4.6 stable · GL Compatibility · 1280×720 / 1920×1080
- 来源任务：T-20261125-007（樱花日照，done）；T-20261125-010（HD-2D 光照/窗户，done）；T-20261127-003（昼夜窗户专项，**queued**）
- 状态：**已验证**（樱花 136 checks；HD-2D 75 checks）；“雨镇昼夜窗户”专项仍未实现
- 适用：2D 俯视/等轴场景，用三角函数做太阳高度/方位、全局受光、树冠+树干两段影；昼夜切换时窗户/路灯发光。
- 不适用：需要真实 3D 阴影/体积光；需要在 GL Compatibility 下依赖 `Light2D` 实时阴影（实测不输出）。

## 1. 问题

2D 场景的动态日照常见两种极端：全屏 tint（没有方向/影长）或逐物 Light2D（配置繁琐、GL 兼容性差）。需要一套**纯数学驱动**的太阳模型：时间 → 高度角/方位角 → 全局光向量 → 影长/影向；同时让窗户/路灯在夜间以加法光池亮起，而不是把整张图调亮。

## 2. 方案 / 公式 / 参数

### 2.1 太阳模型（樱花 T-007）

```gdscript
arc       = (hour - 12) / 6          # 06:00=-1, 12:00=0, 18:00=+1
elevation = 70° * cos(|arc| * π/2)   # 正午 70°
azimuth   = 90° + arc * 60°          # 屏幕平面角；08:00=50°, 12:00=90°, 17:00=140°
sun_dir   = (cos(az), -sin(az))      # 屏幕 y 向下；0°=右，90°=上
shadow_dir = -sun_dir                # 地面影向 = 太阳向量取反
```

| 时刻 | 高度角 | 说明 |
| --- | ---: | --- |
| 08:00 | 35.00° | 与 16:00 对称 |
| 09:45 | 58.20° | 参考视频 09:45 显示 58.2° |
| 12:00 | 70.00° | 余弦模型正午 |
| 17:00 | 18.12° | 进入影长封顶区 |

- 影长：

```gdscript
elev_c = clamp(elevation, 1.0, 89.5)
raw    = visual_height / tan(deg_to_rad(elev_c))
cap    = visual_height * maximum_multiple
length = min(raw, cap)
```

树上限 **1.8H**、石头上限 1.6H；主角树视觉高度 ≈131 px；08:00 影长 ≈187 px（1.43H）；12:00 ≈47.7 px（0.364H）；17:00 原始 401 px → 封顶 **236 px（1.80H）**。参考视频 12:03 的 0.36 倍与 `1/tan(70°)=0.364` 一致。

### 2.2 两段式树影（樱花）

```text
direction    = -sun_plane_dir(hour)
total_length = min(H / tan(elev), 1.8H)
trunk_length = min(T / tan(elev), total_length)
crown_length = total_length - trunk_length
junction     = base + direction * trunk_length
tip          = base + direction * total_length
```

- 树干影从 `base` 到 `junction`；树冠影底边中心放在 `junction`，沿 `direction` 拉伸 `crown_length`；`trunk_length + crown_length = total_length`，没有悬空/断脚。
- 树干影：20×64 锥形条，`centered=false`，原点顶部中心，`rotation = direction.angle() - PI/2`，`scale.y = trunk_length/64`。
- 树冠影：树冠 alpha 剪影，原点底边中心，`rotation = atan2(direction.x, -direction.y)`，`scale.y = crown_length/crown_texture_height`。
- 剪影边缘 1–2px alpha 软化（0.48/0.74/0.92），再乘全局阴影 alpha。
- 石头 `trunk_height=0`，单段剪影 + 接触影。
- 每个投影体可 `get_report()`：`raw_length/total_length/trunk_length/crown_length/junction/tip/capped/direction/visible`。

### 2.3 全局光照（不逐物传参）

- 3 个全局 shader uniform（`project.godot` 注册，主脚本每帧写）：树木/草/花/石头/花瓣共享 `foliage_light`，地面/树篱共享 `ground_light`，影子用 `cast_shadow`。
- 色温/阴影冷色按时间关键帧插值；阴影不是纯黑，而是冷色 + 全局 alpha。

### 2.4 昼夜窗户 / 路灯（HD-2D T-010）

- `CanvasModulate` 环境色：白天中性 `#6b776c`、暖 `#84755c`、冷 `#7d9099`、夜晚 `#3b4661`。
- `DirectionalLight2D`：颜色 `#fff0d2`（中性）/`#ffc46e`（暖）/`#b9d4ff`（冷），夜晚再向 `#9db4e8` 插值 78%；白天能量 = UI 光强度，夜晚 ×0.34。
- 灯笼 `PointLight2D`：128×128 径向衰减，夜晚能量 1.6，颜色 `#ffb45f` + 加色 glow。
- 窗光 `PointLight2D ×2`：小范围，夜晚 **0.42**，颜色 **`#ffbc64`**；农夫手提灯 1 盏。
- 灯光纹理做 **1/40 alpha 台阶**，避免平滑渐变完全失去像素感；sprite 本体仍硬像素。
- 夜间曝光/暖冷/萤火/路灯光按“夜度”递增；避免第一版昼夜色温反转。
- **GL Compatibility 限制**：本机 Godot 4.6 + Intel HD 6000 + GL 下 `Light2D` 阴影不输出；运行时判断 `RenderingServer.get_rendering_device() != null`：Vulkan/Forward+/Mobile 用真实 Light2D 阴影，GL 用剪影投影长影回退；`LightOccluder2D` 始终保留。
- 剪影投影：`d = (-sinθ, cosθ)`；Sprite2D 变换 `x_axis=(flip,0)`、`y_axis=-d*(L/h)`，沿光方向剪切。

## 3. 参考实现

| 文件 | 作用 |
| --- | --- |
| [`godot-sakura-sunlight/scripts/sun_model.gd`](../../../godot-sakura-sunlight/scripts/sun_model.gd) | 纯数学：刻数/高度角/方位角/影长/色温 |
| [`godot-sakura-sunlight/scripts/shadow_caster.gd`](../../../godot-sakura-sunlight/scripts/shadow_caster.gd) | 树干+树冠两段影、石头单段影 |
| [`godot-sakura-sunlight/shaders/foliage_light.gdshader`](../../../godot-sakura-sunlight/shaders/foliage_light.gdshader) / [`ground_light.gdshader`](../../../godot-sakura-sunlight/shaders/ground_light.gdshader) / [`cast_shadow.gdshader`](../../../godot-sakura-sunlight/shaders/cast_shadow.gdshader) | 全局受光/阴影 |
| [`godot-sakura-sunlight/tools/smoke_sakura_sunlight.gd`](../../../godot-sakura-sunlight/tools/smoke_sakura_sunlight.gd) | 136 项 smoke |
| [`godot-hd2d/scripts/hd2d_world.gd`](../../../godot-hd2d/scripts/hd2d_world.gd) | CanvasModulate/DirectionalLight2D/灯笼/窗光 |
| [`godot-hd2d/shaders/`](../../../godot-hd2d/shaders) | 后处理/移轴/剪影长影 |
| [`godot-hd2d/tools/smoke_hd2d.gd`](../../../godot-hd2d/tools/smoke_hd2d.gd) | 75 项 smoke |
| [`godot-sakura-sunlight/docs/TECH.md`](../../../godot-sakura-sunlight/docs/TECH.md) / [`godot-hd2d/docs/TECH.md`](../../../godot-hd2d/docs/TECH.md) | 公式/参数/性能/限制 |

## 4. 性能与证据【事实】

| 项目 | 场景 | 平均 FPS | 最低 FPS | draw calls | 来源 |
| --- | --- | ---: | ---: | ---: | --- |
| 樱花 | 1280×720 隔离，含 HUD/66 花瓣/全部阴影 | **159.2** | 154.0 | 79 | T-20261125-007 / TECH §9 |
| 樱花 | 1920×1080 离屏 | 129.8 | 128.6 | 79 | 同上 |
| 樱花 | 1280×720 完整 verify 并发负载 | 91.7 | 71.0 | 79 | 同上 |
| 樱花 | 1920×1080 并发负载 | 51.3 | 36.2 | 79 | 同上 |
| HD-2D | 1280×720 移轴开 | **195.1** | 74.6 | 153 | T-20261125-010 / TECH §7 |
| HD-2D | 1280×720 移轴关 | 225.4 | 104.8 | 151 | 同上 |
| HD-2D | 1920×1080 离屏移轴开 | 85.8–91.2 | 14.4–25.7 | 153 | 同上 |

- 樱花：`SAKURA_SUNLIGHT_SMOKE_OK checks=136`；像素差异 08→12 0.333、12→16.6 0.458、阴影开/关 0.035。
- HD-2D：`HD2D_SMOKE_OK checks=75`；headless/真实 GPU 600 帧 0 ERROR/WARNING。
- 樱花 12 个投影体、影子约 300–410 顶点；HD-2D 73 株作物/26 萤火/9 长影/15 接触影是 dc 主要来源。

## 5. 坑 / 限制

1. **影长 tan 爆炸**：高度角 clamp 1–89.5°；封顶 1.8H/1.6H 必须做，否则黄昏影子无穷长。
2. **两段影接缝**：树干段与树冠段必须共享 `junction`；否则断脚/悬空。
3. **关闭阴影时仍要更新变换**：否则再打开会冻结在旧时刻（本项目修过的 bug）。
4. **GL Compatibility 无 Light2D 阴影**：不要把它当配置错误；用渲染器判断 + 剪影回退。
5. **夜间不要用全屏 tint 代替灯光**：窗户/路灯是加法光池 + glow；否则所有东西一起变蓝/变亮。
6. **灯光纹理台阶**：1/40 alpha 台阶保留像素感；smooth 渐变会破坏像素风。
7. **雨镇昼夜窗户专项（T-20261127-003）仍未实现**：本条只记录 HD-2D 已验证的窗户光参数，不冒充该 follow-up 的交付。
8. **色温反转**：昼夜关键帧要按“夜度”正确递增；第一版曾出现反转。

## 6. 复用 checklist

- [ ] 先写纯数学 `sun_model`（时间→高度/方位/影长），再写节点/材质。
- [ ] 高度角 clamp 1–89.5°；树/石分别设上限。
- [ ] 两段影共享 junction；石头 trunk=0；剪影边缘软化。
- [ ] 全局光照只写 2–3 个 shader 向量，不逐物传参。
- [ ] 窗户/路灯用 PointLight2D + 加法 glow/地面光池；夜间能量/颜色按表。
- [ ] GL 下先测 Light2D 阴影；不输出就走剪影回退。
- [ ] 像素灯光纹理做 alpha 台阶；sprite 保持 NEAREST。
- [ ] 关闭阴影/改时间时仍更新变换；smoke 覆盖。
- [ ] 输出 debug 视图（影长/分段/H/L/向量），便于验收。

## 7. 许可 / 来源

- 代码/场景/像素素材：本项目原创；参考视频只研究技术抽象（三角函数日照、两段影、URP 2D 光照），未复制 Unity/C# 源码或素材。
- Godot 4.6 MIT；无第三方运行库。
- 复用公式/参数时，在目标项目 `CREDITS.md` 注明 `game-tech/GT-R08` 与 T-20261125-007 / T-20261125-010。
