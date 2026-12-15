# TECH · 铁穹无垠 · 无限地图机甲巡弋

- 任务：`T-20261215-013`（game-engineer，follow-up 父线程：参考拆解/复刻来源对照文档见 `docs/参考拆解.md`、`docs/复刻来源与效果对照.md`）
- 引擎：Godot **4.6.stable.official.89cea1439** · GL Compatibility（OpenGL 4.1）· 1280×720 · 中文 UI
- 设备：Intel HD Graphics 6000（本机）· vsync off 采样
- 约束：纯代码程序化原创 3D；无外部模型/贴图/音频/字体文件；无第三方运行时库；`asset_ids=[]`

## 1. 文件与职责

| 文件 | 职责 |
| --- | --- |
| `scripts/main.gd` | 主控：状态机（TITLE/PLAYING/PAUSED/GAMEOVER）、玩家移动/加力/喷跳、相机、武器/过热/导弹、敌机数组与 FSM、波次、计分、环门、autoplay、`advance(dt)` 固定步长入口 |
| `scripts/world.gd` | 无限地图：96m 分块（16×16）/ 台地地形 / 确定性结构（环门塔/亭阁/水晶/岩拱/浮岛）/ 全局 3 个 MultiMesh 植被与岩石 / 25 槽流式对象池 / 云海 |
| `scripts/mecha_rig.gd` | 程序化机甲：MeshBuf 拼装部件 + 子节点层级 + `update_pose()` 程序化姿态动画 + 残影剪影网格 |
| `scripts/enemy_view.gd` | 3 类敌机网格（无人机/炮塔/敌机甲）与 MultiMesh 渲染池（16/8/6），逐实例 `INSTANCE_CUSTOM.r` 命中闪白 |
| `scripts/vfx.gd` | 对象池 VFX：玩家弹 64 / 敌弹 64 / 导弹 8 / 粒子 256（单 MultiMesh）/ 伤害数字 24 / 残影 6；全部预分配、热循环零分配 |
| `scripts/hud.gd` | 单 Control 自绘 HUD（1280×720）：标题/战斗 HUD/暂停/损毁/参数面板；`draw_multiline` 合批 + 30Hz 重绘 |
| `scripts/mats.gd` | 共享 ShaderMaterial（world / world_tint / world_flash / glow / glow_flash / particle / cloud / sky）与启动时烘焙的 128×64 云图 |
| `scripts/mesh_buf.gd` | `class_name MeshBuf`：低层程序化网格缓冲（三角形/四边形/盒/柱/锥/棱锥/球/环/八面体，顶点色线性 + 按 hint 自动绕序 + 双表面建 ArrayMesh） |
| `shaders/world.gdshader` | unshaded 自算光照：ambient(hemi) + sun·N·L + rim + 距离雾；`use_tint`（MultiMesh 植被色调）/`use_flash`（敌机闪白）变体共用一个 shader |
| `shaders/glow.gdshader` | 加法发光（翼刃边/能量球/尾焰/环门灯板/水晶），随距离淡出；`use_flash` 变体 |
| `shaders/particle.gdshader` | 粒子/子弹 additive：颜色与 alpha 放 `INSTANCE_CUSTOM` |
| `shaders/sky.gdshader` | 静态天空 shader：渐变 + 太阳 + 2 次采样烘焙云图（`Sky.PROCESS_MODE_QUALITY`，无 TIME） |
| `shaders/cloud_sea.gdshader` | 近似无成本云海平面（3 octave fbm + 距离雾），跟随玩家 XZ，隐藏地形边界 |
| `scenes/main.tscn` | 根 `Node` + `main.gd`；所有节点/材质/UI 在 `_ready()` 代码创建（零 Editor 依赖） |
| `tools/smoke_mecha_infinite.gd` | headless smoke：184 checks |
| `tools/perf_mecha_infinite.gd` | 真实 GPU 性能采样 → `docs/perf.json` |
| `tools/perf_breakdown.gd` | 分项性能探测（HUD/辉光/世界/天空开关对比） |
| `tools/screenshot_mecha_infinite.gd` | 真实 GPU 12 张 1280×720 截图矩阵（SubViewport） |
| `tools/build_media.sh` | AVI（Movie Maker 30fps）→ 15s MP4 + GIF（640px / 8fps / 96 色 ≤8MB） |
| `tools/verify.sh` | 一键验收：导入 → headless 600 → smoke → perf → 截图 |

