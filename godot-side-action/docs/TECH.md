# TECH · 赤绫行（Crimson Ribbon）

> 任务：`T-20261215-003` · 参考视频：B 站 `BV1gcC2z3Ej8`（`gpt6.3制作的2D横版动作演示，丝滑无比`，UP 秋月白开水，45.80 s）
> 引擎：Godot **4.6 stable** · **GL Compatibility** · 1280×720 逻辑 · 无第三方运行时依赖
> 资产：**全部原创**（运行时矢量绘制 + 姿势骨骼补间 + 程序化背景/特效/UI）；`asset_ids = []`
> 复用：`docs/game-feel-hit-impact-playbook.md`（九层打击感与参数区间）、`godot-dream-parry/docs/TECH.md`（项目组织/验收工具/截图-录像口径）、`godot-astra-vfx`（Movie Maker → ffmpeg MP4/GIF 管线、SceneTree 探针口径）、`.claude/skills/{godot-2d-movement,godot-gdscript,game-feel}`（见 §2）

## 1. 范围与 IP 边界

| 项 | 内容 |
| --- | --- |
| 本任务 | 把参考视频的「2D 横版动作演出语言」做成可玩 vertical slice：移动/跳跃/冲刺、四段连段 + 挑空 + 空斩 + 重击/下劈 + 奥义、三类敌人 FSM、分层打击反馈、三段式卷轴场景、中文 HUD、自动演示 |
| 只借鉴抽象 | 2D 横版构图（主角左/敌右）、轻-轻-挑空-空连-终结的节奏、月牙弧/冲击帧/蓄力+形态化终结技/浮空连打/残影/落地扬尘的演出套路；四段主题色氛围（白日暖米 / 暮蓝 / 月夜青蓝 / 落日橙红） |
| 未使用 | 参考视频帧/音频/BGM（仅本地 `/tmp/side_action_ref/` 分析，不入库）、任何外部图片/模型/字体文件/付费素材/CDN、第三方游戏角色/名称/Logo/文案 |
| 引擎例外 | 无（任务指定 Godot 4.6 + GL Compatibility） |
| 平台 | Intel Mac / Intel HD Graphics 6000 / OpenGL 4.1 Compatibility；换机需复测 |

## 2. 复用与本任务新增

| 类别 | 内容 |
| --- | --- |
| `tech_refs`（方法论/文档） | `docs/game-feel-hit-impact-playbook.md`：hitstop 分级（轻 33–67 / 中 67–117 / 重 133–217 / 终结 200–333ms，封顶 0.33s）、闪白 1–6 帧、击退/硬直/输入缓冲/取消窗/相机 trauma² 参数；`godot-dream-parry/docs/TECH.md`：SceneTree 验收工具（smoke/screenshot/capture/perf）与「逻辑显式计时 + 动画只做表现」；`godot-astra-vfx/tools/*`：Movie Maker `--fixed-fps 30 --write-movie` + ffmpeg 编码 MP4/GIF 与 `perf.json` 采样写法 |
| active skills（gamedev-router 选 3） | `godot-2d-movement`（速度驱动、固定物理步、落点/地板状态在移动后读取、headless 行为验证）；`godot-gdscript`（静态类型、避免 Variant 推断、先 `--editor --quit` 注册 class_name）；`game-feel`（trauma² 震屏、真实时间衰减、hitstop 不叠乘、输入缓冲用真实/独立计时、可回归的数值） |
| 真新做（原创） | 11 个脚本：`side_data`（参数表）/`side_pose`（FK + 关键姿势 + 补间）/`side_art`（主角/两种石傀/灯符灵矢量绘制）/`side_batch`（2D 三角形批处理）/`side_player`（FSM + 手感动力学 + 连段/取消/缓冲/奥义）/`side_enemy`（三类敌人 FSM）/`side_fx`（弧/火花/环/残影/拖尾/冲击帧/伤害数字）/`side_backdrop`（三主题视差背景）/`side_stage`（地面/平台/装饰）/`side_camera`（跟随+lookahead+震屏+推近）/`side_hud`（中文 HUD）/`side_autopilot` + `demo_recorder`；全部角色/敌人/背景/特效/文案；smoke(208 checks)/screenshot(14)/perf/demo/verify 工具；文档 |

## 3. 文件职责

