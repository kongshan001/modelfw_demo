# TECH · 同一条河 · 8 种 2D 水面做法

- 引擎/版本：Godot **4.6 stable** · **GL Compatibility** · 1280×720 · 2D CanvasItem
- 项目：`godot-creek-water-lab/`（原创程序化，无外部资产/字体/音频文件，无第三方运行库）
- 参考：B 站 **BV16zCRzjEaP**（左右互搏猫，10:01）→ 只做机制与视觉语言研究；插件的 GitHub 仓库无 license，**未复制代码/资产**（详见 [复刻来源与效果对照](复刻来源与效果对照.md) 与 [CREDITS](../CREDITS.md)）
- 验收口径：headless 600 帧 0 ERROR；`CREEK_WATER_SMOKE_OK checks=238 failures=0`；真实 GPU 12 张截图；14.5 s MP4 + GIF；Intel HD Graphics 6000 上 8 种默认模式 ≥30 fps（实测 91.5–228.7 fps，P95 7.18–15.60 ms）

---

## 1. 架构总览

```text
Main (Control, scripts/main.gd)
├─ Ground          TextureRect 640×360 河床美术（拉伸到 1280×720，1 dc）
├─ Mode1..Mode8    一次只显示 1 个（7 个全屏 ColorRect + 1 个 MeshInstance2D 曲线网格，各 1 dc）
│    shaders/mode1_sheet … mode8_shallow（+ common.gdshaderinc）
├─ Ripples         MultiMeshInstance2D（64 实例双环涟漪，1 dc）
├─ RiverArt        Node2D：单 ArrayMesh（顶点色）→ draw_mesh 1 dc（岩石/芦苇/睡莲/花/闸门）
├─ Rain            ColorRect（全屏 3 层雨丝，1 dc；仅雨强>0 显示）
├─ EditOverlay     Control：河道控制点/宽度手柄/中心线（仅编辑模式）
└─ HUD (CanvasLayer)：CreekHud — 8 模式按钮 / 模式卡 / 7 开关 / 6 滑条 / 6 动作 / 选型表 / 水位面板
```

每帧数据流：

```text
_read 数据：RiverModel（控制点→中心线→场/流场/倒影/河床）
_process(delta)：
  sim_time += delta（未暂停）
  mode==7: WaveSim.advance(delta, 波速)；雨时 wave_sim.rain
  mode==8: ShallowSim.advance(delta)（2 子步/60fps）
  rain_intensity()>0: ripple.rain(delta) ；ripple.step(delta)
  auto_tour: 每 2.4s 切下一模式
  push u_time / u_rain → 8 个水面 shader + 雨 shader
  rebuild 延迟：河道编辑拖拽时只重采样中心线，松手后 rebuild_all()
```

运行时纹理（全部程序化生成，固定种子）：

| 纹理 | 尺寸 | 通道 | 生成 |
| --- | --- | --- | --- |
| `field_tex` | 256×144 RGBA8 | R=水深(0..1) / G=岸线覆盖 AA / B=沿河 t / A=横跨比 | `RiverModel.build_field` |
| `flow_tex` | 256×144 RGBA8 | RG=流向×0.5+0.5 / B=速度 / A=水花/尾流 | `RiverModel.build_flow` |
| `refl_tex` | 256×144 RGBA8 | RGB=镜像对岸颜色 / A=权重 | `RiverModel.build_reflection` |
| `ground_tex` | 640×360 RGBA8 | 草地+湿岸+河床沙/卵石（深水偏青） | `RiverModel.build_ground` |
| `noise_tex` | 128×128 RGBA8 | R/G 两组 FBM / B 横向拉长波纹 / A 高频碎光 | `CreekTexLib.make_noise_tex` |
| `sheet_tex` | 256×256 RGBA8 | 4×4 帧 × 64×64（16 帧可平铺序列帧） | `CreekTexLib.make_sheet_tex` |
| `ring_img` | 64×64 | 双环涟漪 alpha 形状 | `CreekTexLib.make_ring_image` |
| `u_height` | 128×72（可调）RGBA8 | R=0.5+0.5·h | `WaveSim._sync_tex`（每帧） |
| `u_sw` | 96×54（可调）RGBA8 | R=h/1.5 / G=0.5+η·0.5 / B=0.5+u/24 / A=0.5+v/24 | `ShallowSim._sync_tex`（每帧） |

