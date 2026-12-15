# TECH · 同一条河 · 8 种 2D 水面做法

- 引擎/版本：Godot **4.6 stable** · **GL Compatibility** · 1280×720 · 2D CanvasItem
- 项目：`godot-creek-water-lab/`（原创程序化，无外部资产/字体/音频文件，无第三方运行库）
- 参考：B 站 **BV16zCRzjEaP**（左右互搏猫，10:01）→ 只做机制与视觉语言研究；插件的 GitHub 仓库无 license，**未复制代码/资产**（详见 [复刻来源与效果对照](复刻来源与效果对照.md) 与 [CREDITS](../CREDITS.md)）
- 轮次：**T-20261215-008** 初版 → **T-20261215-011** 按独立美术复评 brief（`docs/art-review/T-20261215-010-brief.md`）做第二轮视觉整改
- 验收口径（本轮）：headless 600 帧 0 ERROR；`CREEK_WATER_SMOKE_OK checks=271 failures=0`（238→271，新增 33 条）；真实 GPU 17 张 1280×720 截图（12 + 4 张无 HUD hero + 1 张速度热图）；14.5 s MP4 + GIF；Intel HD Graphics 6000 上 8 种默认模式 ≥30 fps（实测 57.1–227.3 fps，P95 7.61–25.11 ms）；`docs/art-review/T-20261215-011-metrics.json`

---

## 1. 架构总览

```text
Main (Control, scripts/main.gd)
├─ Ground          TextureRect 640×360 河床/岸景美术（拉伸到 1280×720，1 dc）
├─ Mode1..Mode8    一次只显示 1 个（7 个全屏 ColorRect + 1 个 MeshInstance2D 曲线网格，各 1 dc）
│    shaders/mode1_sheet … mode8_shallow（+ common.gdshaderinc 统一水色 ramp）
├─ Ripples         MultiMeshInstance2D（64 实例双环涟漪，1 dc）
├─ RiverArt        Node2D：单 ArrayMesh（顶点色）→ draw_mesh 1 dc（11 石/白沫环/灌木/蕨/芦苇/睡莲/花/木栈桥/树冠/闸门）
├─ Rain            ColorRect（全屏 3 层雨丝，1 dc；仅雨强>0 显示）
├─ Post            ColorRect（后处理：暗角 + 左上暖 / 右下冷调，1 dc；P2-1）
├─ EditOverlay     Control：河道控制点/宽度手柄/中心线（仅编辑模式）
└─ HUD (CanvasLayer)：CreekHud — 左上标题卡 / 右上折叠标题条 / 底部 1280×42 章节条 / 提示条 /
                     展开面板（8 开关 + 6 滑条 + 6 动作 + 分辨率）/ 水位面板 / 选型表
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
| `refl_tex` | 256×144 RGBA8 | RGB=镜像对岸颜色 / A=权重（近岸强、0.03→0.68 深度衰减） | `RiverModel.build_reflection` |
| `ground_tex` | 640×360 RGBA8 | 苔绿地表+光斑+暖落叶层（CPU 盖章）+ 湿沙三段渐变 + 岸石/水线 + 青蓝河床卵石 | `RiverModel.build_ground` |
| `noise_tex` | 128×128 RGBA8 | R/G 两组 FBM / B 横向拉长波纹 / A 高频碎光 | `CreekTexLib.make_noise_tex` |
| `sheet_tex` | **512×512** RGBA8 | 4×4 帧 × **128×128**（斜向白浪脊 8–12 条，帧间推进 ≈10px） | `CreekTexLib.make_sheet_tex`（本轮重画） |
| `ring_img` | 64×64 | 双环涟漪 alpha 形状 | `CreekTexLib.make_ring_image` |
| `u_height` | 128×72（可调）RGBA8 | R=0.5+0.5·h（石头格 = 0 Dirichlet） | `WaveSim._sync_tex`（每帧） |
| `u_sw` | 96×54（可调）RGBA8 | R=h/1.5 / G=0.5+η·0.5 / B=0.5+u/24 / A=0.5+v/24 | `ShallowSim._sync_tex`（每帧） |

---

## 2. 河道模型（`scripts/river_model.gd`）

- **中心线（第二轮 P0-3）**：7 个控制点 `(0,352) (210,282) (430,384) (660,452) (860,340) (1080,292) (1280,348)`（y 振幅加大）；每点半宽 **128–150 px**（原 86–106，×1.45）× `width_scale` 0.5–1.6。Catmull-Rom 采样 `SAMPLE_N=160` 段 → 161 点，弧长 `center_len ≈ 1376.0 px`；河道带占画面 ≈ 41%。
- **场纹理 256×144（5px/texel）**：同前（最近采样点 + 相邻两段精修），`depth = clamp((w−d)/w)`、`cov = clamp((w−d)/2+0.5)`、`g_edge = w−d`。
- **11 块石头（P0-1）**：`rocks` 每项 `{pos, r, kind}`：
  - 主石 3 块 r 48–60：`(350,330,56) (700,470,60) (1010,330,48)`
  - 次石 4 块 r 24–30：`(170,300,26) (520,420,30) (790,330,28) (1160,320,24)`
  - 岸石 4 块 r 22–30：`(250,152,26) (400,512,30) (760,276,22) (1100,414,26)`（中心水深 0.05–0.22，水线穿过石体）
  - 总遮盖面积 ≈ 5.0% 画面（P0-1 要求 ≥5 块水内石头 + 白沫环）。
- **河床/岸景美术 640×360（加权 2× 拉伸；CPU 逐像素 + 盖章，~0.35 s）**：
  - 岸线扰动：2 层低频 sin 噪声 `edge_n = edge + sn1·2.5 + sn2·1.4`（±4px），打破光滑椭圆。
  - 河床（`edge_n > 0`）：浅水青蓝 `(0.44,0.59,0.64)` → 深水 `(0.18,0.33,0.39)`；第二遍盖章卵石（24px 网格 hash，r 3–7px，浅水青调 + 左上高光/右下暗边）。
  - 陆地：阴地苔绿 `#2d4429–#3a5530`（+ 噪声 ±0.10）+ 5 个软光斑 `≈(0.75,0.80,0.44)` + 橄榄苔/干草片（压 green_share）+ 深土/树影 + 暖落叶层 + 金黄色落叶漂积（靠岸更密）；岸后 60–120px AO ×0.84。
  - 岸带：**湿沙 17±3.5px 三段渐变** `(0.82,0.745,0.59) → (0.54,0.455,0.32) → (0.345,0.30,0.23)` + hash 颗粒；沙/草接触暗线 ~1.5px。
  - 第二遍盖章：岸边卵石（水线外 0–24px，r 2–5.5，三色，≈11 颗/100px 岸线）；**断续白水线**（60–140px 段 + 20–60px 断口，宽 2.2–3.2px，`(0.945,0.975,0.965)` α0.82）；暖色落叶 ~130 片（3–6px，4 色）；草丛短线 55 簇。