## 2. 无限地图（流式分块）

- 常量：`CHUNK_SIZE=96m`、`CHUNK_SEG=16`（6m 格）、`VIEW_RADIUS=2`（5×5=25 块，480m 跨度）、`POOL_SIZE=25`、`WORLD_SEED=20261215`。
- 高度函数（确定性，无随机状态）：FastNoiseLite 低频 SIMPLEX_FBM（freq 0.0048, 3 octaves）×34 + 细节噪声 ×4 → 按 `11m` 阶梯量化 `q*11 + 11*smoothstep(0.88,1.0,fr)` + 细节 → `+27`，下限 10。台地顶平、悬崖陡。
- 着色：顶点色线性空间；坡度 `1-n.y` → rock_t `smoothstep(0.12,0.34)`；生物群系噪声（freq 0.0032）`(s-0.10)*4.5` 雪覆盖；细节噪声混合草/岩明暗与条纹；顶部压暗 `0.86..1.06`。
- 结构（按 `MechaWorld.hash2i(cx,cz,salt)` 确定性）：金环塔 30%（石平台+青色发光环+金色主柱+3 金环+青灯）、蓝瓦亭阁 36%（台基+红柱+暖光窗+两层蓝瓦攒尖顶+金顶）、青色水晶簇 42%（六棱锥发光晶 4–6 根+岩座）、岩拱 28%（双柱+横梁+晶石）、每块 1–2 座浮岛（38–58m 高，草/雪顶+岩底+树/晶）。
- 植被：全局 3 个 MultiMesh（针叶树 600 / 阔叶树 400 / 岩石 450 实例容量），按槽位切片写入；无实例时零缩放隐藏。每块最多 20/10/14 个，按坡度/雪线/确定性 hash 过滤。`INSTANCE_CUSTOM.rgb` 做色调变化（`world_tint`），`use_colors=true` 必需（见 §8 坑 1）。
- 流式：`update_streaming(pos, budget=1)`；中心块变化时 `_refresh_plan`：视野外块回收到 `_free_slots`（隐藏 mesh、清 MultiMesh 切片、清特征表、`chunks_recycled_total++`），待建队列按距中心排序；每 2 帧最多建 1 块（`_stream_tick`）。初始/传送 `prime_at()` 一次建满 25 块。
- 有界证据（smoke B 组）：30s 连续飞行（加力+巡航）→ 穿越多块、`chunks_generated +≥10`、`chunks_recycled ≥5`、每帧 `live <= 25`、`pending==0`、节点数 `==85` 恒定、同槽被复用、回到出生点重建后三角面/道具数/签名与初次一致。
- 边界：所有世界 shader 距离雾（`50→210m`，smoothstep）+ 云海平面（跟随玩家，1100m，fog_end 210）+ 天空/地平线同色系；相机 far=700。

## 3. 机甲（程序化模型 / 动画 / 控制 / 相机）