| 文件 | 职责 |
| --- | --- |
| `scripts/side_data.gd` | 全部常量与数值表：世界尺寸/区域/平台/刷怪、玩家常量、招式表（9 条）、敌人表（3 类）、色板 |
| `scripts/side_pose.gd` | 姿势系统：15 通道关键姿势 → 平滑补间（smooth/linear/out/in）→ FK（髋/肩/头/双肘手/双膝踝/剑向）；主角 17 套动画 + 敌人 7 套；提供 `sample_hero/sample_enemy/fk` |
| `scripts/side_art.gd` | 原创矢量绘制：主角「绯影」（白鬓/红绫/深蓝外套/金边/青刃）、青岩傀/玄岩傀（岩块+角+金裂纹+血条）、灯符灵（纸灯+符纹+环绕符纸）；围巾用世界局部点列画成渐隐缎带 |
| `scripts/side_batch.gd` | 2D 三角形批处理：多边形（`Geometry2D.triangulate_polygon`）/渐变多边形/圆/弧/线/折线 → 单次 `canvas_item_add_triangle_array`；提供 `draw_*` 兼容适配层 |
| `scripts/side_player.gd` | 玩家状态机（14 状态）+ 移动/跳跃/冲刺/连段/取消/缓冲/奥义/受击/死亡复活 + 围巾 verlet + 刀光拖尾发射 |
| `scripts/side_enemy.gd` | 敌人 FSM：idle/patrol/chase/windup/attack/recover/hitstun/air/stagger/dead；精英韧性/震波；灯符灵投射物发射 |
| `scripts/side_fx.gd` | 数组式 VFX：月牙弧、火花、冲击星、扩散环、残影、刀光拖尾、冲击帧速度线、伤害数字（由 HUD 绘制）；固定种子 RNG |
| `scripts/side_camera.gd` | Camera2D：指数平滑跟随 + 朝向/速度前瞻 76 px + 边界夹取 + trauma² 正弦叠加震屏（衰减 2.0/s）+ 推近 punch |
| `scripts/side_backdrop.gd` | 屏幕空间三主题背景：渐变天空/云/山脊/楼阁/红枫/满月/落日/湖面反光/星/飘叶；按镜头 x 交叉淡入 |
| `scripts/side_stage.gd` | 世界空间地面带（50 px 分片混色 + 150 px 细节）、5 个单向平台、石灯/岩石装饰 |
| `scripts/side_hud.gd` | 中文 HUD（SystemFont，不打包字体）：血条/能量/连击/横幅/提示/击破/伤害数字/闪白/受击红晕/暂停/重整旗鼓 |
| `scripts/side_autopilot.gd` | 自动演示机器人（与手动输入同接口） |
| `scripts/side_game.gd` | 主控：建场、输入映射、hitstop、命中/受击/投射物结算、区域横幅、自动演示切换、暂停/重置、`snapshot()`/调试 API、`_draw` 画符纸弹 |
| `scripts/demo_recorder.gd` + `scenes/demo.tscn` | Movie Maker 14 s 录像场景（30 fps 输出，每帧 2×1/60 逻辑步，autopilot 驱动） |
| `tools/smoke_side_action.gd` | headless 冒烟 208 checks |
| `tools/screenshot_side_action.gd` | 真实 GPU 1280×720 截图 14 张（固定步摆拍，含顿帧瞬间） |
| `tools/perf_side_action.gd` | 真实 GPU 性能探针（固定步 60 Hz + 渲染，写 `docs/perf.json`） |
| `tools/build_media.sh` | Movie Maker → ffmpeg MP4/GIF（14 s） |
| `tools/verify.sh` | 一键验收（导入/600 帧/smoke/截图/媒体/perf） |
| `docs/` | 参考拆解 / 复刻来源与效果对照 / TECH / 迭代记录 / perf.json / shots(14) / media(MP4+GIF) / agency |

## 4. 世界 / 关卡

- 逻辑分辨率 1280×720；世界宽 **4200**，地面线 **y = 540**；玩家出生 `x = 220`。
- 三主题区域（按 x 切换，背景 300 px 交叉淡入；地面 300 px 调色板混色）：