---

## 2. 河道模型（`scripts/river_model.gd`）

- **中心线**：7 个控制点（`(0,350) (210,296) (430,372) (660,436) (860,356) (1080,312) (1280,352)`）Catmull-Rom 采样 `SAMPLE_N=160` 段 → 161 个采样点；每点带半宽（86–106 px，× `width_scale` 0.5–1.6）。弧长 `center_len ≈ 1338.5 px`。
- **场纹理 256×144（5px/texel）**：每条采样点按 `w+16 px` 半径“盖章”取最近，再用相邻两段做点到线段精修：`depth = clamp((w−d)/w)`、`cov = clamp((w−d)/2+0.5)`（2px 抗锯齿边）、`g_edge = w−d`（正内负外，给河床湿岸带用）。
- **河床美术 640×360**：全屏逐像素（GDScript，~0.2 s 启动）：
  - 草地：2 层低频 sin + 颗粒 hash（低对比，避免条纹）；湿岸/泥带按 `g_edge ∈ [−13,0]` 混合；水线 `> −2.5px` 压暗。
  - 河床：沙色 + 随 `depth` 偏青绿；24px 网格 hash 卵石（半径 2.2–5.8，左上高光/暗边）；浅滩压暗。
- **离线倒影（256×144）**：对每个河内 texel：沿「中心线→当前点」方向取 `pos + dir·(2·d_bank + 9)` 处的河床颜色（即镜像到对岸），乘冷绿 tint `(0.82,0.98,0.80)`；`alpha = (1 − smoothstep(0.04,0.55,depth))·0.88`（贴岸强、河心 0）。对应 GT-R04/GT-R07 的「离线镜像图 + mask 裁切」思路。
- **流场（256×144）**：基准 = 中心线切线；近岸减速 `0.46+0.54·smoothstep(0,0.36,depth)`；每块石头（5 块，r=16–27）：
  - 石内：速度×0.05、水花=1；石外偏转 `flow += dir·(r²/max(d²,r²))·1.5`；
  - 水花环 `d<1.45r`；下游尾流（沿切线 4.6r、半宽 1.7r）：速度×(1−0.62·wf)、水花 0.7·wf。
  - 编码 RG 方向×0.5+0.5 / B 速度 / A 水花。
- **曲线网格（模式 4）**：`161 × 5 = 805` 顶点（4 列横跨），`160×4×2=1280` 三角形；UV：`u=j/4`（横跨），`v = t·center_len/64`（沿河弧长）；`u_v_step = 8·(center_len/64)/160 ≈ 1.04` 用于网格线行距。
- **编辑**：`set_river_point(i,pos)`（端点 x 固定 0/1280；中间 x 夹在邻居 ±110px；y 夹 96–624）；`set_width_scale(v)` 夹 0.5–1.6；拖拽中只 `sample_curve()` 预览，松手/下一帧 `_apply_rebuild_now()` → `rebuild_all()` + 重建 ribbon mesh + 重初始化两套模拟器 + 更新 `river_revision`。冒烟实测一次改道 `river_revision` +1、`center_len` 变化 >1px、`s_w` 随 1.25 倍率增大。

---

## 3. 8 种做法（shader / 参数 / 成本 / 与视频差异）

