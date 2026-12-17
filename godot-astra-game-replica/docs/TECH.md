# TECH · 《星火暖屿 · 荒岛生火手记》

- 任务：T-20261217-001（复刻今日头条 `7719951555369157156` 视频里的 3D 荒岛求生小游戏的核心循环）
- 引擎：Godot **4.6.stable** · GL Compatibility · 1280×720 逻辑分辨率（`stretch/mode=canvas_items`、`aspect=keep`）· `run/max_fps=60` · `vsync_mode=0`
- 目标机：Intel Mac / Intel HD Graphics 6000 / OpenGL 4.1（GL Compatibility）
- 素材：`asset_ids=[]`（全部原创程序化；无外部模型/贴图/字体/音频/运行时库）
- 复用方案：`tech_refs = GT-R17`（GL 无直射光 fallback 思路）、`GT-R01/GT-R02`（水面 shader 思路）、`GT-T01`（门禁/媒体结构）

---

## 1. 架构：逻辑 / 视图分离

```
输入（键鼠 / bot）
      │  inp: Dictionary（move, interact_pressed, action_pressed, action_held,
      │                  pull_left_pressed, pull_right_pressed, exit_pressed,
      │                  pause_pressed, restart_pressed）
      ▼
scripts/game_sim.gd  (RefCounted，无 Node)
  · 唯一规则源：Mode 状态机（TITLE/PLAY/FIRE/FISH/BUILD/WIN）+ 三小游戏子状态 + 数值 + 计分
  · tick(dt, inp) 内建 clamp；events: Array 收集本帧事件（fire_step / scatter / fish_bite / build_piece ...）
  · 不依赖视图；smoke(166)、perf、autoplay bot、真实场景全部驱动同一份 tick()
      │  只读状态 + events
      ▼
scripts/main.gd ──► world_view.gd（程序化 3D + 粒子 + 鱼群/浮漂/鱼线）
                ├─► character_view.gd（主角几何 + 姿态动画）
                ├─► hud.gd（单 Control，_draw 自绘全部 2D UI + 世界坐标投影提示）
                ├─► sfx.gd（代码合成 AudioStreamWAV）
                └─► Camera3D（按 sim.mode 切换 6 套机位/轨道）
```

- 固定语义：`dt = clampf(delta, 0, 0.1)`；不依赖帧率的物理/计时都在 `tick` 用 dt 乘。
- 事件只在 `tick` 中产生 → `main._handle_events()` 消费（音效、`world.burst_scatter()`、镜头震动）；`sim.events.clear()` 在每帧 tick 开头。
- 工具复用：`tools/autoplay_bot.gd` 是状态驱动 bot（只返回 inp + 站间一次 `sim.debug_warp()` 切镜），`screenshot_astra_game.gd` 用它走真实流程抓 12 个状态；`perf_astra_game.gd` 每帧 pin 代表状态测稳定帧时间；`smoke_astra_game.gd` 直接构造 `GameSim` 不加载场景。

### 1.1 状态机

```
TITLE ──action/interact──► PLAY
PLAY ──E 在站点──► FIRE | FISH | BUILD
FIRE/FISH/BUILD ──Esc/点←退出──► PLAY（当前小游戏未完成的增量清零；已完成的阶段/件数保留）
FIRE/FISH/BUILD ──完成展示 0.7s──► 若三任务齐 → WIN，否则 PLAY
WIN ──R / 点击──► restart() → PLAY（全新状态）
任意 PLAY/FIRE/FISH/BUILD ──Esc/?──► paused（tick 冻结，只允许 pause/restart）
```

`FIRE` 子状态：`fire_step 0 钻孔 → 1 绑绳 → 2 钻木 → 3 吹火（spark_in_tinder=false 放火星 / true 吹气）→ 4 引火 → fire_lit`。
`FISH` 子状态：`fish_state 0 等待 → 1 试探(…) → 2 咬钩(!) → 3 收线 → 4 已钓到`。
`BUILD`：`build_count 0..81`，`build_done` 后展示 0.7s。

