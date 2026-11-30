# GT-R02 · Voronoi F1/F2/F3 池底焦散（可调试光网）

- 领域：rendering · shader / 焦散
- 引擎/版本：Godot 4.6 stable · GL Compatibility · 1280×720 / 1920×1080
- 来源任务：T-20261127-016（done）
- 状态：**已验证**（93 项 smoke + 真实 GPU 性能）
- 适用：池底、河床、圆石上的青白光网；熔岩裂缝/闪电光带等“距离差亮纹”变体。
- 不适用：需要真实光子/流体焦散；大面积屏幕空间后处理；移动端需要极低 overdraw 的透明水面。

## 1. 问题

焦散常见实现是采样一张噪声/水波纹理再叠加，但线宽、交点、聚散不受控，做不出“Voronoi 边界亮、交点鼓结、局部聚光”的结构；且调试困难，难以判断 F1/F2/宽度分别错在哪。

## 2. 方案 / 公式 / 参数

### 2.1 特征点格网

每个整数格一个轻微不规则的特征点：

```glsl
vec2 h = caustic_hash22(cell + g + seedOffset);
vec2 site = cell + g + 0.10 + 0.80 * h;   // 留在格内 10%–90%
```

Hash 用无三角函数的三次乘加：

```glsl
vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
p3 += dot(p3, p3.yzx + 33.33);
return fract((p3.xx + p3.yz) * p3.zy);
```

### 2.2 3×3 邻域搜索

对当前格与周围 8 格共 9 个特征点，记录 F1（最近）、F2（次近）、F3（第三近，仅用于交点鼓结）。比较用距离平方，循环结束统一开方：

```glsl
if (d < f1)      { f3 = f2; f2 = f1; f1 = d; nearest = site; }
else if (d < f2) { f3 = f2; f2 = d; }
else if (d < f3) { f3 = d; }
```

3×3 对“最近两个特征点必在相邻 9 格内”是必要且足够的（不考虑极端硬直边界）；固定边界循环可常量化展开。

### 2.3 距离差与指数亮纹

```glsl
float gap = max(F2 - F1 - u_gap_threshold, 0.0);
float localWidth = u_width * mix(0.78, 1.46, smoothstep(0.0, 0.9, F1));
float core = exp(-pow(gap / localWidth, 2.0));
float halo = pow(exp(-gap / (u_width * u_softness * 7.0)), 1.35) * u_soft_light;
```

- Voronoi 边界上两个最近点等距，`gap=0`，指数项峰值；离边界越远衰减。
- 线宽随 F1 缓变，避免整张网像等宽线框。
- 交点鼓结：

```glsl
float junction = exp(-pow((F3 - F1) / (u_width * 2.35), 2.0));
```

F3 复用同一轮 9 格循环，没有额外采样。

### 2.4 坐标扭曲 / 漂移 / 聚散

```glsl
float anim = time * u_speed;
vec2 flow = vec2(cos(radians(u_flow_angle)), sin(radians(u_flow_angle))) * 0.080 * anim;
vec2 q = world_xz * u_scale + flow;
vec2 w = vec2(
  sin(q.y*0.24 + t*0.13) + 0.46*sin(q.x*0.12 - t*0.08 + 1.7),
  cos(q.x*0.27 - t*0.11) + 0.46*cos(q.y*0.14 + t*0.07 + 4.2)
);
w += 0.24 * vec2(sin(q.y*0.87 - t*0.05), cos(q.x*0.79 + t*0.04));
q += w * u_warp_amount * 0.40;
```

- 双频解析正弦（非 fBm）足够把直边 Voronoi 弯成有机边界。
- 聚散：两个低频 value noise 混合成照明包络 `gather = mix(1.0, 0.10 + 1.92*pow(m,1.70), u_gather)`，同时乘核心与柔光。
- 鼠标聚焦：`focus = 1.0 + u_focus.w * exp(-dot(world_xz-u_focus.xy, world_xz-u_focus.xy) * 0.22)`。

### 2.5 最终颜色与变体

```glsl
vec3 col = glowColor * halo * 1.00;
col += lineColor * core;
col += mix(lineColor, vec3(1.0), 0.42) * clamp(junction, 0.0, 1.0) * 0.66;
```

- 光网与表面底色相加；底色/圆石自身受光由 surface shader 负责。
- 熔岩变体复用同一距离差核心，把颜色/噪声/发光换成熔岩裂缝。
- 单格教学对照：`u_search_3x3=0` 时只查本格一个特征点，F2 无效；用 F1 等距环 + 深色格缝展示“单格测距”的不连续，与 3×3 连续光网对照。

### 2.6 参数起步值