- **离线倒影 256×144**：镜像对岸颜色 `(r·0.94+0.05, g·1.0+0.05, b·0.88+0.04)`；`alpha = (1−smoothstep(0.03,0.68,depth))×0.86`（第二轮扩到 0.68 深度 + 提亮，屏幕可见）。
- **流场 256×144**：同前（基准切线 + 近岸减速 + 每块石头绕流/尾流/水花）；11 块石头都参与（岸石只影响其水深部分）。
- **曲线网格（模式 4，P2-2）**：`161 × 9 = 1449` 顶点（横段 8），`160×8×2=2560` 三角形；UV `u=j/8`、`v=t·center_len/64`；`u_across_seg=8.0`、`u_v_step = 8·(center_len/64)/160 ≈ 1.08`。
- **编辑**：同前（端点 x 固定 0/1280；中间 x 夹在邻居 ±110px；y 96–624；宽度 0.5–1.6；松手重建全部数据/网格/两套模拟）。

---

## 3. 8 种做法（shader / 参数 / 成本 / 与视频差异）

> 所有 shader 均为 `shader_type canvas_item; render_mode unshaded, blend_mix;`，时间由 GDScript 注入 `u_time`（暂停即冻结）。`u_world=(1280,720)`。公共参数：`u_scale`(0.4–2.5, 默认 1)、`u_speed`(0.2–3.0, 默认 1)、`u_strength`(0–2)、`u_opacity`(0.3–1.0)。裁剪统一用 `texture(u_field,UV).g`（<0.01 discard）。
> **第二轮统一水色**（`common.gdshaderinc`）：`CW_SHALLOW (0.545,0.74,0.76)`、`CW_MID (0.30,0.545,0.635)`、`CW_DEEP (0.265,0.45,0.50)`；`cw_water_ramp(depth)` 用 `smoothstep(0.04,0.84)` 分段；各模式按参考帧有 ≤30% 的小幅偏色/提亮调整（注明在行内）。

