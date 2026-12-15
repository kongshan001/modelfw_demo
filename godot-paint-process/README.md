# 直出绘画过程 · Paint Process Lab

> 任务 `T-20261215-006` · 复刻 B 站视频《震惊瘫坐！deepseek1214直出绘画过程 vs GPT6.3Astra！》（`BV1fNUczBELn`）的「双方案直出绘画过程」效果
> Godot **4.6** · **GL Compatibility** · 1280×720 · 全原创程序化笔触（无外部模型/贴图/字体/运行时库）

一个可交互的中文「直出绘画过程」实验室：原创插画《云海星鲸》从空白纸面开始**逐笔/逐层**画出来——`01 构图草稿 → 02 正式线稿 → 03 铺设底色 → 04 明暗塑造 → 05 深入刻画 → 终稿对照`；左右并排两套笔法（**A · 写意细线** 1,813 笔 / **B · 结构色块** 2,472 笔），每侧实时「N 笔」计数与进度线。可播放/暂停/重播、调速、拖进度条/阶段跳转、实时调笔触速度/粗细/数量、换纸色主题、开关笔刷指示、切单方案视图。

## 效果展示

![终稿对照 · 双方案并排](docs/shots/12_final_compare.png)

![02 正式线稿后期 · 左边细密双遍线稿 vs 右边结构线稿+水彩](docs/shots/05_lineart_late.png)

![参数面板调参 · 笔触速度/粗细/数量](docs/shots/15_param_panel_tuned.png)

![13.6 s 实机绘制过程（4× 全程）](docs/paint_process_demo.gif)

13.6 s 实机演示视频（4× 走完 52 s 全程 + 终稿定格）：[`docs/paint_process_demo.mp4`](docs/paint_process_demo.mp4)

其余截图（19 张：草稿/线稿/底色/明暗/刻画各段、单方案终稿、雾青/夜航主题、光标关闭、单幅 A）见 [`docs/shots/`](docs/shots/)。

## 运行

```bash
godot --path godot-paint-process --resolution 1280x720
# 首次检出若未导入：
godot --headless --path godot-paint-process --editor --quit
# 直接 4× 演示（13 s 走完）：
godot --path godot-paint-process --resolution 1280x720 -- --speed=4
```

启动即 1× 自动演示（52 s 画完并定格）；`--speed=2|4`、`--view=A|B`、`--theme=0|1|2`、`--density=0.5..1.5`、`--width=0.5..2.0`、`--no-autoplay` 可用 `--` 传入。

### 操作

| 操作 | 说明 |
| --- | --- |
| `空格` / 「播放/暂停」 | 暂停 / 继续；终稿定格后按播放从头重播 |
| `R` / 「重播」 | 从头重播（自动播放） |
| 速度 `0.5× 1× 2× 4×` | 时间倍率（与笔触速度相乘） |
| 进度条（可点/拖，含 5 个阶段刻度） | 任意 seek；`←` `→` ±1.5 s；`Home` 回 0 |
| 6 个阶段按钮 / `1–5`、`6`/`0`/`End` | 跳转 `01 构图草稿`…`05 深入刻画`、`终稿对照` |
| 笔触速度 `0.5–2.0` | 整幅时间倍率（与速度倍率相乘） |
| 笔触粗细 `0.5–2.0` | 笔触宽度缩放（即时重绘已完成几何，保持时间） |
| 笔触数量 `0.5–1.5` | 点彩/鳞纹/排线/随机星点数量缩放（重建计划，保持时间） |
| `暖白` `雾青` `夜航` / 按钮 | 纸色主题（夜航为深色纸 + 浅色墨线） |
| `笔刷指示：开/关` / `C` | 显示/隐藏笔刷环与笔尖方向线 |
| `并排对比` `方案 A` `方案 B` / `V` / `A` / `B` | 并排双方案 / A 单幅 / B 单幅 |

### 双方案与阶段