| 区域 | x 范围 | 名称 | 配色（地面/天空） | 敌人 |
| --- | --- | --- | --- | --- |
| 0 | 0–1500 | 岚山 · 秋 | 暖砂岩 `#c79e6e` / 蓝灰到米色渐变、云海、悬崖楼阁、秋枫 | 青岩傀 ×1、灯符灵 ×1 |
| 1 | 1500–3000 | 镜湖 · 月 | 青蓝水台 `#2b5f72` / 深蓝夜空、满月、红枫、湖面反光 | 青岩傀 ×2、灯符灵 ×2（含 2660） |
| 2 | 3000–4200 | 暮寺 · 落霞 | 深紫石板 `#40304d` + 金线 `#ebba66` / 紫红到橙黄渐变、落日、塔楼剪影 | 玄岩傀 ×1、灯符灵 ×1、青岩傀 ×1 |

- 刷怪 8 只：`brute@800, wisp@1250, brute@1850, brute@2330, wisp@2660, elite@3330, wisp@3660, brute@3890`。
- 单向平台 5 个（顶部 y / 宽）：`(900,428,210) (1720,420,230) (2320,392,200) (3100,420,240) (3600,400,220)`；玩家下落判定「上一帧在平台顶上方、当前帧越过」→ 落地；从下往上穿过；走出边缘进入 FALL 并获得土狼时间。

## 5. 玩家 FSM 与手感

状态：`IDLE / RUN / TURN / JUMP / FALL / LAND / DASH / ATTACK / AIR_ATTACK / HEAVY / PLUNGE / ULT / HURT / DEAD`。逻辑在 `advance(dt)` 以显式计时推进（headless 可固定步复现），动画只读状态采样姿势。

| 参数 | 值 | 参数 | 值 |
| --- | --- | --- | --- |
| HP / 能量 | 100 / 0–100（初始 40） | 连击超时 | 2.0 s |
| 跑速 / 加速 / 减速 | 380 / 2600 / 3400 px/s² | 转身 | 0.09 s，减速 4300 px/s² |
| 跳跃初速 / 重力 / 下落上限 | −760 / 2100 / 1080 | 松键截断 / 土狼 / 跳跃缓冲 / 落地 | −260 / 0.09 s / 0.12 s / 0.10 s |
| 冲刺速度 / 时长 | 920 px/s / 0.22 s | 无敌帧 / 冷却 | 0.18 s / 0.55 s |
| 输入缓冲 | 0.15 s（跳跃 0.12 s） | 受击硬直 / 无敌 | 0.28 s / 0.70 s |
| 死亡复活 | 1.20 s 后回出生点 | 复活无敌 | 1.0 s |

### 招式表（`SideData.ATTACKS`）

| key | 名称 | 总时长 | 判定窗 | 伤害 | 击退 / 挑空 | hitstop | 能量 | 续接 / 取消 | 范围 |
| --- | --- | ---: | --- | ---: | --- | ---: | ---: | --- | --- |
| `atk1` | 绯斩·一 | 0.30 | 0.06–0.13 | 12 | 200 / — | 0.045 | +8 | 0.15 / 0.19 | 前 108 × 高 138 |
| `atk2` | 绯斩·二 | 0.30 | 0.06–0.13 | 14 | 230 / — | 0.055 | +8 | 0.15 / 0.19 | 前 112 × 高 142 |
| `atk3` | 挑月·三 | 0.38 | 0.08–0.16 | 18 | 130 / **−560** | 0.085 | +10 | 0.21 / 0.25 | 前 112 × 高 178 |
| `atk4` | 落星·四 | 0.46 | 0.11–0.22 | 26 | 520 / −200 | 0.140 | +12 | — / 0.34 | 前 128 后 22 × 高 172 |
| `air_atk` | 空斩 | 0.28 | 0.05–0.12 | 14 | 150 / −80 | 0.050 | +6 | 0.13 / 0.17（最多 2 连） | 前 114 × 高 152 |
| `heavy` | 崩山 | 0.58 | 0.23–0.33 | 34 | 620 / −260 | 0.180 | +16 | — / 0.42 | 前 152 后 14 × 高 186 |
| `plunge` | 坠星 | 0.24（落地后） | 落地 AoE | 30 | 480 / −240 | 0.170 | +12 | — / 0.16 | 半径 140 |
| `ult_tick` | 绯月·千鸟 | 0.12 | 每次 tick | 16 | 100 / −140 | 0.030 | 0 | — | 半径 320（5 次：0.28/0.40/0.52/0.64/0.76 s） |
| `ult_final` | 终结一击 | 0.12 | 0.94 s 触发 | 46 | 700 / −420 | **0.330** | 0 | — | 半径 380 |