| # | 名称 | shader | 核心公式/关键参数（第二轮） | 采样/dc | 与视频差异 |
| --- | --- | --- | --- | --- | --- |
| 1 | 序列帧平铺 | `mode1_sheet` | 4×4 图集 **128px/帧（512×512）**、斜向白浪脊 + 蓝青底 `#4d8ea8→#2e6c86`，帧间推进 10px；`tile=120·scale`；每砖 hash 相位 + 翻转变体；`col = mix(sheet, ramp, 0.30)` + 高光白化 `smoothstep(0.72,0.82,luma)·0.88` + 轻度去饱和 ×0.93 | 2 采样 / 1 dc | 图集仍为程序化原创（非手绘）；白/高光 1.17% |
| 2 | UV 滚动 | `mode2_scroll` | **`uv1 = p − dir·t·0.47·speed`**（采样左移→画面向右流，实测 **60 px/s**）；`uv2 = p·1.7 − dir·t·0.65·speed`；`col *= 0.80+0.40·wav` + 白浪脊 `mix(…, smoothstep(0.605,0.625,wav)·0.98)`；统一 ramp | 4 采样 / 1 dc | 流向滑条 0–360° 可调 |
| 3 | 多层噪声 | `mode3_noise` | 尺度 190/105/56 px；速度 **0.14/0.25/0.40**；`h = 0.58R + 0.32G + 0.10B`；`col *= 0.66+0.68·h`；白浪脊 hl + 中层 hl2（0.50/0.28）+ 细碎 0.05；中浅水向 `(0.49,0.73,0.68)` 混 46%（对齐 t140 绿青） | 3 采样 / 1 dc | 无逐层独立强度 |
| 4 | 曲线网格 | `mode4_ribbon` | **横段 8（161×9=1449 顶点）**；沿河速度 **0.36/0.58**（≈18 px/s 实测）；白浪脊 + 贴边白沫 + 网格线 `u_grid`（`u_across_seg=8`） | 2 采样 / 1 dc | 网格随编辑实时重建 |
| 5 | 流场绕流 | `mode5_flow` | 双相位 `T=1.6/speed`，`puv = p/(130·scale)`（≈2.2×速）；统一 ramp；白浪脊 0.98；水花泡沫 0.82；**`u_show_flow=1` 箭头 / `=2` 速度热图**（蓝慢→绿→橙→红，40px 网格；P2-2） | 4 采样 / 1 dc | 热图为新增教学视图 |
| 6 | 综合渲染 | `mode6_composite` | 五层：①折射 `wgrad·0.13` ②统一 ramp `mixk = mix(0.60,0.90,smoothstep(0.02,0.50,depth))` + 浅水提亮 `+(0.065,0.085,0.08)·(1−smoothstep(0.08,0.42))` + 河床×1.02 ③焦散：域扭曲 22px + Voronoi **74/33px**、阈值 0.20/0.22、权重 0.45/0.25、成片遮罩 `smoothstep(0.36,0.66,noiseB)`、窗口 `smoothstep(0.05,0.20)·(1−smoothstep(0.42,0.68))`、总强度 0.50 ④倒影 `rf.a·0.58·smoothstep(0.05,0.20,depth)` ⑤波光：**拉长划痕** `vec2(p.x/46,p.y/13)` `.b` 阈值 0.86–0.96 × 波峰 ×0.38；新增加 **泡沫层**（`u_flow.a` ⊗ 64px 噪声，0.80）与 **岸线泡沫**（depth<0.07，碎断，0.62，色 `(0.84,0.95,0.95)`）；删除岸缘压暗 | ≈12 采样 / 1 dc；5 开关 `u_refr/u_depth_tint/u_refl/u_caustics/u_sparkle` | 倒影仍为离线镜像图；焦散 2 层 |
| 7 | 高度场波纹 | `mode7_height` | WaveSim 128×72（**石头格 mask=0 → Dirichlet 挡波/绕射**，雨滴不落石内）；统一 ramp + 绿青调和 `mix(wcol,(0.46,0.71,0.69), 0.46·(1−smoothstep(0.40,0.78,depth)))` + 浅水提亮；`mixk = mix(0.60,0.90,…)`；波峰 +0.16×0.16、波谷 ×0.20、地形 ×2.2；静态水面叠 0.16 焦散（域扭曲 72px）+ 0.10 流动亮纹（受 `u_sparkle`）；末段轻度饱和 ×1.10；折射 0.16 / 倒影 0.22 | 5 高度 + 河床 + 倒影 + 噪声 ≈8 采样 / 1 dc | 石头挡波是 Dirichlet 近似 |
| 8 | 浅水模拟与闸门 | `mode8_shallow` | ShallowSim 96×54（同为 120Hz×2 子步、g=3600、drag=1.1、INFLOW=12）；**08 专属浅青绿 ramp** `(0.53,0.795,0.725)/(0.385,0.645,0.605)/(0.262,0.505,0.522)`；深度 = `mix(fld.r, smooth_sim·1.5, 0.40)`（5+4 点模糊，压 96×54 网格阶梯）；eta 明暗 ×0.15（±2 texel 差分）；顺流推进水纹 0.015；去掉 `if sim_depth<0.004 discard`（用 cov 裁边）与白色虚线岸缘 | 5 浅水 + 噪声 / 1 dc | 固定岸线不漫滩；闸门整列开关 |

