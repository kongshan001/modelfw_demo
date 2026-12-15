# TECH · 直出绘画过程（Paint Process Lab）

> 任务：`T-20261215-006` · 来源视频：B 站 `BV1fNUczBELn`（《震惊瘫坐！deepseek1214直出绘画过程 vs GPT6.3Astra！》，UP 雨林霖木木）
> 引擎：Godot **4.6 stable** · **GL Compatibility** · 1280×720 逻辑（canvas_items / keep）· 无第三方运行时依赖
> 资产：**全部原创程序化**（GDScript 几何 + 1 个 canvas_item shader + 代码 UI）；`asset_ids = []`
> 复用：`tech_refs = [GT-T01]`（流程/交付门禁/媒体证据口径）；工具组织方法参考 `godot-astra-vfx`、`godot-pool-caustics`（只复用方法，不复制代码/素材）

## 1. 范围与 IP 边界

| 项 | 内容 |
| --- | --- |
| 本任务 | 复刻「双方案直出绘画过程」效果为可交互 Godot 2D 演示：原创画作《云海星鲸》从空白逐笔逐层画出，5 个阶段 + 终稿定格，双方案并排/单方案对照，中文 UI |
| 只借鉴抽象 | 阶段顺序与命名（01–05 + 终稿对照）、并排双方案 + 笔数计数 + 进度条 + 居中阶段标签的版式语言、两边「写意早密 vs 结构后爆」的节奏差异 |
| 未使用 | 参考视频画面/音频/角色造型/文案/品牌（参考帧只在 `/tmp/paint_process_ref/`）；外部模型/贴图/字体文件/CDN/付费素材 |
| 引擎选择 | 任务指定 Godot 4.6 + GL Compatibility（原作为屏幕录制视频，无引擎可考） |
| 平台 | Intel Mac / Intel HD Graphics 6000 / OpenGL 4.1 Compatibility；换机需复测（`docs/perf.json` 记录 adapter/loadavg） |

## 2. 复用与本任务新增

| 类别 | 内容 |
| --- | --- |
| `tech_refs` | **GT-T01**（流程/交付：README 媒体、smoke/probe/screenshot 口径、任务计划更新） |
| 项目方法参考（未复制代码/素材） | `godot-astra-vfx/tools/*`：SceneTree runner、`*_SMOKE_OK checks=N failures=0`、probe（vsync off、warm+sample、P95/P99/dc/loadavg → perf.json）、`--write-movie`+ffmpeg MP4/GIF 管线、`SystemFont` 中文 UI 不打包字体；`godot-pool-caustics`：离线帧步进与对照思维 |
| active skills（gamedev-router 选 3） | `godot-gdscript`（显式类型/`maxf`/`clampi`/避免 Variant `:=`）、`performance-optimization`（先测后改：UI 缓存 6.7 ms→0.12 ms、dc 1152→≤162）、`godot-ui-control`（Control/CanvasLayer、代码 StyleBox、SystemFont、鼠标过滤器） |
| 真新做（原创） | 原创画作《云海星鲸》的全部几何与 5 阶段笔触配方（A 1,813 笔 / B 2,472 笔）；`PaintPlan` 时间线/调度；`StrokeGeo` 笔触带三角化（taper、渐变、UV 填充标记）；`brush_stroke.gdshader`；`PaintCanvas` 冻结层+活动层增量渲染；逐帧活动笔触 + 笔刷光标；中文交互 UI（运输/阶段/滑杆/主题/视图）；smoke 245 项、probe、screenshot 19 张、autoplay 校验、verify 脚本、全部文档与媒体 |

## 3. 文件职责