- 连段规则：轻击在 `state_t >= chain` 且 `light_buffer > 0` 时立刻起下一段；在 `state_t >= cancel` 可被冲刺 / 跳跃 / 重击 / 轻击（重新起手）取消；重击命中/落地触发推近与震屏。
- 奥义：`I` 且 `energy >= 100` → 扣 100、1.35 s 全程无敌（无敌 1.22 s）、暗场、5 段 tick + 终结；结束后回到 IDLE/FALL。
- 冲刺：启动帧即无敌（0.18 s），每 0.035 s 生成残影（0.20 s 淡出）；0.12 s 后可取消为轻击/重击。
- 连段计数：每次命中 `combo += 1`，2.0 s 无命中归零；`max_combo` 保留；玩家受击清零。
- 能量：命中 +6~+16、击破敌人 +8~+20；封顶 100。

## 6. 敌人 FSM 与数值

| 敌人 | HP | 速度 / 巡逻 | 索敌 | 攻击 | 起手 / 判定 / 收招 | 伤害 / 击退 | 备注 |
| --- | ---: | --- | ---: | --- | --- | --- | --- |
| 青岩傀 brute | 110 | 115 / 50 ±150 | 540 | 砸击（前 132 × 高 130） | 0.55 / 0.12 / 0.55 s | 12 / 360 | 任意命中 → hitstun；挑空 → air → 落地再硬直 0.22 s |
| 灯符灵 wisp | 44 | 85 / 35 ±110 | 640 | 符纸弹（330 px/s，寿命 3.2 s，半径 13） | 0.50 / 0.05 / 1.10 s | 8 / 220 | 悬浮 132 px，保持 250 px 距离；受击仅硬直不浮空 |
| 玄岩傀 elite | 230 | 90 / 40 ±130 | 620 | 重砸（前 182 × 高 165）+ 震波半径 170 | 0.72 / 0.14 / 0.70 s | 18 / 440 | 韧性 70（轻击不硬直，累积破韧 → 0.9 s 失衡）；击退 ×0.5、硬直 ×0.55 |

- 通用：起手时在命中方向生成预警环；攻击判定在 active 窗首帧一次性结算（`get_active_attack` + `mark_attack_checked`）；死亡后 0.85 s 淡出并移出数组。
- 受击返回 `{damage, killed, staggered}`；`hitstun_scale` / `kb_scale` 按敌人类型缩放；浮空 `launch < 0` 进入 `air`，重力 1900。

## 7. 打击感实现（九层 → 代码）

| 层 | 实现 | 参数 |
| --- | --- | --- |
| 接触判定 | 玩家招式在 `hit_start` 时入队一次 `{id, key, data, anchor, facing, radial, radius}`；`SideGame._resolve_player_hits` 用 AABB（或 radial）结算，每个 request 每个敌人至多命中一次；空挥不触发 | 判定框与数据表同源（`_attack_box`） |
| hitstop | `SideGame.hitstop_left = max(hitstop_left, min(ms, 0.333))`；>0 时 `advance` 冻结玩家/敌人/投射物/FX，仅继续相机、HUD、背景环境；不叠乘 | 45 / 55 / 85 / 140 / 180 / 170 / 33×tick / **330 ms**；受击 100 ms；爆气落地 50 ms |
| 受击反应 | `take_hit` 立即设置 hitstun / air / stagger / dead、击退速度（方向=命中方向或 radial 取相对方向）、闪白 0.12 s；精英霸体与韧性 | 上表；敌人闪白至多白化 80% |
| 命中特效 | `SideFx.spawn_hit`：冲击星（0.13 s）+ 扩散环（0.20 s）+ 火花 11/22 条（0.18–0.40 s，重力 620，拖尾）+ 额外白色火花；斩击月牙弧采样 18 段（外亮内暗双色、0.17–0.40 s，扇扫逐帧显现）；刀光拖尾 0.22 s；冲击帧 18 条放射线 0.18 s | 见 `side_fx.gd` |
| 伤害数字 | `fx.numbers` 池，HUD 逐帧换算到屏幕坐标绘制（描边粗体，重击金色加大，0.75/0.90 s，上浮减速 + 出场放大） | 位置交错避免重叠（`stagger`） |
| 相机 | `SideCamera`：指数平滑（k=6.5/s）、前瞻 `facing*76 + vx*0.09`、夹取在 `[640, 3560]`；`trauma²` 震屏（最大 26×18 px，衰减 2.0/s，双频正弦叠加非随机）；`punch_zoom`（重击 +0.03 / 奥义 +0.05~0.08，指数回落）；hitstop 期间相机照常推进 | playbook 参考：重击 1.0–1.6% 视口 ≈ 7–11 px（重击 trauma 0.5 → 26·0.25 ≈ 6.5 px） |
| 闪白/暗场 | HUD：`flash`（奥义终结 0.30，衰减 3/s，封顶 0.55）；`hurt` 受击红晕（四边 + 全屏轻红）；`ult_dim` 奥义暗场 0.44 alpha（1/0.85 ≈ 0.76 s 衰减） | 无 >3 Hz 闪烁 |
| 余韵/收招 | 各招式 `dur` 后回 IDLE；`cancel` 窗口允许取消；奥义、重击后摇可被取消；落地/死亡/击破生成尘土与环 | — |
| 连击/UI | HUD 右上连击数（≥2 显示，命中时 `combo_pop` 弹大）；右下击破进度、最高连击、用时 | 连击 1.5–2.5 s 超时（取 2.0 s） |