- 模型（`MechaRig`，原点≈躯干中心，-Z 为前）：躯干/头/双肩/背包/尾翼/侧裙甲、双臂（上臂+前臂炮+炮管+发光炮口）、双腿（大腿/膝/小腿/脚/喷口）、4 片翼刃（白板+3 段青色刃边发光）、双推进器+尾焰锥、双发光能量球、2×3 段红色飘带。全部 MeshBuf 顶点色 + 双表面（world / glow）。
- 材质：白 `#e6edf4`、暗蓝灰 `#2b3648`、红 `#c62d28`、金 `#d8a63c`、青发光 `#5fd9ff`（alpha 0.85）、核心 `#b8eeff`、尾焰蓝 `#3f8dff`。
- 程序化动画 `update_pose`：悬浮正弦、速度/加力前倾、转向侧倾、腿部后掠+速度摆动、机翼加力展开、尾焰随油门/加力伸缩抖动、能量球脉动、飘带 3 段链式正弦摆动（`Basis.looking_at(-dir)` 朝后）、开火后坐。
- 移动参数：悬停 4.6m；巡航 16 m/s、加力 32 m/s（耗能 20/s，回复 14/s）、冲刺 46 m/s 0.42s（冷却 1.6s，耗能 14，0.09s 生成 1 个残影，池 6）、喷跳 8m/0.55s（冷却 1.4s，耗能 5）；加速度 58 m/s²；`move_toward` 平滑。
- 相机：追尾，`cam_yaw`/`cam_pitch`（俯仰为相机仰角，鼠标上下改为视野俯仰）；相机位置 = 目标 + dir×12.5，`lerp(dt*9)` 平滑，look = 目标 + 前向×5；FOV 62；cam_shake 衰减；标题状态缓慢环绕（11m）。
- 瞄准：`_update_aim()` 找与相机前向夹角 <~10.9°（dot>0.982）且 <150m 的最近敌机作为准星目标；子弹从左右炮口交替发射，**双炮收敛到锁定敌机中心**（`_aim_point`），无锁定时收敛到相机前方 120m 点。
- HUD：显示速度 = m/s×3.6×5（街机换算，巡航≈288，加力≈576，冲刺≈828 KM/H）；显示海拔 = 3270 + y×6（≈3.35–3.60 km）；航程 = 实际位移累计。

## 4. 战斗

| 项 | 参数 |
| --- | --- |
| 机炮 | 0.085s 间隔（≈11.7 发/s）、单发 7、弹速 115 m/s、寿命 0.95s、命中半径 = 敌半径+0.35（线段扫掠防穿透）；每发 +4.6 热；未开火时 -26/s；100 过热锁死、-16/s 冷却到 35 解除 |
| 导弹 | 右键，弹药 8，冷却 0.85s，2.4s 回补 1 发；初速 36→72 m/s，追踪转向 4.2 rad/s（对 95m 内最近敌机）；命中/命中半径内爆炸：7.5m 半径、45 伤害、大粒子 + 闪光 + 震屏 + hitstop |
| 命中反馈 | hitstop 0.035s（sim dt ×0.08）、命中标记 0.14s、敌机闪白 `e_flash=1` 以 5/s 衰减、4 颗火花粒子、青色伤害数字（导弹橙色/击杀金色 100/150/300） |
| 玩家 | HP 100 + 护盾 60（受击后 3.5s 开始 12/s 回充）+ 能量 100；护盾先吸收；受击红闪 1.0 + 震屏 + 红色伤害数字；HP≤0 → GAMEOVER |
| 无人机 | HP 32、速度 10.5、察觉 48、攻击距 26、CD 1.6、弹速 24、伤害 8、悬停 7m、半径 1.7、100 分 |
| 炮塔 | HP 70、静止、察觉/攻击距 58/40、CD 2.1、弹速 28、伤害 12、悬停 1.25m、半径 2.3、150 分 |
| 敌机甲 | HP 140、速度 7.5、察觉/攻击距 58/34、CD 1.7、弹速 30、伤害 14、悬停 4m、半径 2.7、300 分 |
| 敌机 FSM | `ES_PATROL(0)` 绕锚点慢巡 → 距 <察觉 `ES_ALERT(1)` 0.45s → `ES_CHASE(2)` 追击（保底 0.2s，保证状态可观测/有预警）→ 距 <攻击距 `ES_ATTACK(3)` 绕行+点射（CD 0.35s 起）→ 脱离 1.3× 攻击距回 CHASE |
| 敌弹 | 池 64，寿命 4.5s，命中半径 2.2m，命中后护盾/HP 结算 + 火花 + 红闪；散布 ±0.035（确定性 RNG） |
| 波次 | 第 n 波总数 `min(4+n, 10)`；n≥2 炮塔 `min(1+(n-2)/2, 3)`，n≥3 敌机甲 `min(1+(n-3)/3, 2)`，余为无人机；每 0.55s 刷 1 个（半径 30–44m，地形高度+悬停）；清场 +25 分、2.0s 后下一波；开局 1.2s 后第 1 波 |
| 环门 | `world.nearest_gate(pos, 14)` → 每座一次 +50 分 + 横幅 + 粒子；未访问前 `_gate_visited` 字典按坐标记录；航点每帧指向最近环门（没有则前向 192m 空域信标） |