**第二轮美术（`river_art.gd`，单 ArrayMesh）**
- **石头**：3 环 ×12 段多面体受光（外环 0.97r×0.84r，中层 0.46–0.62r 偏左上，顶面 0.26–0.36r）；5 阶色板 `#b8a78c / #9a8a72 / #6d6555 / #3c3b39 / #262b2d`（按朝外法向·左上 315° 主光取阶）；描边 1.25px `(0.13,0.16,0.17,0.55)`；苔藓 3–5 块（`#5f742c/#7f913a` + `#b6c059` 亮斑）；暖叶 6–10 点；接触影 r×1.08/0.50 α0.34。
- **石基白沫环 + 尾迹**（常驻所有模式）：沿石水线 `r+1.6 .. +thick(4.4–6.8px)`，44 段 2 层噪声断开（keep≈0.6），`#e8f5f0` α0.82（只画在水内）；下游 `tan·0.55r–1.75r` 碎沫 12–20 条 α0.5–0.75。验收：9 块水内石头环带白像素覆盖 16.3–30.0%（8 块在 15–45% 内）。
- **植被**：灌木 34 丛（3 档半径 36–64/22–34/10–16；32% 为秋色橙/红/金）；蕨 12 丛；芦苇 13 簇（30–62px 高）；睡莲 8；花 12 簇；**原创木栈桥**（南岸 x≈560，5 板 + 2 桩）；**树冠剪影** 4 角（右上/左下为主，深绿 `#2c4527` + 橙/红/金黄叶团，覆盖 ≈9–13% 画面）。
- **地表**：见 §2（湿沙 + 岸石 + 断水线 + 暖叶 + 光斑 + 落叶漂积）。

**后处理（`shaders/post.gdshader`，1 dc）**：`rad = length((p−center)/(half)) / √2`；暗角 `a = smoothstep(0.42,1.05,rad)·0.18`（→ 四角线性 ×≈0.82–0.86，中心 1.0）；左上暖 `(1.0,0.88,0.68)` α≤0.05 / 右下冷 `(0.62,0.80,1.0)` α≤0.05（按 `dot(c, (−.707,−.707))`）。GL Compatibility 无需 backbuffer copy。

---

## 4. 交互与 UI（`scripts/main.gd`, `hud.gd`, `ripple_field.gd`, `edit_overlay.gd`）