## 8. 姿势动画系统（程序化骨骼分段补间）

- 参考视频简介称「纯序列帧生成的动作」；本项目用**程序化骨骼 + 关键姿势补间**达到同样的连续感，同时避免逐帧贴图资产：
  - 15 个通道：`hip_h / hip_x / torso / head / spin / squash / arm_fu / arm_ff / arm_bu / arm_bf / leg_ft / leg_fs / leg_bt / leg_bs / blade`。
  - 约定：`limb_dir(deg) = (sin, cos)`（0°=正下，90°=正前，180°=正上）；躯干 `torso` 为前倾角；手臂角相对躯干，腿相对竖直向下；`spin` 绕髋整体旋转（回旋斩/倒地），`squash` 以脚底为中心 Y 缩放（落地压缩/起跳拉伸）。
  - 插值：每段关键帧可指定 `smooth / linear / out / in` 缓动；所有通道连续插值（无跳帧），循环动画（idle 2.4 s / run 0.46 s / fall 0.36 s）用 `fposmod` 无缝循环。
  - 主角动画 17 套：`idle/run/turn/jump/fall/land/dash/atk1..4/air_atk/heavy/plunge/ult/hurt/dead`；时长与 `ATTACKS` 对齐（smoke 校验）。`run` 相位按 `|vx|/380` 缩放，落地/受击有 squash。
  - 围巾：9 节 verlet 链（阻尼 0.86、重力 520、风流、2 次距离约束，间距 9.5 px），锚点取头部后方；`_draw_scarf` 逐段画线+圆帽（避免凹多边形三角化失败）。
  - 刀光拖尾：攻击命中窗后每帧取 `SideArt.hero_blade_tip_local` 世界坐标入列，0.22 s 线性淡出。
  - 残影：冲刺 / 奥义把当前姿势 + 围巾点列快照进 `fx.afterimages`，用 `ghost` 单色模式重绘 `SideArt.draw_hero`。
- 敌人：青岩傀/玄岩傀共用同一 FK（不同骨架比例），动画 `idle/walk/windup/slam/hitstun/air/stagger/dead`；`windup` 归一化到 0–1 以匹配各自起手时长。灯符灵为独立矢量绘制（纸灯/符带/芯火/环绕符纸/蓄力环）。

## 9. 渲染批处理与性能

- **问题**：初版所有矢量形状直接调 `draw_colored_polygon / draw_polyline / draw_circle`，每个命令变成独立 draw call：idle 471 dc / 1379 objects / 13710 prims；实机 autoplay **7.7 FPS、P95 180 ms、645 dc、3319 objects**（Intel HD 6000）。
- **方案**：`SideBatch` 把所有图元累积成 `points/colors/indices`，每个节点每帧只发 **1 次** `RenderingServer.canvas_item_add_triangle_array`；提供 `draw_*` 兼容适配层，让 `SideArt / SideBackdrop / SideStage / SideFx / SidePlayer / SideEnemy` 最小改动迁入。
  - 多边形用 `Geometry2D.triangulate_polygon`（C++）；渐变带保留逐顶点色；圆/弧/线/折线显式三角化；`draw_set_transform(pos)` 通过 `offset` 模拟（仅平移，残影/阴影用）。
  - 副本注意：`SideFx._draw_trail` 与 `SideArt._draw_scarf` 改为线段/圆帽，规避凹多边形/退化四边形三角化失败（曾触发 `Invalid polygon data, triangulation failed`）。