## 5. 渲染（GL Compatibility / GT-R17 fallback）

- 本机（Intel HD 6000 / GL Compatibility）`DirectionalLight3D`/`OmniLight3D` 直射光与阴影不可用（见 `game-tech/GT-R17`）。因此：
  - 所有世界/机甲/敌机实体用 **unshaded spatial shader** 自算 `ambient(hemi) + sun·N·L + rim + 距离雾`；保留规范 `DirectionalLight3D`（旋转/能量）作为换机/驱动复测入口，不依赖它出图。
  - 发光件用 `blend_add` 加法 shader（顶点色 × alpha × intensity × 距离淡出），HDR 溢出交给 `Environment.glow`（仅 2 个 mip level，阈值 1.0，强度 0.45）。
  - 天空：`sky.gdshader`（渐变 + 太阳 + 2 次采样 128×64 烘焙云图）；`Sky.process_mode=QUALITY`、`radiance_size=128`、**无 TIME** → cubemap 只在启动烘焙一次（避免每帧重烘焙）。
  - 云海：`cloud_sea.gdshader` 平面 1100m，跟随玩家 XZ（y=6），3 octave fbm + 距离雾。
  - 色调映射：ACES，exposure 1.05。
- 顶点色空间：`MeshBuf.lin("#hex")` 先 `srgb_to_linear()`；shader 颜色 uniform 用 `source_color` 由引擎转换。
- 雾：所有世界 shader 统一 `fog_start=50, fog_end=210` smoothstep 到雾色 `#c4daec`；发光/粒子 `fog_end=200`。

## 6. 性能（实测 + 迭代）

采样口径：SubViewport **1280×720**（含 HUD）/ vsync off / `Engine.max_fps=0` / 预热 90 帧 + 采样 480 帧（8s）/ 记录 `docs/perf.json` / loadavg `4.16 4.98 4.49`（共享机）。

| 场景 | FPS | avg ms | P95 | P99 | max | 1% low | dc avg/max | tris | nodes |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 标题待机 | **109.0** | 9.17 | **14.65** | 18.09 | 26.23 | 55.3 | 88.5 / 89 | 58,283 | 85 |
| autoplay 战斗 | **79.1** | 12.64 | **22.52** | 26.55 | 162.04 | 37.7 | 125.0 / 134 | 59,996 | 85 |

- 硬线：avg ≥30 FPS、P95 ≤33.3ms → **PASS**（`PERF_MECHA_INFINITE_OK`）。另一次采样：autoplay 86.6 FPS / P95 17.50ms / P99 22.35ms / max 108.5ms。
- 分项测量（autoplay，150 帧，`tools/perf_breakdown.gd`）：

| 配置 | avg ms | FPS | dc |
| --- | ---: | ---: | ---: |
| 优化前基线（fbm 天空 + 旧 HUD + 7 level glow） | 25.55 | 39.1 | 152–166 |
| 优化前 关 HUD | 19.94 | 50.1 | 61 |
| 优化后基线 | **9.94** | **100.6** | 122 |
| 优化后 关 HUD | 7.99 | 125.2 | 65 |
| 优化后 关辉光 | 7.75 | 129.0 | 125 |
| 优化后 关 HUD+辉光 | 5.25 | 190.4 | 63 |
| 优化后 再关世界 | 4.40 | 227.1 | 35 |