---

## 2. 玩法数值（全部集中在 `game_sim.gd` 顶部常量）

| 项 | 值 | 说明 / 来源 |
| --- | --- | --- |
| 移动速度 | 4.6 m/s | 斜向归一化；逐轴滑动碰撞（撞边界时先 x 后 z） |
| 岛屿边界 | `u = r / R(θ) ≤ 0.95`；栈桥 `Rect2(0.0, 9.2, 1.2, 3.9)` 额外可行走 | `R(θ)=11 + 1.05 sin(3θ+0.6) + 0.55 sin(5θ−1.1)`（范围 ≈ 9.4–12.6） |
| 交互半径 / 采集半径 | 2.2 / 1.5 | 取最近目标 |
| 站点坐标 | 篝火 `(-3.4, 2.4)` · 钓鱼 `(0.6, 11.8)` · 木屋 `(3.6, -1.6)` · 出生 `(0.0, 6.2)` | +Z 朝镜头/南 |
| **钻孔** | `HOLE_RATE 2.2/s`（按住 ≈0.45 s） | 松手即停，深度保留 |
| **绑绳** | 按一下完成 | — |
| **钻木** | `BOW_PULL_GAIN 0.135`（A/D 交替 8 次满）· `BOW_DECAY 0.04/s` | 同方向连按不加温；`_bow_pull` 允许到 1.05 再让 tick 扣衰减后判 ≥1.0（修过 bug） |
| **吹火·风力** | `WIND_UP 0.85/s`（按住）· `WIND_DOWN 1.35/s`（松开）· 0..1 clamp | |
| **吹火·安全区** | `[0.25, 0.86]`；`WIND_OVER 0.86` | 视频片尾代码 `wind <= 0.9` 的同量级；HUD 绿/红区按此画 |
| **吹火·加热** | `HEAT_GAIN 0.516/s`，仅当 `blowing && wind ∈ [0.25,0.86] && scatter_cd≤0` | 松手不回落（"留住火星"）；由此首次一路按住到 0.86 时火候恰好 **0.370 → 37%** |
| **吹火·吹散** | `wind > 0.86` 持续 `OVER_HOLD 0.10 s` → `heat = max(0.06, heat×0.165)` → **37%→6.1% 显示 6%**，`scatter_cd 0.45 s`，红色闪屏 + burst 粒子 + 震动 | 视频读数 37%→6% |
| **引火** | step 4 按一下 → `fire_lit`，+300 分，展示 0.7 s | |
| **钓鱼·等待** | 首次 `randf_range(0.45, 1.0)` s（种子 `20261217`），之后同样 | |
| **试探** | `0.50 s`，气泡 `…`；此间提竿 → `fish_early+1, fish_escapes+1`，回等待 | |
| **咬钩** | `1.10 s` 窗口，红色 `!` + 白圈；窗口内提竿 → 收线；过期 → 吐钩 | |
| **收线** | 张力初值 0.15；按住 `+0.55/s + 0.25·max(0,sin(3.2t))`；松开 `−0.65/s`；按住时余距 `−4.0/s`（3.6→0）；张力 ≥ **0.95** 断线 | |
| **钓到** | distance ≤ 0 → `fish_state=4`，`fish_catches+1`，+200+50 分，展示 0.7 s | |
| **木屋** | 81 件 · `BUILD_PLACE_INTERVAL 0.024 s/件`（按住 ≈1.94 s）· 6 阶段 | 阶段表见下 |
| **材料** | 木构件 **75** · 石块 **5**（索引 43–47）· 草绳 **1**（索引 55） | 2/81 时余 73/5/1（对齐视频读数） |
| **阶段** | `0–9 安放基石` / `10–33 铺地板` / `34–47 立墙壁` / `48–55 门边短木` / `56–70 铺垫盖` / `71–80 封墙面` | 34=立墙壁/48=门边短木 等按视频帧推定 |
| **屋顶色** | 4 色 `暖橙 e0863c / 青蓝 2f93b8 / 松绿 4fa65b / 莓粉 e07a8f`，默认 1 | 点击左侧色板或 1–4 |
| **计分** | 生火 300 · 钓到 250 · 木屋 500 · 采集 10 / 个（11 个采集点） | 通关最多 1050（+采集） |
| **采集** | 5 树 / 3 石 / 3 草，一次性，各 +1 对应物资 | 与搭屋的套件材料独立计数（套件是固定余量表） |