- **其他优化**：
  - 背景只画到屏幕 y=600（世界地面在屏幕 y≈502–564 以下由舞台地面盖住；原画到 720 造成 3 层山脊 × 全屏过绘）；减少云/山脊顶点/落叶 26→18/湖面波纹 30→14/月光倒影 12→6/枫叶簇 11→8。
  - HUD 按键盘提示由 2 行×（9 个胶囊+9 键名+9 说明）≈54 draw call 简化为 2 行描边文本；HUD 总 dc 59→27（idle）。
  - 地面混色分片 150→50 px（过渡更平滑，三角形仍合批）。
- **实测**（`docs/perf.json`，fixed-step 60 Hz `advance` + 真实 GPU 渲染，60 帧预热，vsync off，`max_fps=0`，loadavg `{3.10 3.51 4.08}`）：

| 指标 | 优化前（逐形状 draw） | 批处理后（批处理+背景裁剪+HUD 简化） |
| --- | ---: | ---: |
| idle 平均 FPS / P95 | 16.1 / 68.8 ms | **64.8 / 17.47 ms** |
| autoplay 平均 FPS / P95 | 7.7 / 179.97 ms | **54.7 / 29.21 ms** |
| autoplay P99 / 1% low | 190.17 ms / 5.3 fps | **33.88 ms / 27.5 fps** |
| autoplay draw calls / objects / primitives | 645 / 3319 / 29444 | **43 / 296 / 5992** |
| idle draw calls / objects | 471 / 1379 | **27 / 209** |
| 逻辑步耗时（120 步均值） | — | 0.37 ms（含 autopilot） |

- Movie Maker 录制 CPU 时间也由 20.75 ms/帧 降至 1.07 ms/帧（同机同代码路径）。
- 说明：本机同时运行系统进程（triald / WebKit）导致 loadavg 3–5 波动；前一次较高负载（loadavg `{4.12 4.45 4.52}`）样次为 idle 49.6 / autoplay 45.4 FPS / P95 29.47 ms / dc 52；两次均过 30 fps / 33.3 ms 目标。

## 10. 自动演示

- `SideAutopilot`：选最近存活敌人；远距离奔跑/冲刺；近身按 0.17 s 节奏 `press_light()` 走真实输入缓冲 → 连段；`combo_step % 9 == 0` 或敌人处于 stagger/recover 时 `press_heavy()`；对浮空/灯符灵目标跳起空中斩；目标高于自身时空中下劈；能量满且目标 ≤330 px 时 `press_ult()`。
- `--demo` 或 `Tab` 开启（`SideGame.set_autopilot`）；与手动输入完全共用 `SidePlayer.press_*()`。
- 整段无输入验证（smoke）：42 s 内击破 ≥7 敌、命中 ≥30 次、最高连击 ≥8、使用冲刺/跳跃/重击/奥义。
- 14 s 成片：`demo_recorder.gd` 在 Movie Maker 中每帧执行 2 次 `advance(1/60)`（30 fps 输出 / 60 Hz 逻辑），autopilot 从岚山战斗打到镜湖区域。

## 11. 验收工具

```bash
godot --headless --path godot-side-action --editor --quit
godot --headless --path godot-side-action --quit-after 600
godot --headless --path godot-side-action -s tools/smoke_side_action.gd
godot --path godot-side-action --resolution 1280x720 -s tools/screenshot_side_action.gd
godot --path godot-side-action --resolution 1280x720 -s tools/perf_side_action.gd
bash godot-side-action/tools/build_media.sh
bash godot-side-action/tools/verify.sh
```

