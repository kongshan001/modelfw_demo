# GT-R11 · 雷达扫描 / 角度窗口 / 解析命中 / 指数余辉

- 领域：rendering · 2D VFX / 扫描
- 引擎/版本：Godot 4.6 stable · GL Compatibility · 1280×720 / 1920×1080
- 来源任务：T-20261130-003（done）；连锁闪电 T-20261127-002（**queued**）
- 状态：**已验证**（雷达 88/88 checks + 真实 GPU 性能）；连锁闪电部分**未实现**
- 适用：雷达/声呐/扫描 UI；目标命中后余辉、拖尾、方向翻转；可复用到“角度扫描 + 命中时间”的连锁闪电/脉冲 VFX。
- 不适用：需要真实 3D 雷达/体积扫描；目标数 >16（shader 固定 16 槽）。

## 1. 问题

雷达扫描若用逐帧角度穿越判断命中，低帧率/大步长会漏记；拖尾与目标余辉容易混在一起；方向翻转时拖尾跑到光束前方。需要一套**解析命中时间 + 独立拖尾/余辉 + 固定槽 uniform** 的实现。

## 2. 方案 / 公式 / 参数

### 2.1 坐标空间

```glsl
vec2 frag = UV * u_resolution;
vec2 p = (frag - u_center) / u_radius;  // 外环 r = 1
p.y = -p.y;                             // y 向上，与数学角一致
float r = length(p);
float a = atan(p.y, p.x);
```

- UI 可见时中心 `(0.37w, 0.54h)`，右侧留控制台；隐藏 UI 时移到 `(0.50w, 0.50h)` 并放大。
- 所有环/刻度/十字/拖尾/blip 乘 `inside = 1 - smoothstep(1-aa, 1+aa, r)`，盘外不绘制。

### 2.2 扫描角：积分 + UV Rotation

```gdscript
sweep_radians += TAU * speed * direction * dt
angle = fposmod(sweep_radians, TAU)
```

- 用积分而非 `TAU*time*speed`，速度滑块改变时角度不跳变。
- shader 中 `q = R(-θ)·p`，把坐标旋到光束方向；`q` 空间画 0.25 间隔网格与 q 轴（步骤 ③ 的可视化）。

### 2.3 扫描束：角度窗口

```glsl
float d = abs(wrap_pi(pixelAngle - u_angle));
float beam = exp(-pow(d / u_beam_width, 2.0) * 1.8); // 平滑主束
beam += exp(-d / (u_beam_width * 2.4)) * 0.34;        // 软旁瓣
beam += core_line * 0.85;                              // 恒定像素宽亮芯
```

- 主束是角度窗口，边缘天然平滑；亮芯按“到光束轴的垂直距离”计算，避免圆心处角度宽度发散。
- 径向 `smoothstep(0,0.05,r)·(1-smoothstep(0.955,1.0,r))` 让光束从中心出发、外环内收。
- 束宽 0.015–0.14 rad（整束约 1.7°–16°）。

### 2.4 扫光拖尾

```glsl
float behind = mod(u_direction * (u_angle - pixelAngle), TAU);
float fade = exp(-behind / u_tail_width);
float cut = 1.0 - smoothstep(u_tail_len * (0.60 + 0.24 * soft),
                             u_tail_len, behind);
float tail = fade * cut
           * smoothstep(0.0, 0.10, r)
           * (1.0 - smoothstep(0.90, 1.0, r))
           * (0.55 + 0.45 * soft);
```

- `behind=0` 正好在光束上；顺时针时 `u_direction=-1`，取另一侧角度差，拖尾自动翻到光束后方。
- 默认长度 1.05 rad（约 60°）、宽度 0.42 rad、软度 0.55；拖尾独立颜色，画在光束之前。

### 2.5 命中时间：解析回推（不是逐帧穿越）

```gdscript
var omega := TAU * speed
var progress := sweep_radians * direction        # 单调增长
for target in active_targets:
    var offset := fposmod(target.angle * direction, TAU)
    var revs := (progress - offset) / TAU
    if revs < 0: hit_time = -1; continue
    var k := floor(revs)
    var crossing := offset + k * TAU
    hit_time = time_value - (progress - crossing) / omega
```

- `(progress-crossing)/omega` 是“距离上次命中过去多少秒”，`hit_time` 总是本次最新命中的精确时刻，与帧率无关。
- `k` 比上一帧大时计入 `hits_total` 并更新 `last_hit`；只对活动目标（组过滤 + 数量上限后）记录。
- 切换方向/速度后，下一帧用当前 `progress/omega` 重算全部命中时间。

### 2.6 指数余辉

```gdscript
life  = base_lifetime * GROUP_FACTORS[group]   # ×0.6 / ×1.0 / ×1.7
age   = max(now - hit_time, 0)
glow  = exp(-age / life)
flash = exp(-age / 0.22)
```

- 步骤 ④ 单独展示命中时间：`glow=1` 保持，只让 `flash` 衰减；步骤 ⑤/⑥ 用完整 exp 衰减。
- 没再被扫到的目标继续按时间衰减，因为公式只依赖 `now` 与 `hit_time`。
- `glow/flash` 用 `PackedFloat32Array` 传给 shader；blip 颜色/形状由 `u_target_group` 选：A 实心圆点 + idle 环、B 菱形、C 空心环；halo/glow_disc/pulse 叠加。

### 2.7 Uniform / 状态机