| 操作 | 键/入口 | 行为 |
| --- | --- | --- |
| 切换做法 | `1`–`8` / 底部章节条 8 段 | `set_mode(i)`；只显示对应水面节点；HUD 标题条/模式卡更新 |
| 分层开关 | 右面板 → 展开后 8 按钮 折射/倒影/焦散/波光/雨/网格线/流场箭头/速度热图 | 写 `toggles` → 各 shader uniform；模式 4/5/8 显示网格线/流场箭头/速度热图（`flow_heat` → `u_show_flow=2`，默认关，仅模式 5） |
| 参数 | 展开面板 6 滑条 波速/尺度/强度/流向°/透明度/雨量 | `set_param` 夹到范围（流向 0–360 回绕）；写入全部 8 个 shader |
| 右侧面板折叠/展开 | 点击右上「06 · 综合渲染 ▾」/ `Tab` | 默认折叠 280×36 标题条；展开后为原全部开关/滑条/动作/分辨率 |
| 下雨 | `Q` / 「雨」开关 + 雨量滑条 | 雨丝全屏 shader + 涟漪 16/s·强度（池 64）+ 模式 7 高度场雨滴 |
| 点水涟漪 | 左键点击水面 | 双环涟漪池 `RippleField.spawn(pos,66,1.4,0.85)`；模式 7 同时 `wave_sim.inject(pos,52,1.0)` |
| 闸门 | `G` / 「闸门」按钮 | `set_gate(bool)` 同步 ShallowSim 与 art；水位面板移至左下 (14,532) 不遮河面 |
| 暂停/继续 | `Space` | 冻结 `sim_time`、模拟、涟漪/雨与所有 shader 动画 |
| 自动巡演 | `T` | 每 2.4 s `set_mode(mode+1)` |
| 选型表 | `V` / 「选型表」 | 全屏浮层：8 行 × [做法/核心原理/成本/适用场景] + 09:35 口诀 |
| 河道编辑 | `E` | 控制点 7（白）+ 宽度手柄 2（青）；拖动改道/改宽；松手重建 |
| 重置 / 隐藏 UI | `R` / `H` | `reset_all`；H 隐藏全部 UI |
| 模拟分辨率 | 展开面板 模式 7/8 按钮 | 循环 低/中/高 |
| `--autoplay` | 启动参数 | 14.5 s 自动巡演；**compact HUD**：只显示左上模式名 + 底章节条（隐藏标题卡/右面板/提示条） |

**HUD 布局（第二轮 P0-3 / P1-4）**：左上标题卡 (14,10) 380 宽（26px 标题 + 12px 副标题 + 12px `FPS·dc·t·运行中`）；右上折叠条 (986,8) 280×36；底部章节条 (0,678) 1280×42（8 段按钮高 34、14px 字）；提示条 (300,648) 680×22（13px、α0.55 暗底、对比 11.56:1）；展开面板内 8 开关（28px 高、12px 字）+ 6 滑条（13px）+ 6 动作按钮（82×32、12px 字）；模式 8 水位面板 (14,532) 208 宽 13px。默认 HUD 矩形覆盖 **11.68%**（title_card 3.13% + right_collapsed 1.09% + hint_bar 1.62% + chapter_bar 5.83%）。
**涟漪池 / 雨丝 / 编辑重建**：同前。

---

## 5. 模拟器细节

### 5.1 WaveSim（`scripts/wave_sim.gd`）
- 数组 `cur/prev/nxt`；`inner_cells` = 河道内且非边界且**不在石头（r+4px）内**的格；石头格 mask=0 → 恒 0 → Dirichlet 边界（反射/绕射）；`water_cells` 同样排除石头（雨滴不落石内）。
- 更新 `nxt = (2·cur − prev + k·lap)·0.9972`；`k = clamp(0.11·speed, 0.015, 0.36)`；固定 60Hz。
- 注入：高斯 `A·exp(−d²/2σ²)`，`click_at` radius 52 / amp 1.0；雨滴 radius 18 / amp 0.22–0.44，16 次/秒·强度。
- smoke 新增：石心格 `mask=0`；石外 1.9r 注入 30 步后 `|h(石心)|<0.02` 且 `|h(石外)|>0.05`；`water_cells` 不含石心格。

### 5.2 ShallowSim（`scripts/shallow_sim.gd`）
- 结构/方程不变（96×54；120Hz×2 子步；g=3600、drag=1.1、INFLOW=12、Vmax=12；左定水头/右零梯度；闸门列 gate_col=66，x=892）。
- 河道加宽后 inner_cells ≈ 2.1×（仍是列表遍历）；实测默认档 48.9–64.9 FPS（负载波动，见 §6）。
- HUD 水位读数：关闸 330 步 上游 **+5.3 cm** / 下游 **−15.0 cm**（截图 08 实测显示，见 docs/art-review/T-20261215-011-metrics.json 截图文本）。