> 所有 shader 均为 `shader_type canvas_item; render_mode unshaded, blend_mix;`，时间由 GDScript 注入 `u_time`（暂停即冻结，不用 `TIME`）。`u_world=(1280,720)`。公共参数：`u_scale`(0.4–2.5, 默认 1)、`u_speed`(0.2–3.0, 默认 1)、`u_strength`(0–2)、`u_opacity`(0.3–1.0)。裁剪统一用 `texture(u_field,UV).g`（<0.01 discard）。

| # | 名称 | shader | 核心公式/关键参数 | 采样/dc | 与视频差异 |
| --- | --- | --- | --- | --- | --- |
| 1 | 序列帧平铺 | `mode1_sheet` | `frame = mod(floor(t·10·speed + hash(cell)·16),16)`；4×4 图集；tile = `64·scale` px；每砖相位错开 | 2 采样 / 1 dc | 图集是自绘的可平铺正弦叠加 16 帧（原片 4×4 16 帧、10 fps 一致） |
| 2 | UV 滚动 | `mode2_scroll` | `uv = p/(128·scale) + dir(flow_dir°)·t·0.22·speed`；第二层 ×1.7 速度 0.36；阈值高光 | 4 采样 / 1 dc | 同样 screen-space 方向固定（不跟弯道）；流向滑条可调 0–360° |
| 3 | 多层噪声 | `mode3_noise` | 3 层：190/105/48 px 尺度，0.045/0.085/0.16 速度，中波方向转 60°；`h=0.52R+0.31G+0.17B`；阈值高光 + 细碎波 | 3 采样 / 1 dc | 尺度/方向/速度参数化；无逐层独立强度（统一 `strength`） |
| 4 | 曲线网格 | `mode4_ribbon` | UV.x 横跨 / UV.y 沿河弧长（/64px）；噪声 `(u·2.2s, v/s) − (0, t·0.20·speed)` 与 `(u·4.6s, v·2.3/s) − (0.11, t·0.34·speed)`；贴边白沫 `edge>0.84`；网格线 `u_grid` | 2 采样 / 1 dc / 805 顶点 | 网格随编辑实时重建；增加「网格线」教学开关 |
| 5 | 流场绕流 | `mode5_flow` | 双相位：`T=2.4/speed`，`ph=fract(t/T)`，`wA=1−|2ph−1|`，偏移 `fdir·ph·fspeed·1.15`（B 相位 +0.5）；噪声 150px；水花 `foam_zone` 0.45–0.92；`u_show_flow` 画 46px 格流场箭头 | 4 采样 / 1 dc（+流场图） | 流场由模型运行时烘焙（石+尾流）；有箭头教学开关 |
| 6 | 综合渲染 | `mode6_composite` | 波面梯度：110px R 通道 + 52px B 通道差分（×0.65/0.95）；①折射 `UV+wgrad·0.13·strength·u_refr` ②水深 3 段色阶（混比 0.86）③焦散 Voronoi 56/23px 窗口 `depth 0.03–0.92` ④倒影 `UV+wgrad·0.07`·alpha·0.55 ⑤波光 17/29px 噪声阈值 0.74–0.90 | ≈10 采样 / 1 dc；5 个 `u_refr/u_depth_tint/u_refl/u_caustics/u_sparkle` 开关 | 五层独立开关（可做 A/B）；焦散只做 2 层（视频 2 组光斑）；倒影为离线镜像图 |
| 7 | 高度场波纹 | `mode7_height` | WaveSim 128×72：`next=(2h−prev+k·lap)·0.9972`，`k=0.11·speed`(0.015–0.36)，固定 60Hz；点击注入 `radius=52px, amp=1.0` 高斯；雨滴 `16/s·强度` 小波；shader 5 次高度采样求梯度：折射 0.16、倒影 0.22、波峰 +0.24、地形阴影 ×2.2、高光 0.45 | 5 高度 + 河床 + 倒影 + 噪声 ≈8 采样 / 1 dc | 双波源干涉与雨滴注入有 smoke 数值断言；带 3 档分辨率 |
| 8 | 浅水模拟与闸门 | `mode8_shallow` | ShallowSim 96×54：120Hz×2 子步；`u−=dt·g·∂η/∂x`（g=3600, 阻力 1.1, Vmax 12），`h−=dt·∇·(h·u)` 迎风；左列定水头 u=12 入流，右列零梯度；闸门列（`gate_x=892`→col 66）面通量置 0；着色：深度 3 段色阶 + η 梯度明暗 + 速度条纹/白沫 + 可选箭头；HUD 显示上下游水位 | 5 浅水采样 + 噪声 / 1 dc | 固定岸线不漫滩；闸门只做整列开关；水位以 cm 示意显示 |