- 关键优化与收益（按贡献）：
  1. **天空**：云层从每像素 2×4 octave fbm → 启动烘焙 128×64 可平铺云图 + `Sky.PROCESS_MODE_QUALITY` + 去掉 TIME（原来 TIME 触发 sky cubemap 每帧重烘焙）→ ~25.55→15.85ms（-9.7ms）。
  2. **HUD**：105 → ~60 个 draw 命令（`draw_multiline` 合并刻度/图标圆环/准星/弹药/速度条/雷达菱形；去掉描边与重复阴影；伤害数字单次绘制）+ 30Hz 重绘 → HUD 成本 ~8ms→~2ms，dc 166→122。
  3. **地形构建**：扩展 18×18 高度网格 + 邻点差分法线（噪声调用 -4.5×）；道具坡度用 2 次采样近似；环门 Torus 降段（14×4 等）；建块 7.8→更低，流式改为每 2 帧 1 块。
  4. **辉光**：7 个 mip level → 只开 level 1/2 → 辉光成本 ~4.4ms→~2.2ms。
  5. MultiMesh/对象池/扁平数组：固定 85 节点；植被 3 dc 全局；弹/粒子各 1 dc；敌机 3 类型各 1 dc（2 surface）。
- 节点数恒定 85（含 World 25 块 + 3 MultiMesh + 云海、Mecha ~20、EnemyView 3、Vfx 4+6、Camera/WorldEnvironment/Sun/HUD 等）。
- 静态内存峰值 186 MB（含引擎与渲染缓存）；autoplay 8s 内无增长性泄漏。

## 7. 测试

- `tools/smoke_mecha_infinite.gd`（headless，固定步长 1/60 直接驱动 `advance`）：**184 checks / 0 failures**，末行 `MECHA_INFINITE_SMOKE_OK checks=184 failures=0`。分组：
  - A 引导/世界查询/确定性/池容量（24 项）
  - B 流式无限/回收/节点恒定/重建同签名（15 项）
  - C 移动/转向/相机/罗盘/加力冲刺/残影/冷却/喷跳/能量（29 项）
  - D 机炮/过热/命中反馈/击杀计分/导弹追踪爆炸/冷却/弹药回补（30 项）
  - E 敌机 FSM（巡逻→警觉→追击→攻击）/敌弹/护盾/炮塔静止/敌机甲/死亡重开/暂停恢复/波次 1→2→3/环门 +50（44 项）
  - F 对象池上限/粒子复用/HUD 数值/autoplay 12s + 10s（wave 2、kills、boost、ghost、missile、chunks 有界、节点恒定）（~30 项）
- headless 600 帧：0 ERROR / 0 SCRIPT ERROR / 0 SHADER ERROR。
- 真实 GPU：`screenshot_mecha_infinite.gd` → 12 张 1280×720（`MECHA_INFINITE_SHOTS_OK n=12`）；Movie Maker 450 帧（15.0s）autoplay 0 ERROR；MP4 13MB / GIF 6.9MB。
- `tools/verify.sh` → `ALL_PASS`。

## 8. 坑 / 限制