---

## 6. 性能（`docs/perf.json`）

口径：Godot 4.6 GL Compatibility · Intel HD Graphics 6000（Intel Inc.）· SubViewport 1280×720 · vsync off · Engine.max_fps=0 · HUD 开启 · 预热 75 帧 + 采样 300 帧 · loadavg `{ 2.94 3.91 4.28 }`（verify.sh 最终全量回归那轮；并发高一轮见下注）。**通过线 30 FPS**。

| 场景 | 平均 FPS | 平均 ms | P95 ms | P99 ms | draw calls | primitives |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 序列帧平铺 | 225.0 | 4.44 | 7.69 | 8.57 | 50 | 18,439 |
| 2 UV 滚动 | 221.4 | 4.52 | 7.71 | 12.41 | 50 | 18,437 |
| 3 多层噪声 | 226.2 | 4.42 | 7.73 | 9.96 | 50 | 18,437 |
| 4 曲线网格（1449 顶点） | 217.4 | 4.60 | 7.61 | 10.62 | 50 | 20,995 |
| 5 流场绕流 | 227.3 | 4.40 | 7.76 | 9.05 | 50 | 18,437 |
| 6 综合渲染 | 198.1 | 5.05 | 10.24 | 14.95 | 50 | 18,437 |
| 7 高度场波纹（128×72） | 210.8 | 4.74 | 9.27 | 11.84 | 50 | 18,439 |
| 8 浅水 + 闸门（96×54） | 57.1 | 17.50 | 25.11 | 28.53 | 60 | 18,837 |
| 6 + 雨（雨量 1.0） | 177.7 | 5.63 | 8.57 | 18.21 | 51 | 18,439 |
| 8 高分辨率 128×72（可选） | 30.3 | 33.01 | 47.07 | 49.44 | 58 | 18,839 |

- 8 种默认模式 + 综合雨全部 ≥30 FPS；P95 7.61–25.11 ms（30 fps 线 33.3 ms）。**单独一轮**（loadavg `{3.11 3.40 3.16}`）mode8 = **64.9 FPS / P95 18.43 ms**；并发高一轮（loadavg 4.5）mode8 = 48.9 FPS / P95 30.07 ms → 浅水模式对并发最敏感（河道加宽后格数 ×~2.1）。
- 世界层 **4 dc**（Ground + 1 水面 + RiverArt 单 mesh + Post）；HUD 默认折叠后总 dc **50–60**（初版 88–146；右面板/左列默认收起、底章节条 8 按钮）。
- 可选高分辨率 128×72 档（`set_sim_res(2)`）最终轮 **30.3 FPS**（并发高一轮 22.0；初版 47.5），仅作强机选项、不计通过线。
- 优化/回退记录：HUD 瘦身使 dc 88–146→50–60；浅水仍为列表化遍历（河道格 ×2.1 后 48.9–64.9 FPS）；高度场加石头 Dirichlet 后 210.8 FPS（初版 183.3）；新增后处理 +1 dc（≈0 成本）。

---

## 7. 复用 / 新做（`tech_refs` / `asset_ids`）

- **复用（思路/参数，代码全部重写，原创）**：
  - `GT-R01`（2D 多水体共用 1 个水面 shader）：全屏 ColorRect + 场纹理裁切 + **2 层 Voronoi 焦散**（仍 2 层，尺度调 74/33px 加域扭曲/遮罩）。
  - `GT-R04`（2D 雨/积水）：离线镜像倒影图 + mask 裁切；固定池 MultiMesh 双环涟漪（1 dc）；雨丝/雨滴节奏。
  - `GT-R07`（2D 法线受光 + 单相机图集倒影）：单相机离线倒影；时间由 GDScript 注入 `u_time`。
  - `godot-water-shader/docs/TECH.md`：数据纹理与固定种子 smoke 断言的组织方式。