| 文件 | 职责 |
| --- | --- |
| `scripts/paint_plan.gd` | `class_name PaintPlan`：阶段元数据（名称/时长/起点）、A/B 调色板、调度器 `_schedule`（按折线长度加权 + warp）、几何工具（Catmull-Rom、椭圆弧、抖动/摆动、折线切分/偏移、扫描线弦填充、圆并集弦填充、星芒/点）与 `build()` |
| `scripts/paint_scene.gd` | `PaintScene.build()`：《云海星鲸》共享几何（鲸体轮廓/腹线/尾鳍/胸鳍/背鳍/长角+螺旋环、眼/嘴、月亮+陨石坑、两条极光飘带、云海圆并集、灯塔/光束、星/水母灯/鸟/星点/腹沟） |
| `scripts/paint_art_a.gd` | 方案 A「写意细线」5 阶段笔触配方（gesture+红导向草稿 → 双遍线稿+排线 → 厚涂刷带 → 暗部/排线/轮廓光 → 细节/星点/鳞纹） |
| `scripts/paint_art_b.gd` | 方案 B「结构色块」5 阶段笔触配方（结构几何 → 单遍线稿+粉桃水彩 → 平涂色块 → 硬阴影 → 点/鳞/星点/排线爆发） |
| `scripts/stroke_geo.gd` | `class_name StrokeGeo`：一条笔触折线 → 三角带（宽度剖面 taper、逐顶点 alpha 渐隐、col→col2 渐变、`fill` 负 UV.y 标记）；`build_batch/build_one/merge_into/arc_point` |
| `scripts/paint_canvas.gd` | `class_name PaintCanvas`：单方案画布。5 阶段 ×（冻结层+活动层）增量渲染、活动笔触覆盖层、笔刷光标、草图淡出、宽度缩放重建、`seek(t)`、状态查询 |
| `scripts/paint_ui.gd` | `class_name PaintUI`（CanvasLayer）：顶栏/双方案头部（名称+小字+笔数+进度线）/底栏（播放/重播/4 倍速/自绘 Scrubber/6 阶段/3 视图/光标/3 主题/3 滑杆/提示）/状态缓存 diff 更新 |
| `scripts/main.gd` | 主控：状态（time/playing/speed/stroke_speed/width/density/theme/view/cursor）、`tick(dt)`、脏矩形 backdrop `_draw()`、输入热键、视图切换与「隐藏后再显示丢命令」的延迟重建、对外 API（供 UI/smoke/tools） |
| `shaders/brush_stroke.gdshader` | canvas_item 笔触带：羽化边缘、7 道笔毛条纹、飞白；`fill`（UV.y<0）用更低的边缘羽化/飞白保持填充不透明 |
| `scenes/main.tscn` | 单根 Node2D + main.gd；所有节点运行时创建 |
| `tools/smoke_paint_process.gd` | headless 245 项 smoke |
| `tools/probe_paint_process.gd` | 真实 GPU 性能探针 → `docs/perf.json` |
| `tools/screenshot_paint_process.gd` | 真实 GPU 19 张 1280×720 截图 + 像素覆盖率断言 |
| `tools/autoplay_check.gd` | 真实 GPU 1× 自动演示 0→52 s 到终稿校验 |
| `tools/build_media.sh` | `--write-movie` 13.6 s（4×）→ MP4 + GIF |
| `tools/verify.sh` | import / headless 600 / smoke / probe / screenshots 一键回归 |

## 4. 画作与笔触计划（PaintPlan）

### 4.1 原创画作《云海星鲸》（设计空间 1000×1000，y 向下）

- 月亮（圆心 322,292 r=170，3 个陨石坑）在左上；鲸体（尾根 250,520 → 吻端 862,406，背/腹控制点经 Catmull-Rom 采样成闭合多边形，腹高约 225）横跨中上；长角（812,350 → 903,214，6 道螺旋环）；尾鳍上下叶、胸鳍、背鳍；眼 (776,400) r15、嘴线、5 条腹沟（腹线内偏移 14..70）。
- 两条极光飘带：rib1（88,604 → … → 904,452 → 792,398，青绿→金→珊瑚→粉）；rib2（392,216 → 930,346 → 908,386，蓝紫→粉→金）。
- 云海：7 个圆的并集，底线 y=920；灯塔在右侧云包上（塔身 814..850 × 624..764、廊/灯室/屋顶、两扇窗、门、两道珊瑚条纹、向左上的光束）；16 个星芒、2 个水母灯、3 只飞鸟、9 个星座点。

### 4.2 两套方案的笔触语言与笔数（density=1.0）