---

## 4. 交互与 UI（`scripts/main.gd`, `hud.gd`, `ripple_field.gd`, `edit_overlay.gd`）

| 操作 | 键/入口 | 行为 |
| --- | --- | --- |
| 切换做法 | `1`–`8` / 左侧 8 按钮 | `set_mode(i)`；只显示对应水面节点；HUD 卡片更新 名称/原理/成本/适用；`mode` 回绕 |
| 分层开关 | 右侧 5 按钮 折射/倒影/焦散/波光/雨 | 写 `toggles` → `u_refr/u_refl/u_caustics/u_sparkle`（模式 6/7）与雨层；模式 4/5/8 额外显示「网格线」「流场箭头」；`toggle_layer` 可编程翻转 |
| 参数 | 6 滑条 波速/尺度/强度/流向°/透明度/雨量 | `set_param` 夹到范围（流向 0–360 回绕）；写入全部 8 个 shader 的对应 uniform |
| 下雨 | `Q` / 「雨」开关 + 雨量滑条 | `rain_intensity = params.rain if toggles.rain else 0`；雨丝全屏 shader + 涟漪 16/s·强度（池 64）+ 模式 7 高度场雨滴 |
| 点水涟漪 | 左键点击水面 | 双环涟漪池 `RippleField.spawn(pos,66,1.4,0.85)`；模式 7 同时 `wave_sim.inject(pos,52,1.0)`；点陆地只计 `click_count` 不生成 |
| 闸门 | `G` / 「闸门」按钮 | `set_gate(bool)` 同步 `ShallowSim.gate_closed` 与 `CreekRiverArt.gate_closed`；闸门关闭 → 上游涨、下游落 |
| 暂停/继续 | `Space` | 冻结 `sim_time`、模拟步进、涟漪/雨与所有 shader 动画（UI 仍可操作） |
| 自动巡演 | `T` | 每 2.4 s `set_mode(mode+1)`；`_process` 推进，`toggle_auto_tour` 可停 |
| 选型表 | `V` / 「选型表」 | 全屏浮层：8 行 × [做法/核心原理/成本/适用场景] + 09:35 口诀 |
| 河道编辑 | `E` | 控制点 7 个（白）+ 宽度手柄 2 个（青）；拖动改道/改宽；HUD 顶部提示；退出编辑提交重建 |
| 重置 / 隐藏 UI | `R` / `H` | `reset_all` 恢复参数/开关/闸门/模拟/河道/时间/模式；H 隐藏全部 UI |
| 模拟分辨率 | 模式 7/8 面板按钮 | 循环 低/中/高（波场 96×54/128×72/160×90；浅水 80×45/96×54/128×72） |

**涟漪池**：64 实例 `MultiMeshInstance2D`（`TRANSFORM_2D` + `use_colors`），`ripple.gdshader` 用 UV 画双环（外 0.76–0.97、内 0.42–0.60），实例色 alpha 控制生命周期；`grow=1−(1−t)^2.2`；生命周期 1.0–1.7s。
**雨丝**：全屏 1 dc，3 层 78/112/146px 列宽斜向雨丝（`x + y·0.24`），每列 hash 速度 520–820 px/s、随机相位，`u_rain` 阈值决定列开关。
**河道编辑重建**：`_apply_rebuild_now()` → `model.rebuild_all()`（场/河床/倒影/流场）+ 新 ribbon mesh + `wave_sim.setup()` + `shallow_sim.setup()`（保留 gate 状态）+ 纹理重绑 + 更新水点 + 重绘美术/叠加层。