| 参数 | 起步值 | 说明 |
| --- | --- | --- |
| `u_scale` | 2.35 → 1.18 → 1.02 → **0.72** | 逐步放大，最终约 17–20 个主格宽 |
| `u_width` | 0.04–0.12 | 线宽；随 F1 0.78–1.46 倍变化 |
| `u_gap_threshold` | 0.0–0.05 | 边界归零阈值 |
| `u_softness` / `u_soft_light` | 1.0–2.5 / 0.2–0.6 | 柔光尾 |
| `u_warp_amount` | 0.0–1.0 | 双频扭曲 |
| `u_gather` | 0.0–1.0 | 明暗聚散 |
| 调试 | F1 / F2 / gap / 单格 | 先看中间量，再上最终材质 |

## 3. 参考实现

| 文件 | 作用 |
| --- | --- |
| [`godot-pool-caustics/shaders/caustics.gdshaderinc`](../../../godot-pool-caustics/shaders/caustics.gdshaderinc) | F1/F2/F3 核心、gap、core/halo/junction、warp、gather |
| [`godot-pool-caustics/shaders/pool_floor.gdshader`](../../../godot-pool-caustics/shaders/pool_floor.gdshader) | 池底贴图 + 焦散叠加 |
| [`godot-pool-caustics/shaders/pool_rock.gdshader`](../../../godot-pool-caustics/shaders/pool_rock.gdshader) | 圆石表面投影 |
| [`godot-pool-caustics/shaders/water_veil.gdshader`](../../../godot-pool-caustics/shaders/water_veil.gdshader) | 水面低强度微光 |
| [`godot-pool-caustics/scripts/pool_world.gd`](../../../godot-pool-caustics/scripts/pool_world.gd) | 场景/材质/参数/调试视图接线 |
| [`godot-pool-caustics/tools/smoke_pool_caustics.gd`](../../../godot-pool-caustics/tools/smoke_pool_caustics.gd) | 93 项 smoke |
| [`godot-pool-caustics/docs/TECH.md`](../../../godot-pool-caustics/docs/TECH.md) | §2 公式、§7 性能、§8 验收 |

## 4. 性能与证据【事实】

| 场景 | 平均 FPS | 平均帧时间 | draw calls | 来源 |
| --- | ---: | ---: | ---: | --- |
| 1280×720 真实窗口，240 帧 | **105.9** | 9.45 ms | 143 | T-20261127-016 / TECH §7 |
| 1920×1080 离屏 SubViewport，120 帧 | **58.2** | 17.19 ms | 143 | 同上 |

- 多次运行 1280 为 94.6–105.9 FPS，1080 为 53.5–58.2 FPS（最后一次取上表）。
- 93 项 smoke 覆盖节点/贴图/材质、6 个参数、7 个调试视图、单格/3×3、四个构成开关、水面微光、聚焦射线、熔岩切换、暂停/重置/HUD。
- 几何约 2.9 万三角形；22 块圆石共享 2 个 material；无真实阴影/Glow/后处理。
- draw calls 含 HUD 的 Control 批次；场景本体无第三方模型/贴图。

## 5. 坑 / 限制

1. **3×3 是必要且足够**：扩大到 5×5 只会增加采样，不会改善普通边界；极端硬直边界才需另处理。
2. **距离平方比较**：9 次平方根会显著增加 ALU；循环后统一开方。
3. **参考视频是 2D 投射**：本实现直接把世界空间场投到 3D 池底/圆石，近景包裹感更强，但更容易像“网”；需要 warp/gather/线宽变化打散。
4. **参考分辨率限制**：匿名接口只拿到 852×480，无法做 1440p 逐像素对比；视觉判断基于 480p 帧。
5. **光网不是体积光**：水面只是低强度可加性微光，没有真实折射。
6. **单格对照是教学**：显示 F1 等距环，不是完整光网；UI 必须标注。
7. 若把该 shader 直接贴到平面，注意世界坐标 scale 与场景单位；换场景要重调 `u_scale`。

## 6. 复用 checklist

- [ ] 先做 F1/F2/gap/单格 4 个调试视图，确认距离差正确，再做最终颜色。
- [ ] 用 3×3 固定循环 + 距离平方；F3 复用同一轮。
- [ ] 线宽随 F1 变化；加 warp/gather，避免“等宽线框”。
- [ ] 交点鼓结只在 F3 接近 F1 时出现，不改变两侧线宽。
- [ ] 先平面 shader，再上池底/圆石；先单格教学，再 3×3。
- [ ] 熔岩/闪电变体复用 gap/core，只换颜色与噪声。
- [ ] 性能用独立 probe；截图批量写盘会拉低实时 FPS。
- [ ] 记录参考分辨率限制；不要伪造高清对比。

## 7. 许可 / 来源

- 代码/场景/贴图：本项目原创；参考视频只研究方法的抽象（Voronoi F1/F2、3×3、坐标扭曲、交点鼓结、聚散），未复制视频代码/素材。
- Godot 4.6 MIT；无第三方运行库。
- 复用时在目标项目 `CREDITS.md` 注明来源 `game-tech/GT-R02` 与 T-20261127-016。
