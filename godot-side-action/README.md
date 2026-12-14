# 赤绫行 · Crimson Ribbon

> 任务 `T-20261215-003` · 复刻 B 站视频《gpt6.3制作的2D横版动作演示，丝滑无比》（`BV1gcC2z3Ej8`）的「丝滑 2D 横版动作」体验
> Godot **4.6** · **GL Compatibility** · 1280×720 逻辑 · 全原创程序化矢量美术（无外部图片/模型/音频/字体文件，无第三方运行时库）

可玩的原创 2D 横版动作切片：**四段轻击连段 → 挑空 → 空中斩 → 重击/下劈 → 奥义**，冲刺无敌帧 + 残影、输入缓冲与取消窗口、三段式卷轴场景（岚山 / 镜湖 / 暮寺）、三类敌人（近战青岩傀 / 远程灯符灵 / 精英玄岩傀）、逐层打击反馈（hitstop / 闪白 / 击退 / 月牙斩击弧 / 火花 / 伤害数字 / trauma 震屏 / 推近），以及可随时开启的自动演示。

## 效果展示

![连段第一击：月牙弧 + 闪白 + 火花 + 伤害数字](docs/shots/04_combo_hit1.png)

![月湖区域战斗：夜月、红枫、镜湖与连击计数](docs/shots/11_moon_zone.png)

![奥义「绯月·千鸟」终结瞬间：暗场 + 冲击帧 + 多段数字](docs/shots/10_ultimate.png)

![14 秒实机自动演示](docs/media/side_action.gif)

14.0 s 实机演示视频（1280×720 / 30 fps，自动演示从岚山打到镜湖）：[`docs/media/side_action.mp4`](docs/media/side_action.mp4)

其余验收截图（跑 / 跳 / 冲刺残影 / 连段 1–2 / 挑空 / 空斩 / 重击 / 下劈 / 奥义 / 月湖 / 暮寺精英 / 受击 / 9 连击高光，共 14 张 1280×720）见 [`docs/shots/`](docs/shots/)。

## 运行

```bash
# 首次检出（注册 class_name / 导入 icon）
godot --headless --path godot-side-action --editor --quit
# 游玩
godot --path godot-side-action --resolution 1280x720
# 自动演示（等同进游戏后按 Tab；机器人自动推进全流程）
godot --path godot-side-action --resolution 1280x720 -- --demo
```

### 操作

| 按键 | 动作 |
| --- | --- |
| `A` / `D`（或 ←/→） | 移动（加速/减速/转身 turnaround 短促滑步） |
| `Space` / `W` / `↑` | 跳跃（可变高度、土狼时间 0.09 s、跳跃缓冲 0.12 s、单向平台可从下方穿过） |
| `J` | 轻击四连：绯斩·一 → 绯斩·二 → 挑月·三（挑空）→ 落星·四；空中为「空斩」（最多 2 连） |
| `L` | 重击「崩山」（地面）；空中为下劈「坠星」（砸地 AoE） |
| `K` / `Shift` | 冲刺（0.18 s 无敌帧，冷却 0.55 s，残影；可取消连段收招） |
| `I` | 奥义「绯月·千鸟」（能量满 100 时；5 段连斩 + 终结一击，1.22 s 无敌，全程暗场） |
| `Tab` | 开关自动演示（AUTO） |
| `R` | 重置关卡（重新刷怪与计数） |
| `P` / `Esc` | 暂停 |
| `H` | 隐藏/显示左下按键提示 |

## 内容清单

- **移动**：跑动加减速 380 px/s（加速 2600 / 减速 3400 px/s²）、反向滑步转身 0.09 s、跳跃初速 −760（重力 2100、松键截断 −260）、落地缓冲 0.10 s、冲刺 920 px/s × 0.22 s。
- **连段与取消**：四段轻击（12 / 14 / 18 + 挑空 / 26 + 重击退）、空中斩 ×2、重击（34）、下劈 AoE（30）、奥义（5×16 + 46）；输入缓冲 0.15 s（跳跃 0.12 s）；连段续接时刻 0.15 / 0.15 / 0.21 s；取消窗 0.19 / 0.19 / 0.25 / 0.34 s（可接冲刺、跳跃、重击）。
- **敌人**：青岩傀（HP 110，巡逻/追击/蓄力砸击/受击硬直/浮空/死亡）、灯符灵（HP 44，悬浮保持距离/瞄准/符纸弹）、玄岩傀（HP 230，70 韧性霸体、破韧失衡、震波 AoE）。
- **场景**：4200 px 横版卷轴，三段主题随镜头平滑交叉淡入：岚山·秋（白日云海楼阁）→ 镜湖·月（满月红枫镜湖）→ 暮寺·落霞（落日塔楼金纹石台）；5 个单向平台、石灯/岩石/落叶/水光/塔影视差。
- **HUD**：血条、能量条（满能量「奥义就绪 [I]」）、连击计数 + 最高连击、区域横幅、击破进度/用时、按键提示、伤害数字、闪白/受击红晕/暂停/重整旗鼓。
- **自动演示**：`SideAutopilot` 与手动输入共用同一套 `press_*()` 接口（真实走输入缓冲/连段/取消窗口）；`--demo` 或 `Tab` 开启；`tools/build_media.sh` 用同一机器人在 Movie Maker 中逐帧录制 14 s 成片。