| 阶段 | 时长/起点 (s) | A · 写意细线 | B · 结构色块 |
| --- | --- | --- | --- |
| 01 构图草稿 | 5 / 0 | 167 笔 · 松散 gesture + 珊瑚红大弧导向 + 搜索线 | 90 笔 · 椭圆/轴线/十字/刻度结构稿 |
| 02 正式线稿 | 10 / 5 | 279 笔 · 双遍速写线稿 + 排线 | 96 笔 · 单遍干净线稿 + 粉/桃/紫水彩大笔触 |
| 03 铺设底色 | 9 / 15 | 127 笔 · 厚涂刷带 + 腹线亮色 + 渐变飘带 | 100 笔 · 平涂赛璐璐色块 |
| 04 明暗塑造 | 9 / 24 | 220 笔 · 排线明暗 + 青白轮廓光 | 33 笔 · 硬边阴影 + 亮边 |
| 05 深入刻画 | 16 / 33 | 1,020 笔 · 高光/星点/鳞纹/排线 | 2,153 笔 · 点彩/鳞弧/星点爆发（warp 0.62 前置） |
| 终稿对照 | 3 / 49 | 定格（合计 **1,813 笔**） | 定格（合计 **2,472 笔**） |

原创画作《云海星鲸》：圆月、星鲸（星纹长角/胸鳍/尾鳍/腹沟）、两条极光飘带、云海、云上灯塔与光束、星芒、水母灯、飞鸟。**不含**参考视频的角色造型/画风/品牌/文案（参考视频只做机制研究，参考帧不入库）。

## 性能与验证（实测）

Intel HD Graphics 6000 · 1280×720 · vsync off（`docs/perf.json`，loadavg 4.30）：

- 分段 avg **157.1–192.4 fps**，最差 **P95 10.86 ms**，dc 99–117；单幅 A 246.6 fps；**4× 全程 autoplay 141.4 fps / P95 10.86 ms / dc ≤162**；终稿静态帧 dc≈151
- 前一次运行（loadavg 3.36）为 129.1–200.1 fps / 最差 P95 11.33 ms；共享机器高负载（loadavg 10.6）时曾出现单段 P95 40.94 ms（见 `docs/迭代记录.md` R4/R6）
- 245 项 headless smoke 全过；19 张真实 GPU 截图（覆盖率断言）；真实 GPU 1× 自动演示 0→52 s `AUTOPLAY_OK`（wall 53.4 s，1813/2472 笔）

```bash
godot --headless --path godot-paint-process --editor --quit              # 导入 0 ERROR
godot --headless --path godot-paint-process --quit-after 600             # 0 ERROR
godot --headless --path godot-paint-process -s tools/smoke_paint_process.gd   # PAINT_PROCESS_SMOKE_OK checks=245 failures=0
godot --path godot-paint-process --resolution 1280x720 -s tools/probe_paint_process.gd       # PAINT_PROCESS_PROBE_OK
godot --path godot-paint-process --resolution 1280x720 -s tools/screenshot_paint_process.gd  # PAINT_PROCESS_SHOTS_OK n=19
godot --path godot-paint-process --resolution 1280x720 -s tools/autoplay_check.gd            # PAINT_PROCESS_AUTOPLAY_OK
bash godot-paint-process/tools/build_media.sh                            # 13.6 s MP4 + GIF
bash godot-paint-process/tools/verify.sh                                 # 一键回归
```

## 目录

```
godot-paint-process/
├─ scenes/       main.tscn（单根 Node2D + main.gd）
├─ scripts/      main.gd · paint_plan.gd · paint_scene.gd · paint_art_a.gd · paint_art_b.gd
│                stroke_geo.gd · paint_canvas.gd · paint_ui.gd
├─ shaders/      brush_stroke.gdshader（笔触带：羽化/笔毛/飞白；fill 标记）
├─ tools/        smoke_paint_process.gd · probe_paint_process.gd · screenshot_paint_process.gd
│                autoplay_check.gd · build_media.sh · verify.sh
└─ docs/         参考拆解.md · 复刻来源与效果对照.md · TECH.md · 迭代记录.md · perf.json
                 shots/（19 张）· paint_process_demo.mp4 / .gif
```

## 文档

- [`docs/参考拆解.md`](docs/参考拆解.md) — 视频时间线、逐秒笔数读数、双方案对比、界面形态、笔触/阶段清单、IP 边界（参考帧仅在本地 `/tmp/paint_process_ref/`）
- [`docs/复刻来源与效果对照.md`](docs/复刻来源与效果对照.md) — 来源 / 原效果 / 我们的实现 / 差异对照 / 许可边界
- [`docs/TECH.md`](docs/TECH.md) — 架构、笔触计划与调度、冻结/活动层渲染、Shader、参数、性能与坑
- [`docs/迭代记录.md`](docs/迭代记录.md) — R0–R6 迭代与问题修复
- [`CREDITS.md`](CREDITS.md) — 原创资产、工具许可、参考边界