**数值闭环验证（smoke）**：`37% → 6.1%`（`0.37×0.165`，显示 6%）、8 次交替拉弓满、0.45 s 钻孔满、分次轻吹约 4 s 从 6% 到 100%、1.94 s 搭完 81 件、收线约 1 s 钓到。全部有断言。

---

## 3. 世界与视觉实现（全 unshaded / 程序化）

### 3.1 为什么全 unshaded（GT-R17）
本机 GL Compatibility 下 DirectionalLight3D / 阴影不可靠（见 `docs/workflows` 与 GT-R17 记录）。因此：
- 所有 `StandardMaterial3D`：`shading_mode = UNSHADED`，颜色即最终色（调色板按参考帧取色后原创微调）；
- 地形用 **逐三角顶点色**（含少量面片明暗抖动）→ 低模面片感；
- 假阴影：径向 alpha `QuadMesh` 贴地（`add_shadow_blob`），主角另有跟随的椭圆假影；
- 火/光晕/风痕：加色 `billboard` QuadMesh（`_glow_mat(..., additive=true)`）+ 径向/条纹 `GradientTexture2D`；
- 无 WorldEnvironment / sky（镜头始终俯视，背景=海面）。

### 3.2 地形 + 海水（岸线同源）
- `RING_US`（15 环）× 56 段的径向网格，顶点 `(x,z)` → `u = r / island_radius(θ)`；高度：`u<0.80 → 0.55`（草台）· `0.80–1.02 → 0.55→0`（沙滩）· `>1.02 → 0→−0.9`（水底）。颜色：草（两绿 lerp + 噪声）、到 `u=0.75–0.80` 过渡沙、`0.87+` 湿沙、`>1.02` 水底；3 条 `PATH_SEGS` 到三个站点的沙路（路径距离 < 0.66 混入 `#ecc682`）。
- `shaders/water.gdshader`（spatial, unshaded）：`wpos = (MODEL_MATRIX*VERTEX).xyz` → `θ=atan(z,x)`、`R=island_radius(θ)*1.02`、`d=len−R`：浅青→中青→深青 3 段；两组正弦交织的焦散纹（浅水更强）；两圈摆动白沫带 + 噪声明暗；远处细闪光。**与 `GameSim.island_radius` 完全同公式**，所以岸线与碰撞/高度天然对齐。
- 面数：地形 ~1.5k tris；整场景 7.6k–11.3k tris（见 perf）。

### 3.3 植被 / 道具
- **MultiMesh（各 1 dc）**：草丛（90 实例路径/站点避让后 ~60）、小花（~40）、红蘑菇（6）。网格用 `SurfaceTool` 顶点色自建。
- 圆冠树 5（=采集树）+2 装饰（干 1 + 冠 4 球 + 假影 = 6 dc/棵）；椰树 2；岩石 6；栈桥 7 板 + 8 桩；浮标 1；远处帆船 4（构图）。
- 全部 `cast_shadow = OFF`。

