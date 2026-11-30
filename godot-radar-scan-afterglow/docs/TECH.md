# TECH · 扫描与余辉

Godot 4.6 / GL Compatibility / 2D CanvasItem shader 实现说明。全部绘制在一个全屏 `ColorRect` 的 `radar_scan.gdshader` 中；GDScript 只负责扫描角积分、命中时间、指数余辉、uniform 推送和 HUD。

## 1. 坐标空间

```glsl
vec2 frag = UV * u_resolution;          // 画布像素
vec2 p = (frag - u_center) / u_radius;  // 雷达局部坐标，外环 r = 1
p.y = -p.y;                             // y 向上，与数学角一致
float r = length(p);
float a = atan(p.y, p.x);               // 像素角，−π…π
```

- `u_center`、`u_radius`、`u_resolution` 由 `radar_main.gd::_update_geometry()` 按视口尺寸设置。
- UI 可见时雷达中心在画面 `(0.37w, 0.54h)`，为右侧控制台留空间；**隐藏 UI 时中心移到 `(0.50w, 0.50h)` 并放大**，方便纯视觉截图/GIF。
- 所有环、刻度、十字线、拖尾、blip 都乘 `inside = 1 - smoothstep(1−aa, 1+aa, r)`，盘外不绘制。

## 2. 扫描角与 UV Rotation

主脚本维护单调的 `sweep_radians`：

```gdscript
sweep_radians += TAU * speed * direction * dt
angle = fposmod(sweep_radians, TAU)      # 步骤 ① 固定为 45°
```

`direction = +1` 逆时针，`−1` 顺时针。用积分而非 `TAU * time * speed`，速度滑块改变时角度不会跳变。

局部坐标（步骤 ③）在 shader 中：

```glsl
float c = cos(-u_angle);
float s = sin(-u_angle);
vec2 q = vec2(c * p.x - s * p.y, s * p.x + c * p.y); // R(-θ)·p，光束落在 +x
```

`q` 空间画旋转的 0.25 间隔网格与 q 轴（q.x 沿光束、q.y 垂直），这就是教程里“把坐标旋到光束方向”的可视化。

## 3. 扫描束：角度窗口

```glsl
float d = abs(wrap_pi(pixelAngle - u_angle));
float beam = exp(-pow(d / u_beam_width, 2.0) * 1.8); // 平滑主束
beam += exp(-d / (u_beam_width * 2.4)) * 0.34;        // 软旁瓣
beam += core_line * 0.85;                              // 恒定像素宽的亮芯
```

- 主束是角度窗口（`u_beam_width` 为半宽弧度），边缘天然平滑，不需要 `if`。
- 亮芯按“到光束轴的垂直距离”计算，避免角度宽度在圆心处发散；宽度以像素为单位。
- 径向 `smoothstep(0, 0.05, r) · (1 − smoothstep(0.955, 1.0, r))` 让光束从中心出发、在外环内收住。
- 束宽滑块范围 0.015–0.14 rad，对应整束约 1.7°–16°。

## 4. 扫光拖尾：角度/时间渐隐

拖尾与目标余辉是两套独立数据：

```glsl
float behind = mod(u_direction * (u_angle - pixelAngle), TAU); // 落后扫描角
float fade = exp(-behind / u_tail_width);
float cut = 1.0 - smoothstep(u_tail_len * (0.60 + 0.24 * soft),
                             u_tail_len, behind);
float tail = fade * cut
           * smoothstep(0.0, 0.10, r)
           * (1.0 - smoothstep(0.90, 1.0, r))
           * (0.55 + 0.45 * soft);
```

- `behind` 为 0 表示正好在光束上，越大表示越落后。**顺时针时 `u_direction = −1`，取另一侧的角度差**，拖尾自动翻到光束后方。
- `u_tail_width` 控制指数衰减的可见宽度；`u_tail_len` 是硬截断长度；`u_tail_softness` 同时柔化远端截断与整体强度。
- 拖尾使用独立的 `u_tail` 颜色，画在光束之前；目标余辉在 blip 上，二者不会混淆。
- 默认长度 1.05 rad（约 60°）、宽度 0.42 rad、软度 0.55。

## 5. 命中时间：解析回推

GDScript 为每个目标维护 `hit_time`。**不用逐帧角度穿越判断**（低帧率/大步长会漏），而是用扫描进度解析回推：

```gdscript
var omega := TAU * speed
var progress := sweep_radians * direction        # 始终单调增长
for target in active_targets:
    var offset := fposmod(target.angle * direction, TAU)
    var revs := (progress - offset) / TAU
    if revs < 0: hit_time = -1; continue
    var k := floor(revs)
    var crossing := offset + k * TAU
    hit_time = time_value - (progress - crossing) / omega
```

- `progress` 每转一圈增加 `2π`；`offset` 是目标在扫描方向上的起始角。`k` 是已完成的圈数。
- `(progress − crossing) / omega` 是“距离上次命中过去了多少秒”，因此 `hit_time` 总是**本次最新一次命中**的精确时刻，与帧率无关。
- 当 `k` 比上一帧大时计入 `hits_total` 并更新 `last_hit`；HUD 的命中日志使用 `now − hit_time` 排序。
- 只对“活动目标”记录（组过滤 + 数量上限之后的集合）；步骤 ①–③ 不启用命中，`hit_time = −1`。
- 切换方向或速度后，下一帧会用当前 `progress`/`omega` 重算全部命中时间。

## 6. 指数衰减