1. **MultiMesh 必须 `use_colors=true`（且要在 `instance_count` 之前设置）+ 每实例白 `set_instance_color`**：Godot 4.6 中 `use_colors=false` 时 spatial shader 的 `COLOR` 被乘成 0 → 所有 MultiMesh 纯黑（本作植被/敌机/子弹曾全黑）；`use_colors` 只能在 `instance_count==0` 时切换（"Instance count must be 0 to toggle whether colors are used"）。
2. **Sky shader 里用 TIME 会触发 radiance cubemap 每帧重烘焙**：Intel HD 6000 上 fbm 天空约 10–13ms/帧；改为静态 shader + 烘焙纹理 + `PROCESS_MODE_QUALITY` 后 ~0.1ms。
3. **HUD 自绘的 draw 命令数=dc**：draw_string/draw_arc/draw_rect 各占命令；`draw_multiline` 合并零散线段效果显著；`draw_multiline` 传空数组会刷 ERROR（已加 `_mline` 守卫）。
4. **双炮散射/收敛**：子弹从炮口（距相机轴 ~3m 低/1m 侧）沿相机前向发射会在中距离打低 2–3m；必须让子弹收敛到准星锁定目标（`_aim_point`）。
5. **FSM 状态可观测**：ALERT 结束同帧 CHASE→ATTACK 会让 CHASE 从未写入 `e_state`（smoke 抓不到、玩家也看不到预警）；给 CHASE 加 0.2s 保底。
6. **hitstop_t 负值**：递减时需 `maxf(0,...)`，否则 `hitstop_t >= 0` 断言失败。
7. **分块构建 hitch**：每块约 3.6–16ms（GDScript 构建 + GPU 上传）；流式每 2 帧 1 块，P99 26.55ms 但偶发单帧 162ms（共享机 loadavg 4+ 时）。改进方向：把地形 Build 拆帧、或缓存分块签名。**未做**。
8. **相机/植被遮挡**：相机是纯追尾无遮挡避让，偶尔会被近处树/门柱/浮岛挡住（见视频 9s/13s）。**已知未修**。
9. **没有音频**：规格要求无外部音频文件，未做程序化音效。
10. **字体**：使用 SystemFont 运行时回退（中文显示正常）；不同 OS 字体可能轻微变化；未打包字体文件（满足"无外部资源"）。
11. **截图/视频里的 FPS 读数**：SubViewport 手动步进截图时 FPS 读数无意义（参数面板中会显示 4–6），性能结论以 `docs/perf.json` 的独立 probe 为准。
12. **参考视频是纯飞行探索**（无战斗/敌机）；本项目按任务规格新增原创战斗/敌机/波次/计分，属于改编而非 1:1。

## 9. 复用与新做

- **复用（tech_refs）**：
  - `game-tech/SOLUTIONS/gameplay/G01-swarm-3000-units.md`（T-20261126-017/026）：扁平 `Packed*Array` + 连续缓冲 + MultiMesh 单 draw call + 对象池 + 固定节点思路。本作：子弹/粒子/敌机/植被全用 MultiMesh 池；数组预分配；节点数固定 85。
  - `game-tech/SOLUTIONS/rendering/R17-godot-gl-ten-layer-lighting-fallbacks.md`（T-20261205-001）：本机 GL Compatibility 直射光/阴影/SSAO 失效 → 全材质 unshaded 自算 `ambient + N·L + rim` + shader 内距离雾 + 保留规范光源节点。本作完全采用该 fallback；天空改烘焙纹理（新）。
- **新做（原创）**：
  - 96m 分块台地噪声 + 阶梯化悬崖 + 生物群系顶点色 + 确定性特征/浮岛/植被分布 + 25 槽流式回收；
  - 白/红/青翼刃机甲程序化模型与姿态动画、双炮收敛瞄准、加力残影、喷跳；
  - 机炮过热/追踪导弹/命中反馈/三种敌机 FSM/波次/环门/计分；
  - 单 Control 自绘 HUD + 雷达 + 标题/暂停/损毁/参数面板 + 30Hz 重绘与 draw_multiline 批处理；
  - 启动烘焙 128×64 可平铺云图 + 静态 Q 档 sky（性能关键）；
  - autoplay 自动演示 + 12 张截图矩阵 + 184 项 smoke + perf/breakdown 工具。
- **asset_ids**：`[]`（无外部资产/模型/贴图/音频；全程序化原创）。
- **active skills（实际使用）**：`gamedev-router`（路由）→ `godot-3d-essentials`、`godot-shaders`、`performance-optimization`（均读了 SKILL.md；并用 `godot-gdscript-headless-testing` 的 SceneTree smoke 口径）。

## 10. 已知风险 / 未评估

- 未做独立 QA / 美术复评（本任务只有 engineer 实现）；按 playbook 应后续派 QA 与美术复评。
- 未做真实玩家盲测/手感评审；数值（敌机 HP/伤害/波次）为单轮调参。
- 未做 1920×1080 性能采样（任务目标 1280×720）。
- 未做窗口拉伸下的 HUD 适配测试（逻辑画布 1280×720 `canvas_items` 拉伸；SubViewport 采样为 1280×720）。
- 相机遮挡、单帧 162ms 建块 hitch、系统字体差异：见 §8。