---

## 5. 模拟器细节

### 5.1 WaveSim（`scripts/wave_sim.gd`）
- 数组：`cur/prev/nxt`（PackedFloat32Array，gw×gh），只遍历 `inner_cells`（河道内且非边界）；河道外恒 0 → 河岸为 Dirichlet 反射边界。
- 更新：`lap = hL+hR+hU+hD−4h`；`nxt = (2·cur − prev + k·lap)·0.9972`；`k = clamp(0.11·speed, 0.015, 0.36)`（speed=1 时波速 ≈ 0.33 格/帧 ≈ 200 px/s（10px 格））。
- 注入：`inject(pos, radius, amp)` 高斯 `A·exp(−d²/2σ²)`，σ=radius/2；同时加 `cur` 与 `prev`（初始位移→产生向外双波前）。`click_at` 用 radius 52/amp 1.0；雨滴 radius 18/amp 0.22–0.44，16 次/秒·强度（每帧 ≤3）。
- 输出：R=clamp(0.5+0.5h)；复用 `_bytes` + `_img.set_data` + `tex.update`。
- smoke 数值：`inject` 24 步 max|h|=0.23；单源 vs 双源中点高度差 >0.005（干涉）；200 步后 max<0.5。

### 5.2 ShallowSim（`scripts/shallow_sim.gd`）
- 网格：96×54（cell 13.33×13.33 px）。河道格判定 `depth_at>0.035`；`bed=−0.9·depth01`，初始 `h=0.9·depth01`（η=h+bed=0）。
- 每子步（dt=1/120，60fps 时 2 子步）：
  1. 加速度（仅 `inner_cells`）：`η_c=h+b`；邻居为陆地时用自身 η（零梯度壁面）；`u=(u−dt·g·Δη/2)/(1+dt·1.1)`，clamp ±12；
  2. 闸门关闭：`gate_cells` 的 u=0，`gate_faces_x`（x=gate_col 的面）通量=0；
  3. 迎风面通量：`uf=0.5(u_i+u_j)`，`F=uf·h_upwind`（x/y 两方向，`flux_cells`）；
  4. 水深更新（`inner_cells`）：`h−=dt·((Fx_i−Fx_{i−1})+(Fy_i−Fy_{i−w}))`，≥0；
  5. 边界：左列 `inlet_cells` 重置 `h=init_h, u=12`；右列 `outlet_cells` `h=h_{i−1}, u=max(u_{i−1},0)`。
- 性能：`inner_cells / flux_cells / inlet / outlet / gate_cells` 列表化；不扫全屏、不逐格判 mask、不复位陆地；`_bytes`+`_img.set_data` 复用。
- 数值（smoke，默认 96×54）：开闸 120 步：出口通量 >1、平均流速 >0.5（实测约 5.5 格/秒），η≈+0.003/−0.048；关闸 300 步：上游 +0.047、下游 −0.265（差 0.31）；再开闸 120 步：上游回落 0.011、下游回升 −0.096、平均流速 8.2（涌浪）。
- HUD 显示：`hud.set_levels(up_eta*100, down_eta*100, gate_closed, mode==7)`：如「上游水位 +5.0 cm / 下游水位 −15.8 cm / 闸门：关闭」。

---

## 6. 性能（`docs/perf.json`）

口径：Godot 4.6 GL Compatibility · Intel HD Graphics 6000（Intel Inc.）· SubViewport 1280×720 · vsync off · Engine.max_fps=0 · HUD 开启 · 预热 75 帧 + 采样 300 帧 · loadavg `{ 4.71 4.82 5.11 }`（同机其他 worker 并行，数值有波动）。**通过线 30 FPS**。