- **第二轮新增（T-20261215-011）**：统一水色 ramp（common）；06 综合外观重做（焦散域扭曲/遮罩/收窗口、拉长波光、泡沫层、岸线泡沫）；01 512×512 新图集；02 流向修正；03/04/05 速度与白浪脊；05 速度热图；07 提亮 + 石头挡波；08 专属 ramp 降饱和/清高频；场景美术重做（11 石多面体受光 + 白沫环/尾迹 + 湿沙/岸石/断水线/暖叶/光斑/灌木/蕨/木栈桥/树冠 + 新地表盖章）；河道加宽/加弯（128–150px，1376px）；曲线网格横段 8；HUD 瘦身/折叠/底章节条/字号/对比；后处理暗角暖冷调；无 HUD hero 截图与热图截图。
- `asset_ids = []`（无 game-assets 共享资产，全部程序化原创）；无第三方运行库/字体文件。
- `active skills`：`godot-shaders`、`shader-programming`、`godot-gdscript`、`performance-optimization`、`godot-gdscript-headless-testing`。

---

## 8. 复现命令

```bash
cd godot-creek-water-lab
godot --headless --path . --editor --quit                          # 首次导入
godot --headless --path . --quit-after 600                         # 启动回归（0 ERROR）
godot --headless --path . -s tools/smoke_creek_water.gd            # 271 checks
godot --path . --resolution 1280x720 -s tools/perf_creek_water.gd  # perf → docs/perf.json
godot --path . --resolution 1280x720 --fixed-fps 60 -s tools/screenshot_creek_water.gd  # 17 张截图
godot --path . --resolution 1280x720 -- --autoplay                 # 14.5 s 巡演（真实 GPU，compact HUD）
godot --path . --resolution 1280x720 --fixed-fps 30 --write-movie /tmp/creek_water.avi --quit-after 470 -- --autoplay
bash tools/build_media.sh /tmp/creek_water.avi                     # AVI → MP4 + GIF
python3 docs/art-review/measure_art_review_010.py --shots shots --ref-dir /tmp/creek_art_review_010/ref \
  --ref-anim-dir /tmp/creek_art_review_010/reftmp --ours-anim-dir /tmp/m011_ours_mp4 \
  --out docs/art-review/T-20261215-011-metrics.json                 # 复测（参考帧只在本地）
bash tools/verify.sh                                               # 一键回归
```

---

## 9. 已知限制 / 风险

1. **离线倒影是静态镜像图**：倒影只在河道/河床重建时更新；屏幕可见度已提升（深度窗口 0.68、α0.86、提亮），仍非 SSR/平面反射。
2. **焦散只做 2 层 Voronoi**（视频为 2 组光斑）；浅水为简化方程（省非线性平流、固定岸线不漫滩）。
3. **浅水性能对并发敏感**：河道加宽后 96×54 网格格数 ×2.1；最终轮 57.1 FPS / P95 25.1 ms，独立一轮 64.9 FPS / P95 18.4 ms，并发高（loadavg 4.5）时 48.9 FPS / P95 30.1 ms（仍 ≥30）；可选高分辨率 128×72 档 30.3 FPS（并发高时 22.0，不计通过线）。
4. **指标临界项**：06 场景 `L_p90 70.4`（阈值 ≥70）、06 水 L* 跨度 27.5（阈值 26–38）、08 Laplacian 8.82（≤9）、02 运动能量 2.33（2.2–3.5）都贴着阈值；参考帧为 720p 有损视频，复测随区域/帧有 ±3–6 ΔE 波动。
5. **08 运动能量**：为把 Laplacian 压到 ≤9 去掉高频泡沫/速度条纹后，`mean|ΔL|`=0.30（参考 t484 2.79）；浅水瞬态仍通过水位→色阶（平滑深度混合 0.40）表现，但画面动感弱于其它模式（brief C 表未把它列为阈值项）。
6. **构图**：为保留「同一条河 8 模式同机位」取舍仍是横向全景，不是参考的固定斜向特写；场景美术为程序化平涂多边形风（原片为手绘插画），完成度≈同层级而非逐笔。
7. **河道编辑未做加点/删点/预设/配色**（P2-3 未做）；1–3 模式为 screen-space 遮罩不做绕流；04 网格在石头下仍连续。
8. **字体**：`SystemFont` 回退，换机可能缺字（不带字体文件）；截图里的 FPS 为瞬时读数。
9. **参考帧不入库**：`/tmp/creek_art_review_010/` 仅本地；`docs/art-review/measure_art_review_010.py` 的几何常量与本轮新河道/石头/HUD 矩形同步（CTRL/HALF_W/ROCKS/UI_RECTS）。
10. 插件仓库无 license：本实现只依据视频中可见的 UI/交互做原创，未读取其源码。