## 性能与验证（实测）

Intel HD Graphics 6000 · 1280×720 · Godot 4.6 GL Compatibility · vsync off（`docs/perf.json`）：

| 场景 | 平均 FPS | P95 帧时间 | P99 | 1% low | draw calls | 对象 / 图元 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 静置待机 | **64.8** | **17.47 ms** | 18.82 ms | 49.8 fps | 27 | 209 / 4549 |
| 自动演示实战（8 s 采样） | **54.7** | **29.21 ms** | 33.88 ms | 27.5 fps | 43 | 296 / 5992 |

> 采样口径：`tools/perf_side_action.gd`，关闭引擎 `physics_process`，逐帧固定步 `game.advance(1/60)` + 真实 GPU 渲染（避免 `physics_jitter_fix` 在无 vsync 时拉长帧间隔），60 帧预热；本次采样 loadavg `{3.10 3.51 4.08}`（本机另有系统进程占用 CPU，已如实记录）。目标 30 fps+ / P95 ≤ 33.3 ms，均通过；前一次较高负载（loadavg `{4.12 4.45 4.52}`）样次为 idle 49.6 / autoplay 45.4 FPS / P95 29.47 ms，同样通过。
> 优化前基线：逐形状直接 `draw_*` 时为 645 draw calls / 3319 objects / 7.7 FPS avg、P95 180 ms；改用 `SideBatch`（每个节点每帧 1 次 `canvas_item_add_triangle_array`）+ 背景过绘裁剪 + HUD 提示简化后降至 43–52 dc / 275–296 objects。详见 `docs/迭代记录.md`。

```bash
godot --headless --path godot-side-action --editor --quit                 # 首次导入 0 ERROR
godot --headless --path godot-side-action --quit-after 600                # headless 600 帧 0 ERROR
godot --headless --path godot-side-action -s tools/smoke_side_action.gd   # SIDE_ACTION_SMOKE_OK checks=208 failures=0
godot --path godot-side-action --resolution 1280x720 -s tools/screenshot_side_action.gd  # 14 张 1280×720 截图
godot --path godot-side-action --resolution 1280x720 -s tools/perf_side_action.gd        # 写 docs/perf.json
bash godot-side-action/tools/build_media.sh                               # Movie Maker 14 s → MP4/GIF
bash godot-side-action/tools/verify.sh                                    # 一键全量验收
```

- 截图 14 张（1280×720，真实 GPU）：`SIDE_ACTION_SHOTS_OK count=14`
- 成片：`docs/media/side_action.mp4`（14.03 s / 1280×720 / 30 fps，4.8 MB）+ `docs/media/side_action.gif`（12 fps / 800 px，6.2 MB）
- 成片/截图运行日志 0 ERROR / 0 SCRIPT ERROR；参考视频帧只存本地 `/tmp/side_action_ref/`，未入库。

## 文档索引

- [`docs/参考拆解.md`](docs/参考拆解.md)：视频逐段/逐动作时间码、帧数/时长、镜头/特效/打击感观察、IP 边界。
- [`docs/复刻来源与效果对照.md`](docs/复刻来源与效果对照.md)：来源 → 原效果 → 我们的实现 → 差异 → 许可边界。
- [`docs/TECH.md`](docs/TECH.md)：系统结构、参数表、姿势动画、批处理渲染、验收与风险。
- [`docs/迭代记录.md`](docs/迭代记录.md)：拆解 → 实现 → 冒烟修复 → 性能整改（before/after 数据）→ 验收。
- [`docs/agency/T-20261215-003-engineer.md`](docs/agency/T-20261215-003-engineer.md)：实现者说明（角色 / 决策 / 证据）。
- [`CREDITS.md`](CREDITS.md)：原创范围与许可边界。