- 固定 16 槽：`u_target_pos[16]`、`u_target_glow[16]`、`u_target_flash[16]`、`u_target_group[16]`、`u_target_count`；shader 用 `u_target_count` 提前退出。
- 6 步状态机：① 静止束（45°）② 旋转 ③ 局部网格 ④ 命中记录 ⑤ 衰减 ⑥ 拖尾；暂停冻结扫描角/now/余辉，重置归零但保留参数/配色/步骤。

### 2.8 连锁闪电的可复用关系（未实现）

T-20261127-002 要求“直线 → 锯齿 → 分叉 → 辉光 → 连锁”5 步。本条的以下部分可直接借用：

- **角度窗口 + 恒定像素宽亮芯**：适合扫描/能量束；闪电的“主干”可改用折线/带状 mesh。
- **解析命中时间**：多目标跳跃可用同样的“progress/offset/ω”解析回推，避免低帧漏记。
- **指数余辉/分组寿命**：命中闪光 + 衰减可复用；连锁跳跃的每段寿命/强度衰减可映射到 group/life。
- **固定槽 uniform**：16 个目标/节点上限，适合移动端。
- 但闪电需要额外：折线细分/位移噪声、分叉递归、辉光层、命中闪白/屏震/hitstop；这些**没有**在本项目实现，不能声称已验证。

## 3. 参考实现

| 文件 | 作用 |
| --- | --- |
| [`godot-radar-scan-afterglow/shaders/radar_scan.gdshader`](../../../godot-radar-scan-afterglow/shaders/radar_scan.gdshader) | 环/刻度/光束/拖尾/blip/网格 |
| [`godot-radar-scan-afterglow/scripts/radar_main.gd`](../../../godot-radar-scan-afterglow/scripts/radar_main.gd) | 扫描角积分、解析命中、余辉、uniform/HUD |
| [`godot-radar-scan-afterglow/tools/smoke_radar_scan.gd`](../../../godot-radar-scan-afterglow/tools/smoke_radar_scan.gd) | 88/88 checks |
| [`godot-radar-scan-afterglow/tools/probe_radar_scan.gd`](../../../godot-radar-scan-afterglow/tools/probe_radar_scan.gd) | 1280×720/240 帧性能 |
| [`godot-radar-scan-afterglow/docs/TECH.md`](../../../godot-radar-scan-afterglow/docs/TECH.md) | §1–§11 公式/参数/性能/限制 |
| [`godot-radar-scan-afterglow/README.md`](../../../godot-radar-scan-afterglow/README.md) | 效果展示/运行/验收 |

## 4. 性能与证据【事实】

| 测试 | 结果 | 来源 |
| --- | --- | --- |
| 1280×720 / 240 帧 | **151.6 FPS / 6.60 ms / engine_fps 147 / DC 140** | T-20261130-003 / TECH §9 |
| 1920×1080 SubViewport 截图 | HUD 约 40–90 FPS（PNG 保存/离屏会压低瞬时值） | 同上 |
| headless / GPU 600 帧启动 | 0 SCRIPT ERROR / ERROR | 同上 |
| 冒烟 | **88/88 PASS**，末行 `RADAR_SCAN_SMOKE_OK` | 同上 |

- 单个全屏 `canvas_item` shader，无贴图采样、无后处理 pass、无逐目标 Node2D；目标循环上限 16，`u_target_count` 提前 break。
- 2D MSAA 关闭；线宽用固定像素平滑，不依赖 `fwidth`（Compatibility 更稳）；统计/命中日志每 0.22s 刷新。

## 5. 坑 / 限制

1. **16 槽固定**：增加目标要改数组长度并重编译；大量目标需分页/聚合。
2. **顺时针命中时间**：按当前速度解析外推；在一圈中间改速度，已记录的最新命中会按新速度重算，是演示可接受的近似。
3. **1920 是截图/离屏路径**：本机屏幕宽度不足时实窗被限制，但 `canvas_items` 仍按 16:9 工作。
4. **中文字体**：依赖系统 PingFang/苹方等；没有内置字体，缺字体环境会回退。
5. **拖尾/余辉是两套数据**：不要用同一个 fade 变量；否则命中目标消失后拖尾还在/反之。
6. **方向翻转**：`u_direction` 必须参与 `behind` 计算，否则拖尾跑到光束前方。
7. **连锁闪电未实现**：不要用本条雷达性能/截图冒充 T-20261127-002；闪电需要折线/分叉/辉光/屏震等额外工作。

## 6. 复用 checklist

- [ ] 先定扫描角积分 + `fposmod`；不要用 `TAU*time*speed`。
- [ ] 光束用角度窗口 + 恒定像素宽亮芯；束宽用弧度。
- [ ] 拖尾用 `behind=mod(dir*(angle-pixel),TAU)`；方向翻转自动换边。
- [ ] 命中用解析回推（progress/offset/k/ω），不要逐帧穿越。
- [ ] 余辉 `exp(-(now-hit)/life)`；分组寿命 ×0.6/×1.0/×1.7。
- [ ] 目标固定槽 + count 提前退出；移动端控制在 16。
- [ ] 6 步状态机便于教学/截图；暂停/重置要冻结/归零。
- [ ] 连锁闪电复用角度/命中/余辉，但折线/分叉/屏震需另做 PoC。

## 7. 许可 / 来源

- 代码/UI/配色：本项目原创；参考视频只研究技术抽象（UV 旋转、角度窗口、拖尾、命中时间、指数衰减），未复制素材/代码。
- Godot 4.6 MIT；无第三方运行库。
- 复用参数/公式时，在目标项目 `CREDITS.md` 注明 `game-tech/GT-R11` 与 T-20261130-003；连锁闪电部分等 T-20261127-002 完成后再补证据。