| 阶段 | 时长/起点 (s) | A 笔数 | A 配方要点 | B 笔数 | B 配方要点 |
| --- | --- | ---: | --- | ---: | --- |
| 01 构图草稿 | 5 / 0 | 167 | gesture 椭圆导向（珊瑚红）、背/腹/中线抖动多遍、局部超描、搜索短线 ~70、月亮/飘带/云/灯塔草稿 | 90 | 大椭圆(302×170,−7°)+内椭圆、头圆 88+十字、尾/鳍椭圆、三角鳍/角、月亮圆+十字+半径刻度、飘带中线+宽度刻度、云圆+底线 |
| 02 正式线稿 | 10 / 5 | 279 | 主轮廓分段(2–3)+偶数段偏移回描、尾/鳍/腹沟/星座/月坑、飘带内流线、云拱+螺旋、灯塔结构、水母/鸟/星、排线（腹 44/云 44/月 28/飘带 14） | 96 | 同轮廓单遍细线（不拆分）、腹沟 5、星座连线、月坑、飘带边线+内线、云拱+螺旋、灯塔、水母/鸟/星；**8 条粉/桃/紫水彩大笔触**（线稿阶段提前铺色） |
| 03 铺设底色 | 9 / 15 | 127 | 鲸体扫描弦填充（步距 20 宽 32，双遍/亮色内条）+ 腹线 3 条亮色内偏移 + 鳍/尾/背鳍/角/眼/月（4 圈同心笔触+高光弧）/飘带 7 段渐变/云并集弦（步距 19）+ 粉色底光+顶高光/灯塔/光束/水母灯 | 100 | 平涂弦（步距 21 宽 38，taper 0.05）+ 腹线 2 条 + 鳍/尾/背鳍/角/眼/月 4 圈 + 飘带整条平涂 2 + 云并集弦（步距 22）+ 灯塔/光束/水母灯 |
| 04 明暗塑造 | 9 / 24 | 220 | 腹线内阴影 2 圈、背下暗带、背脊青色/白色轮廓光、鳍/尾/角暗部、月牙暗面+坑影、飘带内暗+亮边、云底紫影+顶高光+底线影、灯塔侧影、排线（腹 56/云 52/月 30/飘带 22/塔 6） | 33 | 腹线硬阴影带（宽 40）、鳍/尾/背鳍阴影、背脊亮边、角暗面、月亮硬月牙暗面+坑影、飘带硬暗带+亮线、云底硬弧+底线影、灯塔侧影、光束线 |
| 05 深入刻画 | 16 / 33 | 1020 | 腹沟+高光、星座点+线、背脊高光短笔、鳍射线/角环、眼高光、气泡、体表纹理 150、腹鳞 110、发光点 50、月缘高光/坑/排线 36/星点 40、飘带高光/旋涡/火花 46/短线 50、云旋涡/短线 54/高光 40/点 36、灯塔砖/窗/光束星点、水母线、16 星芒 (`PaintPlan.star`)、90 随机星点、鸟 | 2153 | 高光先出、星座、**体表点彩 600**、**腹鳞弧 250**、发光点 40、腹沟、鳍射线、角环、气泡、月面星点 150+排线 50、飘带点+排线、云点 170+旋涡 5+短线 50、灯塔砖/窗/光束星点、水母线、20 星芒、300 随机星点、24 小十字、鸟 |
| 终稿对照 | 3 / 49 | 0 | 定格 | 0 | 定格 |
| **合计** | **52 s** | **1,813** | | **2,472** | |

> 参考笔数是 28,408 / 72,423 级别（口径未知）；本实现用「一条可见笔触 = 1 笔」，靠**曲线形态**对齐：A 早密、B 后期爆发（B detail 占 87.1%，A 占 56.3%）。

### 4.3 调度器

- 阶段内按笔触长度加权：`w = clamp(0.16 + poly_len/85, 0.20, 2.2)`（`kind=="dot"` 固定 0.20）；累计比例 `f`，阶段内时间 `t0 = f0^warp, t1 = f1^warp`，最后一笔 `t1 = 1`。
- `warp`：A 全部 1.0（线性）；B 的 detail 用 **0.62**（前置爆发：detail 进行到 50% 时间时已完成约 33% 笔数），其余 1.0。
- 折线每 ~7 设计单位重采样；宽度剖面 `lerp(1, sin(πt)^0.42, taper)`（最小 0.16）；首尾 alpha 渐隐 4.5%/6%；支持 `col2` 沿程渐变。
- 线稿层所有笔触宽度 ×1.35（设计→屏幕 0.468× 缩放后在 1280×720 上约 1.5–2 px，可读）。

## 5. 渲染架构（PaintCanvas）