### 3.4 篝火
- 细柴窝：10 根 `_make_box_mesh`（顶点色合并 1 dc）；石圈 9 块；柴堆 5 斜靠 + 3 横（合并 1 dc）；长凳倒木；石圈外圈位置 = 细柴窝 + `(1.5, −0.3)`。
- 火焰：**圆锥**（`CylinderMesh` top≈0.03 底 0.46/0.32/0.19）三层 + 2 侧舌 + 加色 glow（2.7 屏） + 地面光池（平面加色）；每帧 `sin` 抖动 scale（3 个频率）；细柴窝小火按 `heat` 缩放（0.26→1.11）。
- 粒子（`CPUParticles3D`，加色 / 混合 quad + 径向贴图）：火星 14（life 0.9）· 烟 8（life 2.2，preprocess 1.0）· **吹散 burst** 18（one-shot，`world.burst_scatter()` = `restart()`）。
- 风痕：3 条线性渐变加色条（billboard off，手动沿"角色→细柴窝"插值），alpha/长度随 `wind`。
- 单颗火星（step 3 未入干草）：小黄球 + glow；`干草圈` 提示 = HUD 投影 `draw_arc` 脉冲环。

### 3.5 木屋（81 件 = 81 个 MeshInstance3D，阈值 = 件号）
- 顺序搭建：4 边梁 + 6 龙骨(10) → 6×4 地板砖(24) → 后墙 4 + 左墙 3 + 右墙 2(9) → 石基 5 → 前墙 2 + 门柱 2 + 门楣 + 台阶 + 右墙 1(7) → 草绳 1 → 屋顶 前坡 5 + 后坡 5 + 脊瓦 5（`is_roof`，共享 `roof_mat`，改 `roof_color` 即时变色）→ 山墙 6 + 门 + 窗 + 2 角柱(10)。
- 幽灵预览：`house_ghost` 复制下一件的 mesh/transform（微缩放脉动）；烟囱（砖 + 帽）与 `chimney_smoke`、窗内暖光在 `count ≥ 81` 出现。
- 地块底板 + 假影始终可见；`build_count` 在退出/重进后保留。

### 3.6 钓鱼区
- 栈桥 7 板（`z=9.6..12.7`，顶面 y=0.12）+ 8 桩；浮漂（红球+白球+细杆）在 `(1.0, 0, 15.0)`；5 条小丑鱼样式的鱼绕 `(1.0, 15.0)` 椭圆轨道（半径 1.15–2.8，速度 0.5–0.78 rad/s，朝向切线，尾摆 `rotation.z`）；鱼线用 `ImmediateMesh` 每帧画 2 段折线（竿尖→中点→浮漂）。
- 浮漂随 `fish_state` 做不同 bob（试探快抖、咬钩下沉 −0.11、收线抖）；气泡 `…` / `!` 与白圈由 HUD 用 `cam.unproject_position(float_world_pos)` 投影绘制（2D 更清晰、字体一致）。

### 3.7 主角（原创）
- 草帽（帽檐 `CylinderMesh` r0.5 + 锥顶 + 青绿帽带）+ 奶白上衣 + 橄榄绿背带裤 + 小背包/铺盖卷 + 腮红；腿/臂以 Node3D 为枢轴做摆动。
- 姿态：PLAY 走步摆（`bob_phase` 由 sim 累积：上下 0.085 + 腿 ±0.62 rad）；FIRE 俯身/拉弓/吹气；FISH 持竿（`rod` 仅此模式可见，`rod_tip` 给鱼线）；BUILD 锤击（`hammering` 时 22 rad/s 摆臂）；WIN 举手蹦。
- 朝向 `rotation.y = atan2(facing.x, facing.y)`（模型正面 +Z）；模式切换瞬间吸附到站位。