| 场景 | 平均 FPS | 平均 ms | P95 ms | P99 ms | draw calls | primitives |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 序列帧平铺 | 228.7 | 4.37 | 7.18 | 8.26 | 88 | 14,496 |
| 2 UV 滚动 | 225.7 | 4.43 | 7.26 | 7.70 | 88 | 14,484 |
| 3 多层噪声 | 198.6 | 5.04 | 8.07 | 15.86 | 92 | 14,480 |
| 4 曲线网格 | 203.7 | 4.91 | 7.86 | 8.66 | 108 | 16,120 |
| 5 流场绕流 | 195.5 | 5.12 | 8.32 | 9.14 | 118 | 14,852 |
| 6 综合渲染 | 187.0 | 5.35 | 8.69 | 9.93 | 121 | 14,516 |
| 7 高度场波纹（128×72） | 183.3 | 5.46 | 8.37 | 9.19 | 130 | 14,920 |
| 8 浅水 + 闸门（96×54） | 91.5 | 10.93 | 15.60 | 17.20 | 146 | 15,638 |
| 6 + 雨（雨量 1.0） | 180.3 | 5.55 | 8.01 | 10.01 | 122 | 14,518 |
| 8 高分辨率（128×72，可选） | 47.5 | 21.05 | 34.14 | 36.82 | 137 | 15,640 |

- 全部 8 种默认模式 + 综合雨 ≥30 FPS；P95 全部 ≤15.6 ms（30fps 线 33.3 ms）。多轮采样有波动（并发高时 mode8 92.7–98.9 FPS、mode7 94.8–183.3 FPS）。
- 世界层 3 dc（Ground + 1 水面 + RiverArt 单 mesh）；其余 ~85–139 dc 是 HUD 的 Control 节点（与 GT-R07 的 81 dc 同量级）。曲线网格模式多 1 个 mesh 节点；闪烁/降雨层各 1 dc。
- 可选高分辨率 128×72 档（`set_sim_res(2)`）本轮 47.5 FPS（P95 34.14 ms，并发高时曾测得 27.7 / 34.3 FPS），仅作强机选项、不计通过线；默认 96×54 档 91.5 FPS。
- 优化前后（同机、同脚本）：
  - 浅水模式 24.7 FPS（40.5 ms）→ **91.5–98.9 FPS（10.1–10.9 ms）**：把三遍全网格循环改为「河道格列表」遍历（`inner_cells`/`flux_cells`）+ 去掉陆地清零 + `_bytes`/`img.set_data` 复用；单子步探针 7.4→4.3 ms、`_sync_tex` 3.2→1.9 ms。
  - 高度场模式 59.9 FPS → **183.3 FPS**（另一轮并发下 94.8 FPS）：`_step` 只遍历 `inner_cells`（2.66→1.10 ms）、`_sync_tex` 只写 R 通道并复用缓冲（8.36→0.94 ms）。
  - 美术 `_draw()` 逐命令绘制 839 dc → 合并单 `ArrayMesh` 1 dc（世界层 dc 840→3）。
- 截图里的 FPS 是瞬时读数，不作为性能依据。

---

## 7. 复用 / 新做（`tech_refs` / `asset_ids`）

- **复用（思路/参数，代码全部重写，原创）**：
  - `GT-R01`（2D 多水体共用 1 个水面 shader）：全屏 ColorRect + 场纹理裁切 + `source` 思路；**2 层 Voronoi 焦散**（56/23 px 尺度、边距阈值）直接沿用其技法；水深→色阶/透底混合思路。
  - `GT-R04`（2D 雨/积水）：**离线镜像倒影图 + mask 裁切**、**固定池 MultiMesh 双环涟漪（1 dc）**、雨丝/雨滴节奏（本作雨丝改为 1 个全屏 shader）。
  - `GT-R07`（2D 法线受光 + 单相机图集倒影）：**单相机离线倒影**、**时间由 GDScript 注入 `u_time`**（暂停即冻结）的思路。
  - `godot-water-shader/docs/TECH.md`：数据纹理（场纹理多通道、固定种子可复现）与 smoke 数值断言的组织方式。