```
PaintCanvas (Node2D，scale=0.468，position 对齐画布 rect)
├─ Frozen0/1/2/3/4 (Node2D, z=0/2/4/6/8)   ← RS canvas item，仅接收 64 笔一块的 triangle_array 命令
├─ Live0/1/2/3/4  (Node2D, z=1/3/5/7/9)    ← _draw 活动层（<64 笔的尾块，立即显示）
├─ ActiveOverlay  (Node2D, z=20)            ← 每帧重画「当前这一笔」的部分笔触带
└─ BrushCursor    (Node2D, z=30)            ← 笔刷环 + 笔尖方向线（C 切换）
```

- **叠放顺序（下→上）**：`草稿 → 底色 → 明暗 → 线稿 → 细节`（`LAYER_ORDER=[0,2,3,1,4]`，z_index = 序×2/+1）。这样上色不会盖掉干净线稿，细节高光在最上（与成稿插画图层一致）。
- **冻结层 / 活动层**：每完成一笔，增量构建其笔触带并 `merge_into` 活动层 GeomBuf；累计 64 笔时把整块作为**一条** `RenderingServer.canvas_item_add_triangle_array` 命令追加到冻结层并清空活动层。于是 draw call ≈ 总笔数/64，不随播放时长增长；活动层最多 63 笔，随新笔完成重画。回退 seek 时才 `canvas_item_clear` 重建。
- **活动笔触**：`seek(t)` 二分查找 `t1 → completed`；当前阶段取第一条 `t0 ≤ u < t1` 的笔触，按 `head=(u-t0)/(t1-t0)` 沿弧长截取部分笔触带画在 ActiveOverlay；笔刷环画在 head 位置（`draw_arc/draw_circle/draw_line`）。
- **草稿淡出**：进入底色阶段后 0.7 s 内草图两层 modulate.a 线性降到 0 并隐藏（参考里导向线也会被清理）。
- **主题**：`暖白纸 / 雾青纸 / 夜航纸`；换主题会重建两份 plan（ink 色、dark_paper 标记）并保持时间；夜航纸把草稿/线稿改为浅色墨。纸色由 `main._draw()` 的 backdrop 卡片矩形绘制。
- **视图**：并排（左右 468×468，x=86/726, y=110）/ 方案 A、B 单幅居中（x=406）。**GL Compatibility 坑**：隐藏（`visible=false`）再显示的 CanvasItem 会丢失 RS 保留命令 —— 切换视图时对重新显示的画布延迟 2 帧 `refresh_geometry()`（清层→按当前时间重建）；已记入 §8。

## 6. 笔触几何与 Shader

- `StrokeGeo._append_one`：重采样（step 7，部分笔触按弧长截断到 head）→ 逐点求切线/法线、宽度剖面、alpha 包络、颜色渐变 → 左右两条顶点 → 索引三角带。`uv=(across 0/1, arc)`；`kind=="fill"` 时 `uv.y = -arc-1`。
- `brush_stroke.gdshader`（canvas_item, unshaded）：
  - `d=|across-0.5|*2`；边缘 `1 - smoothstep(edge_soft,1,d)*edge_amt`（线：0.58/0.86；填充：0.80/0.55）。
  - 7 道笔毛条纹 `lane=floor(across*7)` + 沿程 sin 颗粒（线 0.18、填充 0.035）。
  - 飞白 `mix(1, step(0.20, hash(...)), 0.12+0.26d)`（填充仅 `0.02+0.03d`，保持铺色不透明）。
  - 顶点色携带颜料色与 alpha；填充笔触用 `UV.y<0` 标记，避免边缘羽化把底色打成条纹/透出下层（迭代 R2 修复）。
- 活动笔触在 `_draw()` 内用 `RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), …)` 直接追加命令；笔刷光标在无 material 的 CursorNode 上画。

## 7. 交互与参数（main.gd + paint_ui.gd）