### 3.8 HUD（单 Control `_draw`，约 60 个绘制项）
- 结构参考视频的信息层级（**版式/文案/配色为原创**）：左上 `✦ 星火暖屿 / 环节` 深色胶囊（小游戏时上方多一个 `← 退出/收竿`）；顶中：5 步胶囊条（✓ 已完成青绿 / 当前金色描边 / 待办深色）、`N / 81 阶段` 进度胶囊、`10:58 白天` 时钟（每 5 s 走 1 分钟）；右上 资源胶囊 / `收回鱼线` / `?`。
- 底部操作卡（米色 `#f7e8c8` + 棕描边 3px + 圆角 20 + 假投影）：进度条 + 百分比 + 风力条（安全区绿 / 红区 + 白色游标）/ 张力条（绿→黄→红三区 + 游标）+ 提示语 + 右侧大按钮（绿 / 黄随状态切换）。
- 吹火：右侧大号 `%`（84 px 青柠 `#c9f136` + 深色描边 + 下划线）。吹散瞬间全屏红闪（`scatter_flash`）。
- PLAY 底部活动任务卡（3 行 + ✓ + 已完成 N/3）；3D 世界内 `E 生火/钓鱼/搭建木屋/采集` 投影提示；BUILD 左 `屋顶` 4 色板 + 底部提示胶囊 + 3 张材料卡（余量实时）。
- WIN：右半米色卡（左半留给木屋 rotate 镜头）+ 任务 ✓ + 用时/得分/统计 + `再来一局 (R)`。
- PAUSE（`?` 也打开）：操作 + 核心手感参数（数值与常量同步）。
- 字体：`SystemFont`（sans 400/700 + serif 700 标题）；`MOUSE_FILTER_IGNORE` 让鼠标事件落到 `main._unhandled_input` 做命中测试（`_reg_*` 由 `_draw` 每帧刷新）。

### 3.9 相机（6 套，指数平滑 `k = 1 − exp(−dt·rate)`；切换后 0.6s 内 rate≥6.5）
| 模式 | 目标 | 机位偏移 | FOV |
| --- | --- | --- | --- |
| TITLE | (0, 0.2, 0.4) | 绕岛轨道 r=10.8 · y=16.4（`_t·0.05 rad/s`） | 36 |
| PLAY | 玩家 (x, 0.75, z−0.3) | +(0, 12.0, 8.6) | 34 |
| FIRE | 篝火 +(0.55, 0.8, −0.1) | +(0, 7.2, 6.2) | 33 |
| FISH | (1.0, 0.2, 14.35) | +(0, 10.4, 5.6) | 33 |
| BUILD | 木屋 +(−0.1, 1.95, −0.1) | +(−0.3, 10.2, 9.6) | 33 |
| WIN | 木屋 +(2.5, 1.85, 0)（把木屋推到左半屏） | 绕目标 r=9.4 · y=6.8（0.13 rad/s） | 34 |

切镜（进入 FIRE/FISH/BUILD 时）HUD 画 0.22 s 暖白闪；`scatter`/`fire_lit`/`fish_snap` 触发 `_shake`（相机 ±0.10 抖动衰减）。

### 3.10 音效（`sfx.gd`）
- 启动时合成 18 条 `AudioStreamWAV`（16-bit / 22050 Hz / 单声道）：`click / start / step / bow / spark / blow / scatter / lit / nibble / bite / strike / snap / caught / piece / done / win / gather / early`。正弦（可选滑音/谐波）、带通噪声（上升/下降截止）、音符序列；8 个 `AudioStreamPlayer` 轮转；`play(name, pitch, vol_db)`。
- 总合成量 < 2 s 音频（≈ 4 万采样），`_ready` 时一次生成。

---

## 4. 输入映射