- `tools/smoke_side_action.gd`（headless，208 checks，末行 `SIDE_ACTION_SMOKE_OK checks=208 failures=0`）覆盖：
  - A 接线/数据（20）：节点、8 敌 3 类、11 个 InputMap action、起始数值、区域横幅、分辨率、招式表完整、hitstop 30–333 ms 区间、chain/cancel 区间、平台/出生点、`--demo` 判定。
  - B 移动/跳跃（31）：加速/减速/转身、满跳高度、顶点转下落、落地/尘土、松键短跳、无二段跳、平台落地、单向穿过、土狼跳、跳跃缓冲、空中操控。
  - C 冲刺（12）：速度/冷却/无敌窗边界/残影/位移、无敌帧拒绝伤害、冷却门、残影过期、取消进攻击。
  - D 连段/缓冲/取消/招式（38）：atk1 命中与伤害/能量/连击、hitstop 时长与冻结（玩家与敌人状态不动）、同类不重复命中、atk1→atk2 续接、四连到 atk4（伤害 70、挑空 vy<-400）、缓冲过期、取消窗边界（0.06 按 dash 在 0.14 仍 ATTACK、0.19 后变 DASH）、取消成跳/重击、重击 34 伤害/hitstop/击退/震屏/FX、空中斩两连上限、下劈伤害/顿帧/冲击 FX/收招、奥义门槛/消耗/无敌/暗场/tick 数/终结/330 ms 封顶、"连击超时与 max_combo、能量封顶。
  - E 敌人 FSM（18）：巡逻范围、索敌、起手→攻击→玩家受击（-12、HURT、清零连击、震屏、顿帧）、单次结算、受击硬直+击退方向、浮空→落地硬直、死亡/移除/死敌不再受伤、灯符灵悬浮/弹道方向/命中 -8、灯符灵硬直/死亡、精英霸体与破韧失衡、精英震波背后命中（-18）。
  - F 相机（12）：前瞻、朝向翻转差 ~152 px、平滑跟随、左右边界夹取、trauma²、震屏位移、归零、推近→回落、hitstop 中相机仍推进。
  - G FX/姿势/HUD（24）：弧/命中/数字/残影生命周期、动画时长一致、run/atk1 插值平滑上限、FK 有效、7 个状态动画名、区域横幅切换、HUD 闪白/红晕衰减、combo pop、world_to_screen、fx.clear。
  - H 暂停/重置/死亡/自动演示（13）：暂停冻结时间、重置 8 敌/计数/玩家/区域、致死→复活满血+出生点+无敌、自动演示通关统计与 snapshot API。
- `tools/screenshot_side_action.gd`：14 张 1280×720（真实 GPU、`--resolution 1280x720`）：01 跑、02 跳、03 冲刺残影、04 连段 1 顿帧、05 连段 2、06 挑空、07 空中斩、08 重击、09 下劈、10 奥义终结、11 月湖战斗、12 暮寺精英、13 受击、14 9 连击高光。
- `tools/build_media.sh`：Movie Maker `--write-movie docs/video/side_action.avi --fixed-fps 30 --quit-after 440 scenes/demo.tscn`（421 帧 / 14.03 s）→ libx264 crf20 MP4（4.8 MB）→ 12 fps / 800 px palettegen GIF（6.2 MB）。

## 12. 已知限制 / 风险

1. **无音频**：视频带 BGM 与打击音效；本项目未做音频（任务交付清单未强制），静音测试下依赖受击反应/顿帧/镜头/特效层成立。若要补齐，建议按 playbook 四层（破空/瞬态/低频/尾音）用程序化合成或 CC0 采样。
2. **美术为程序化矢量风格**：非手绘序列帧；轮廓/细节密度低于参考视频的商业级插画，但保持连续性、剪影辨识与分层反馈；无外部资产。
3. **性能余量受系统负载影响**：本机 loadavg 4+（系统 triald/WebKit 占用）下 P95 29.47 ms（阈值 33.3 ms）；更安静的机器应更高。若目标机更弱，可减少背景动态元素或把 HUD 文本缓存为纹理。
4. **自动演示非无敌**：autopilot 会被敌人打中（实测 14 s 内 HP 92/100，整段 42 s 约 26–54 HP），不会死亡；如关卡加长需补回血逻辑。
5. **无存档/标题/设置菜单**：进入即游玩；无震动/闪烁无障碍开关（可加 `H` 隐藏提示之外的选项）。
6. **字体依赖系统**：中文用 `SystemFont`（PingFang SC / Hiragino / Noto Sans CJK / 微软雅黑回退），未打包字体；跨平台发行应嵌入合规中文字体。
7. **未做独立 QA / 美术复评**：本任务为单 worker 实现 + 自测（smoke/截图/perf），按仓库门禁仍建议派独立 QA/AD 复评。
8. **`:=` 与 headless**：`class_name` 依赖先跑一次 `--editor --quit`（本仓库其他项目相同）；headless 下 `_draw` 不渲染但脚本会执行——冒烟不依赖渲染。