| 项 | 默认 / 范围 | 说明 |
| --- | --- | --- |
| 时间线 | 52 s = `[5,10,9,9,16,3]`，起点 `[0,5,15,24,33,49]` | 终稿对照 49–52 s，结束自动停住并定格 |
| 播放 / 暂停 | 空格 或「播放/暂停」按钮；启动自动播放（autoplay） | 结束时按播放→从 0 重播 |
| 重播 | R 或「重播」 | 时间 0，playing=true |
| 速度倍率 | 0.5× / 1× / 2× / 4×（`set_speed_mult` clamp 0.25..8.0） | 与笔触速度相乘生效 |
| 进度条 | 自绘 Scrubber（可拖）+ 5 个阶段刻度 | 点击/拖动即 `seek_progress`，保持当前播放状态 |
| 阶段跳转 | 6 个按钮 / 1–5 键 / 6·0·End → 终稿 | 跳到阶段起点（0,5,15,24,33,49） |
| 笔触速度 | 0.5..2.0（步 0.05，默认 1.0） | 全局时间倍率（与速度倍率相乘） |
| 笔触粗细 | 0.5..2.0（默认 1.0） | 徽标宽度缩放；重建当前完成几何并保持时间 |
| 笔触数量 | 0.5..1.5（默认 1.0） | 缩放点/鳞/排线等细节笔数与随机星点；重建 plan 并保持时间 |
| 纸色主题 | 暖白 / 雾青 / 夜航（`set_theme` clamp 0..2） | 纸色 + ink 色 + dark_paper 重算 plan |
| 笔刷指示 | 开 / 关（C 键或按钮） | 隐藏后仅不画笔刷环/笔尖线 |
| 视图 | 并排对比 / 方案 A / 方案 B（V 循环；A/B 直达） | 单幅居中、隐藏另一方案头部 |
| 拖动 | ← → 键 ±1.5 s；Home 回 0 | |

- 参数 clamp 全部在 main 的 setter 内；UI 每帧更新经缓存 diff（只在变化时改文本/样式/数值），单次 `update_state` ≈ **0.12 ms**（优化前 6.71 ms）。
- 字体：`SystemFont`（PingFang SC / Hiragino Sans GB / Heiti SC / Microsoft YaHei / Noto Sans CJK SC / Arial Unicode MS / sans-serif），**不打包字体文件**；缺 CJK 的系统可能 tofu。
- 快捷键表同时显示在底栏右侧。

## 8. 性能（实测，Intel HD Graphics 6000 · 1280×720 · GL Compatibility）

**口径**：`DisplayServer.window_set_vsync_mode(VSYNC_DISABLED)`、`Engine.max_fps = 0`、每段 warm 12 帧 + sample 80 帧、逐帧 `Time.get_ticks_usec()`；完整数据 `docs/perf.json`（最终权威：loadavg 4.30，机器上同时有另一 worker 任务；adapter `Intel(R) HD Graphics 6000`）。

| 段 | avg fps | P95 ms | P99 ms | dc |
| --- | ---: | ---: | ---: | ---: |
| sketch（t≈0.75–1.30） | 167.1 | 9.20 | 18.77 | 101 |
| lineart（t≈6.5–7.1） | 170.2 | 8.82 | 10.19 | 106 |
| base（t≈16.35–16.97） | 157.1 | 9.80 | 16.54 | 108 |
| shade（t≈25.35–25.88） | 192.4 | 8.04 | 9.52 | 111 |
| detail（t≈35.4–35.94） | 171.6 | 8.24 | 24.38 | 117 |
| 单幅 A（t≈37） | 246.6 | 6.05 | 7.20 | 99 |
| 4× 全程 autoplay（0→52 s，1844 帧） | 141.4 | 10.86 | 12.79 | ≤162 |

- 预算：avg ≥ 30 fps、P95 ≤ 33.3 ms → **通过**（`min_avg_fps=141.4, worst_p95_ms=10.86`）。
- 前一次运行（loadavg 3.36）同样通过：129.1–200.1 fps / 最差 P95 11.33 ms / autoplay 133.3 fps。共享机器负载 spikes（另一 worker 的 Godot 进程占 ~90% CPU，loadavg 10.6）的一次运行中 base 段 avg 58.7 fps、P95 40.94 ms → probe FAIL；`verify.sh` 已加「失败重试一次」，最终以上表为准。
- 静态终稿（UI 常显）截图帧 dc≈151（FPS 127–212 由截图环境实测）；UI 隐藏时 canvas dc 32–160。最终三角形：A 29,526 / B 25,738。
- **优化前 → 后（迭代记录 R4）**：
  1. `update_state` 每帧给 19 个按钮重复写 6 个 theme override + 所有 Label 重设文本 → 6.71 ms/帧，autoplay 只有 9 fps。改为缓存 diff 后 0.12 ms/帧。
  2. 早期「每帧完成的笔触各追加一条 RS 命令」→ 4× 全程 dc 涨到 1152。改为冻结层 64 笔/块 + 活动层后 dc ≤ 162，autoplay 133 fps。
  3. 填补色用统一羽化/飞白 → 底层起草图线透出（看似草稿画在底色上）。给 `fill` 笔触标记负 UV.y、降低填充飞白/羽化后解决。
  4. 隐藏再显示的 CanvasItem 丢失 RS 命令（方案 B 单幅空白）→ 视图切换后延迟 2 帧重建，已修。