| 输入 | 语义 |
| --- | --- |
| WASD / 方向键 | PLAY：移动（`Vector2(x, z)`；W=−z） |
| E 边沿 | PLAY：互动；小游戏内等同 action_pressed |
| 空格 / E 按住 / 鼠标按住 | action_held（钻孔 / 吹气 / 收线 / 安放） |
| 空格 / E / 鼠标左键 边沿 | action_pressed（绑绳 / 放火星 / 引火 / 提竿 / 主按钮） |
| A / D（或 ←/→）边沿 | pull_left_pressed / pull_right_pressed（钻木交替） |
| Esc 边沿 | 小游戏中：exit；PLAY：暂停 |
| R 边沿 | 暂停或 WIN：重开 |
| 1–4 | BUILD：屋顶色 |
| 鼠标 | 命中测试：`back`（左上/右上）、`help`（?）、`primary`（大按钮）、`pull_left/right`（A/D 键帽）、`palette:i`、`restart`；其余任意点击 = 主操作（TITLE 开始 / WIN 重开 / 小游戏按住） |

`_gather_input()` 每帧对 14 个键做边沿检测（`_prev_keys`）；`_on_click` 设置一次性点击 flag，在下一帧 `_gather_input()` 中并入 inp 并清空。

---

## 5. 性能（`docs/perf.json`）

口径：真实 GPU（Intel HD Graphics 6000 / OpenGL 4.1 / GL Compatibility），`SubViewport 1280×720`（`own_world_3d`，含 HUD 与全部 3D），vsync off、`Engine.max_fps=0`、预热 60 帧 + 采样 300 帧（`Time.get_ticks_usec` 逐帧），loadavg `{ 3.71 3.59 3.41 }`。**阈值 avg ≥ 30 FPS 且 P95 ≤ 33.3 ms**。

| 用例 | avg FPS | avg ms | P95 ms | P99 ms | max ms | dc | tris | objects |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| title | 152.4 | 6.56 | 9.90 | 10.71 | 11.56 | 128 | 9,217 | 333 |
| overworld（篝火旁 + E 提示） | 138.9 | 7.20 | 9.93 | 10.50 | 11.64 | 129 | 10,239 | 172 |
| fire_blow（37% 吹火） | 135.7 | 7.37 | 10.20 | 12.55 | 19.59 | 107 | 9,047 | 146 |
| fishing（收线 62%） | 127.8 | 7.82 | 11.27 | 17.25 | 18.54 | 92 | 7,592 | 136 |
| build_mid（39/81 立墙壁） | 96.8 | 10.33 | 13.89 | 15.64 | 22.39 | 163 | 11,349 | 213 |
| win（81/81 + 结算覆盖） | 106.2 | 9.41 | 13.20 | 15.68 | 15.71 | 209 | 10,583 | 304 |

- 全部 6/6 通过（余量 3–5×）。最重用例 = WIN（209 dc：81 件木屋 + 烟雾 + 结算 UI）。
- 说明：`fire_blow` 与 `fishing` 由探针每帧 pin 在代表状态（防止状态自然漂移），其余用例靠无输入自然稳定。截图里的瞬时 FPS 不作性能依据。
- **补充：真实窗口口径**（`display/window/dpi/allow_hidpi=false`，窗口 1280×720，屏幕缩放 1.0，vsync=0，60 帧短采样，loadavg ≈ 2.9）：title 39.4 / overworld 36.4 / fire_blow 38.9 / win_full_house 39.1 FPS —— **均 ≥30 FPS**。真实窗口比 SubViewport 少 ~3× 帧率，多出的 ~17–19 ms/帧是本机 macOS OpenGL 窗口呈现（swap）固定开销，不是场景成本；仓库既有项目同口径（`docs/perf.json` 用 SubViewport 1280×720）。若换非 Retina/更快的呈现路径，场景本身有 96.8–152.4 FPS 余量。

---

## 6. 测试 / 工具链