- **新做**：8 模式同河同机位对比框架与模式注册表；曲线三角带网格与沿河 UV（含编辑重建）；流场图生成（绕石偏转+尾流+水花）；WaveSim 高度场（干涉、点击/雨注入、3 档分辨率）；ShallowSim 浅水方程（定水头/零梯度/闸门/水位读数/3 档分辨率）；河道控制点+宽度手柄编辑（自写，未复制插件）；原创程序化河床/前景单 mesh 美术；完整中文 HUD/选型表/自动巡演/`--autoplay`。
- `asset_ids = []`（无 game-assets 共享资产，全部程序化原创）；无第三方运行库/字体文件（系统字体 `SystemFont` 回退）。
- `active skills`：`godot-shaders`（shader 语法/编译检查）、`shader-programming`（效果数学/UBO 思路）、`godot-gdscript`（类型/协程/API 坑）、`performance-optimization`（帧时间口径/优化前后对比）、`godot-gdscript-headless-testing`（SceneTree runner/exit code）。

---

## 8. 复现命令

```bash
cd godot-creek-water-lab
godot --headless --path . --editor --quit                          # 首次导入
godot --headless --path . --quit-after 600                         # 启动回归（0 ERROR）
godot --headless --path . -s tools/smoke_creek_water.gd            # 238 checks
godot --path . --resolution 1280x720 -s tools/perf_creek_water.gd  # perf → docs/perf.json
godot --path . --resolution 1280x720 --fixed-fps 60 -s tools/screenshot_creek_water.gd  # 12 张截图
godot --path . --resolution 1280x720 -- --autoplay                 # 14.5 s 巡演（真实 GPU）
godot --path . --resolution 1280x720 --fixed-fps 30 --write-movie /tmp/creek_water.avi --quit-after 470 -- --autoplay
bash tools/build_media.sh /tmp/creek_water.avi                     # AVI → MP4 + GIF
bash tools/verify.sh                                               # 一键回归
```

---

## 9. 已知限制 / 风险

1. **离线倒影是静态镜像图**：河道/河岸颜色变化才会更新（随编辑重建），没有真实反射/SSR（GL Compatibility 兼容取舍）。
2. **倒影画的是「镜像对岸颜色」**：非屏幕空间反射，水面不反射天空/石头本体。
3. **浅水模拟是简化方程**：略去非线性平流项；固定岸线不漫滩；左端定水头入流为示意；默认 96×54 分辨率（高分辨率 128×72 在 Intel HD 6000 上 <30 fps）。
4. **曲线网格极窄弯**：宽度大于曲率半径时三角带会自交（控制点间距下限 110px 部分缓解）。
5. **河道编辑未做加点/删点/预设/配色**（视频插件有；非本任务验收要求）。
6. **模式 1–3 用 screen-space 遮罩**：不做绕流（教学对比目的）；模式 4 的网格在石头下仍连续（与视频「遮挡不改变流向」一致）。
7. **字体**：用 `SystemFont`（PingFang SC 等）回退，换到无中文字体的机器会缺字（本仓库不带字体文件）。
8. **截图里的 FPS 为瞬时读数**；性能以 `docs/perf.json` 独立 probe 为准。
9. **参考视频为 360p 匿名流**（1080P 被限速）；个别小字辨读可能有误差，已在 [参考拆解](参考拆解.md) §7 标注。
10. 插件仓库无 license：本实现只依据视频中可见的 UI/交互做原创，未读取其源码。