## 9. Godot 4.6 GL Compatibility 坑与约束

- `get_canvas()` 与原生 `CanvasItem.get_canvas()` 冲突 → 改名 `get_paint_canvas()`（Parse Error：method overrides native）。
- `Array.is_empty()` 等 Variant 返回值用 `:=` 会触发推断错误 → 显式类型（`godot-gdscript` skill）。
- `RenderingServer.canvas_item_add_triangle_array` 每调用一次 = 保留命令一条；命令数增长会直接抬高 dc → 必须分块合并（见 §5/§8）。
- CanvasItem `visible` false→true 后 RS 追加命令丢失 → 延迟重建（`refresh_geometry`）。
- `Label` 在 rect 高度不足时会溢出 rect 绘制 → 头部小字需给足行高（本项目头部 48 px：标题 17 + 小字 11 + 进度线 4）。
- `SystemFont` 中文渲染依赖系统字体回退；不打包字体。
- 无头（`--headless`）下 `RenderingServer` 为 dummy：smoke 的「像素非空」用 48×48 CPU 网格覆盖代理 + 三角形计数，真实像素覆盖由真实 GPU 截图工具（`_coverage`，基于 RGBA 原始字节）断言（终稿 A 0.291 / B 0.369）。

## 10. 验收工具与证据

```bash
godot --headless --path godot-paint-process --editor --quit            # 首次导入
godot --headless --path godot-paint-process --quit-after 600           # 0 ERROR
godot --headless --path godot-paint-process -s tools/smoke_paint_process.gd  # PAINT_PROCESS_SMOKE_OK checks=245 failures=0
godot --path godot-paint-process --resolution 1280x720 -s tools/probe_paint_process.gd        # PAINT_PROCESS_PROBE_OK
godot --path godot-paint-process --resolution 1280x720 -s tools/screenshot_paint_process.gd   # PAINT_PROCESS_SHOTS_OK n=19
godot --path godot-paint-process --resolution 1280x720 -s tools/autoplay_check.gd             # PAINT_PROCESS_AUTOPLAY_OK (wall 53.4s, 1813/2472)
bash godot-paint-process/tools/build_media.sh                          # 13.6 s MP4 + GIF
bash godot-paint-process/tools/verify.sh                               # 一键回归
```

- smoke（245 checks）：两份 plan 完整性/单调调度/设计框边界/确定性、方案性格（B 总笔数>A、B detail 占比>A、A 草稿/线稿>B）、阶段起点/时长、初始状态、tick/暂停/播放/重播、倍速与三滑杆 clamp、density/theme 重建一致性与断言、宽度缩放保持笔数、视图切换、光标、seek/阶段跳转/结束定格、活动笔触信息、UI 控件数量/文本/回调接线、品牌词守卫、笔触带几何（宽度缩放 2×、渐变、fill 标记、partial）、终稿三角形与 CPU 覆盖（0 → 早 0.32 → 终 0.50/0.56）。
- 截图 19 张：`01_start_empty`、`02_sketch_early`、`03_sketch_late`、`04_lineart_mid`、`05_lineart_late`、`06_base_mid`、`07_base_late`、`08_shade_mid`、`09_shade_late`、`10_detail_mid`、`11_detail_late`、`12_final_compare`、`13_final_A_single`、`14_final_B_single`、`15_param_panel_tuned`、`16_theme_mist`、`17_theme_night`、`18_cursor_off`、`19_view_A_mid`。

## 11. 已知限制与差异

- 画作复杂度/笔数量级低于参考；参考的最终成稿是细节极密的动漫角色，本实现为原创简化插画（《云海星鲸》）。
- 参考没有交互、没有笔刷光标；这些为任务规格新增。参考每帧分块更新，本实现为连续逐笔生长。
- 音频未做（NOT ASSESSED）；1080p 未测（任务要求 1280×720；设计空间/画布可缩放）。
- 性能数字在共享机器 loadavg 4.3 下测得；负载尖峰（loadavg 10.6）时曾测到单段 P95 40.94 ms；换机/空载需重跑 `probe_paint_process.gd`。
- 参考的「笔」计数口径无法验证，已标【推断】；本实现的「笔」= 一条可见笔触。