| 文件 | 作用 | 结果 |
| --- | --- | --- |
| `tools/smoke_astra_game.gd` | 纯逻辑 166 项：初始/地图/移动/边界/暂停/重开/采集/站点/5 步生火（含 37→6）/钓鱼（试探-咬钩-收线-断线）/81 件阶段+材料+屋顶色/WIN+restart | `ASTRA_GAME_SMOKE_OK checks=166 failures=0` |
| `tools/compile_shaders.gd` | headless 强制编译 `water.gdshader` | `ASTRA_GAME_SHADERS_OK` |
| `tools/perf_astra_game.gd` | 真实 GPU 6 用例 → `docs/perf.json` | `PERF_ASTRA_GAME_OK` |
| `tools/screenshot_astra_game.gd` | SubViewport 1280×720 真实 GPU，bot 驱动真实流程 → 12 张 | `ASTRA_GAME_SHOTS_OK count=12` |
| `tools/autoplay_bot.gd` | 状态驱动自动通关（标题 0.45s → 生火 6.4s → 钓鱼 3.5s → 搭屋 2.7s → 结算 1.5s） | 14.73 s / 442 帧 @30fps |
| `tools/build_media.sh` | Movie Maker 录 AVI → ffmpeg H.264 MP4（crf 20）+ GIF（800px/10fps/112 色） | MP4 4.6 MB 14.73 s；GIF 5.7 MB |
| `tools/verify.sh` | 导入 → headless 600 → smoke → GPU 启动 → perf → 截图 → 媒体/README 链接自检，写 `docs/verify_summary.txt` | `ALL_PASS` |

复现命令见 `README.md`。

---

## 7. 复用 / 新做

| 项 | 结论 |
| --- | --- |
| `game-tech` 复用 | GT-R17（GL unshaded fallback 思路）· GT-R01/R02（单水面 shader、焦散亮纹思路，代码新写）· GT-T01（门禁/README 媒体） |
| `game-assets` | 未复用（`asset_ids=[]`）；未用共享字体（子集缺字） |
| 真新做 | 纯逻辑 `GameSim`（三小游戏规则/数值的全部原创实现）· 环岛海水 shader（与岛屿半径同源的岸线白沫/焦散）· 程序化地形/植被/篝火/81 件木屋/鱼群/主角 · 单 Control 自绘 HUD（投影提示/风力条/张力条/大号 %/暂停参数面板）· 代码合成音效 · 状态驱动 bot + 截图矩阵 + perf pin 用例 · `verify.sh` |

## 8. 已知限制 / 风险

1. **字体依赖系统**：`SystemFont` 在 macOS 用 PingFang SC / Songti SC；Linux/Windows 上会用各自的 CJK 回退（已列 Microsoft YaHei / Noto Sans CJK SC）。无 CJK 字体的环境会缺字（本机实测正常；未做字体随包分发）。
2. **未覆盖内容**：室内剖面/家具/壁炉/二楼（视频 69–70 s）、拖拽材料到标记的手势、多鱼种、存档、BGM/旁白。见 `docs/复刻来源与效果对照.md` 对照表。
3. **性能口径**：`docs/perf.json` 来自 SubViewport 1280×720（与既有项目一致）；真实窗口 + `--fixed-fps` 录屏的帧率不作为性能口径。loadavg ≈ 2.9 时测得。
4. **GL Compatibility 限制**：无实时阴影/直射光（全 unshaded 风格化替代）；水面为 opaque shader，不做水下折射。
5. **测试边界**：smoke 只测纯逻辑；渲染/投影/点击命中靠 12 张截图 + 录屏目检；未做自动化输入注入的 GUI 点击测试（`_on_click` 逻辑只有代码审查，截图矩阵走的是 bot 而非鼠标）。
6. **系统盘空间**：本机 `df` 只剩 ~500 MiB（与任务无关的既有状况）；`build_media.sh` 录 AVI 约 34 MB 临时文件后立刻删除；录屏前脚本会清掉本地参考帧的拼板缩略图以腾空间。参考帧本身仍在 `/tmp/astra_game_ref/`。
7. **视频里角色/名称的不同**：本项目主角为原创草帽小岛民，标题《星火暖屿》，非视频里的"ASTRA / 荒岛求生"角色与名称。