```gdscript
life  = base_lifetime * GROUP_FACTORS[group]   # ×0.6 / ×1.0 / ×1.7
age   = max(now - hit_time, 0)
glow  = exp(-age / life)
flash = exp(-age / 0.22)                        # 命中闪光环
```

- 步骤 ④ 为了单独展示“命中时间”，命中后 `glow = 1.0` 保持亮起，只让 `flash` 衰减。
- 步骤 ⑤/⑥ 使用完整 `exp` 衰减；没被再次扫到的目标继续按时间衰减，因为公式只依赖 `now` 与 `hit_time`。
- `glow`、`flash` 通过 `PackedFloat32Array` 传给 shader；blip 的颜色/形状由 `u_target_group` 选择：
  - A 组实心圆点 + idle 环、B 组菱形、C 组空心环；
  - `halo`、`glow_disc` 与 `pulse`（命中扩散环）叠加在 blip 上。

## 7. Uniform 列表

| uniform | 类型 | 用途 |
| --- | --- | --- |
| `u_resolution`, `u_center`, `u_radius` | vec2/vec2/float | 像素几何 |
| `u_time` | float | idle 标记呼吸、颗粒种子 |
| `u_angle`, `u_beam_width` | float | 扫描角与角度窗口 |
| `u_tail_len`, `u_tail_width`, `u_tail_softness`, `u_direction` | float | 拖尾与方向 |
| `u_tail_on`, `u_local_on` | bool | 步骤 ⑥ / ③ 开关 |
| `u_target_count` | int | 活动目标数（≤16） |
| `u_target_pos[16]` | vec2[16] | 目标局部坐标（y 向上） |
| `u_target_glow[16]` | float[16] | exp 余辉亮度 |
| `u_target_flash[16]` | float[16] | 命中闪光 |
| `u_target_group[16]` | float[16] | 组索引 0/1/2 |
| `u_bg_top`, `u_bg_bottom`, `u_disc`, `u_grid`, `u_beam`, `u_tail`, `u_accent`, `u_group_a/b/c` | vec4 source_color | 青绿/琥珀配色 |

主脚本每次状态变化都会重填 16 槽数组：活动目标按 `active_indices` 顺序打包，其余槽保持 0；shader 用 `u_target_count` 提前退出循环。

## 8. 步骤与状态机

| step | 旋转 | 局部网格 | 命中记录 | 余辉 | 拖尾 |
| --- | --- | --- | --- | --- | --- |
| ① 静止束 | 否（45°） | 否 | 否 | 否 | 否 |
| ② 旋转 | 是 | 否 | 否 | 否 | 否 |
| ③ 局部 | 是 | 是 | 否 | 否 | 否 |
| ④ 命中 | 是 | 否 | 是 | 保持 1.0 | 否 |
| ⑤ 衰减 | 是 | 否 | 是 | exp | 否 |
| ⑥ 拖尾 | 是 | 否 | 是 | exp | 是 |

暂停时主脚本停止 `advance()`，扫描角、`now` 和余辉全部冻结；重置把 `time/sweep/hit_time/glow` 归零，保留参数、配色与步骤。

## 9. 性能

实测环境：Godot 4.6.stable，GL Compatibility，Intel HD Graphics 6000，OpenGL 4.1 INTEL-18.8.16，macOS。

| 测试 | 结果 |
| --- | --- |
| `probe_radar_scan.gd` 1280×720 / 240 帧 | **151.6 FPS / 6.60 ms / engine_fps 147 / DC 140** |
| 1920×1080 SubViewport 截图 | HUD 显示 约 40–90 FPS；PNG 保存与离屏渲染会压低瞬时 FPS |
| headless / GPU 600 帧启动 | 0 `SCRIPT ERROR` / 0 `ERROR:` |
| 冒烟 | 88/88 PASS，末行 `RADAR_SCAN_SMOKE_OK` |

性能设计：
- 单个全屏 `canvas_item` shader，无贴图采样、无后处理 pass、无逐目标 Node2D；
- 目标循环上限 16，`u_target_count` 提前 break；
- 2D MSAA 关闭，线宽用固定像素平滑，不依赖 `fwidth`（Compatibility 下更稳）；
- UI 是普通 Control；统计与命中日志每 0.22 s 刷新一次，不逐帧重建；
- 截图工具用 1920×1080 SubViewport + HUD ×1.5，不改变运行时窗口设置。

## 10. 自测与复现

```bash
godot --headless --path godot-radar-scan-afterglow -s tools/smoke_radar_scan.gd
godot --path godot-radar-scan-afterglow --resolution 1280x720 -s tools/probe_radar_scan.gd
godot --path godot-radar-scan-afterglow -s tools/screenshot_radar_scan.gd
./godot-radar-scan-afterglow/tools/build_media.sh
./godot-radar-scan-afterglow/tools/verify.sh
```

## 11. 已知限制

- shader 数组固定 16 槽；增加目标需要改数组长度并重新编译。
- 顺时针命中时间按当前速度的解析外推；如果在一圈中间改速度，已记录的最新命中时刻会按新速度重算，这是 UI 演示可接受的近似。
- 1920×1080 是截图/离屏路径；本机显示器宽度不足时，`--resolution 1920x1080` 的实窗会被系统限制，但 `canvas_items` 拉伸逻辑仍按 16:9 工作。
- 中文依赖系统字体（PingFang SC / 苹方等）；没有内置字体文件，缺字体环境会回退成其他 CJK/无衬线字体。
- 截图里的 FPS 是真实引擎 FPS，但会被 PNG 写入拖慢；以 probe 的 151.6 FPS 为准。
