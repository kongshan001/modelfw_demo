# 星火暖屿 · 荒岛生火手记（EMBER ISLE）

> 任务 `T-20261217-001` · 复刻今日头条视频《GPT 重回王座 6.3 astra…》（`7719951555369157156`，82 s）里演示的 **3D 荒岛求生小游戏合集** 的核心循环。
> **原创名称 / 原创程序化美术 / 原创文案 / 代码合成音效**（不复制视频里的角色、素材、品牌与文案）。
> Godot **4.6** · GL Compatibility · **1280×720** · 全程序化 low-poly 3D（无外部模型/贴图/字体/音频/运行时库）。
> Intel HD 6000 实测 **96.8–152.4 FPS**（1280×720，P95 9.9–13.9 ms，dc 92–209）。

## 效果展示

![吹火 37%（风力条 + 大号百分比）](docs/shots/04_fire_blow_37.png)

![钓鱼 · 咬钩 `!`（试探 `…` → 咬钩）](docs/shots/08_fish_bite.png)

![通关 · 小岛暖起来了（用时 / 得分 / 统计）](docs/shots/11_win.png)

![14.7 秒实机 autoplay 演示 GIF](media/ember-isle-demo.gif)

- 完整演示视频：[`media/ember-isle-demo.mp4`](media/ember-isle-demo.mp4)（1280×720，**14.73 s**，30 fps，4.6 MB）
- GIF：`media/ember-isle-demo.gif`（800px / 10 fps / 112 色 / 5.7 MB ≤ 8 MB）
- 全部 12 张 1280×720 真实 GPU 截图（`docs/shots/`）：
  `01_title` 标题 · `02_overworld` 大地图 + E 提示 + 活动任务 · `03_fire_drill` 钻木 · `04_fire_blow_37` 吹火 37% ·
  `05_fire_scatter_6` 吹散 6% · `06_fire_lit` 篝火点燃 · `07_fish_nibble` 试探 `…` · `08_fish_bite` 咬钩 `!` ·
  `09_build_wall` 39/81 立墙壁 · `10_build_done` 81/81 落成 + 烟囱烟 · `11_win` 通关 · `12_pause_help` 暂停 + 参数面板
- 参考拆解：`docs/参考拆解.md`（参考帧只在本地 `/tmp/astra_game_ref/`，不入库）
- 来源与效果对照：`docs/复刻来源与效果对照.md` · 技术细节：`docs/TECH.md` · 迭代：`docs/迭代记录.md` · 许可：`CREDITS.md`

## 运行

```bash
godot --path godot-astra-game-replica --resolution 1280x720
# 首次检出若未导入：
godot --headless --path godot-astra-game-replica --editor --quit
# 自动演示（bot 完整打一局，约 14.7 s）：
godot --path godot-astra-game-replica --resolution 1280x720 -- --autoplay
```

### 怎么玩（一局 ≈ 12–15 s 熟练 / 1 分钟初见）

小岛上有 3 个发光圆环：**篝火圈（西）**、**栈桥钓鱼点（南）**、**木屋地块（东北）**。靠近后按 `E` 进入；三件事都完成即通关（结算用时 / 得分 / 统计）。

| 操作 | 按键 |
| --- | --- |
| 移动 | `W A S D` / 方向键（斜向归一化，栈桥可通行，海水不可走） |
| 互动（进/出站点、采集） | `E` |
| 主操作 | `空格` / `E` / 鼠标左键（按住=吹气/收线/安放；点按=绑绳/放火星/引火/提竿） |
| 拉弓（步骤 3） | `A` / `D` **左右交替**（同方向连按不加温）或点击 `A` `D` 键帽 |
| 退出小游戏 / 暂停·参数面板 | `Esc`（或点左上 `← 退出/收竿`、右上 `?`） |
| 重开 | `R`（暂停或结算时） |
| 搭屋时换屋顶色 | 点左侧色板 或 数字键 `1–4` |

**三条核心玩法**

1. **生火 5 步**：`① 钻孔`（按住）→ `② 绑绳`（按一下）→ `③ 钻木`（A/D 交替拉弓，摩擦生热）→ `④ 吹火`：
   - 点一下把 **一颗火星** 放进干草窝；
   - **按住** 吹气：风力 +0.85/s；**松开**：风力 −1.35/s；
   - 风力在安全区 **0.25–0.86** 且按住时：`吹燃细柴` +0.516/s；
   - **按住不放** 冲过 0.86 持续 0.10 s → **火星被吹散**：火候 ×0.165（约 **37% → 6%**，与参考视频同读数），0.45 s 冷却后才能再加热；
   - **分次轻吹**（如按住到 ~0.84、松开到 ~0.27 再按）把火候吹到 100% → `⑤ 引火` 送入石圈柴堆 → 篝火点燃（大火苗 + 火星 + 烟）。
2. **钓鱼**：等待 → 浮漂冒 `…`（**试探**，此时提竿 = 早提竿，鱼跑）→ 浮漂整个沉下并冒红色 `!`（**咬钩**，1.1 s 窗口）→ 提竿刺中 → **按住收线**（余距 3.6 m→0，张力 +0.55/s + 挣扎脉冲；松手张力 −0.65/s）→ 张力 ≥ 0.95 **断线** → 余距归零 **钓到**。
3. **搭木屋 81 件**：按住连续安放（0.024 s/件），6 个阶段 `安放基石(0–9) → 铺地板(10–33) → 立墙壁(34–47) → 门边短木(48–55) → 铺垫盖(56–70) → 封墙面(71–80)`；材料余量 **木构件 75 / 石块 5 / 草绳 1**（2/81 时余 73/5/1，与视频读数一致）；屋顶 4 色可换；落成后烟囱冒烟 + 窗内暖光。
4. **采集（可选加分）**：5 棵树 / 3 块石头 / 3 丛草，靠近按 `E` +1 对应物资 +10 分。
5. **计分**：生火 +300 · 钓到 +250（200+50）· 木屋 +500 · 采集 +10；通关展示用时、总分、钓鱼/吹散/早提竿/断线次数。**失败反馈**：吹散（37→6）、早提竿、咬钩过期、断线——都是回到本阶段重来，不结束游戏。

## 验收 / 复现

```bash
bash godot-astra-game-replica/tools/verify.sh        # 导入→headless 600→smoke→GPU 启动→perf→截图→媒体自检 → ALL_PASS
godot --headless --path godot-astra-game-replica --quit-after 600            # 0 ERROR
godot --headless --path godot-astra-game-replica -s tools/smoke_astra_game.gd
godot --path godot-astra-game-replica --resolution 1280x720 -s tools/perf_astra_game.gd
godot --path godot-astra-game-replica --resolution 1280x720 -s tools/screenshot_astra_game.gd
bash godot-astra-game-replica/tools/build_media.sh   # 录 autoplay → MP4 + GIF
```

实测结果（2026-12-17，Intel HD Graphics 6000 / OpenGL 4.1 / Godot 4.6 GL Compatibility / 1280×720 / vsync off / loadavg 3.42）：

| 项 | 结果 |
| --- | --- |
| headless 600 帧 | exit 0，0 `SCRIPT ERROR / SHADER ERROR / ERROR` |
| smoke | **`ASTRA_GAME_SMOKE_OK checks=166 failures=0`** |
| 真实 GPU 启动 600 帧 | 0 ERROR |
| 性能（`docs/perf.json`，60 预热 + 300 采样） | title 152.4 FPS（P95 9.90 ms / dc 128）· overworld 138.9（9.93 / 129）· fire_blow 135.7（10.20 / 107）· fishing 127.8（11.27 / 92）· build_mid 96.8（13.89 / 163）· win 106.2（13.20 / 209）；阈值 avg≥30 & P95≤33.3 ms，**6/6 通过** |
| 截图 | `ASTRA_GAME_SHOTS_OK count=12`（1280×720） |
| 媒体 | MP4 14.73 s 4.6 MB；GIF 5.7 MB ≤ 8 MB |
| 自动演示时间线 | 标题 0.0–0.52 s → 生火 0.56–6.96 s（含一次 37%→6% 吹散）→ 钓鱼 6.99–10.46 s → 搭屋 10.49–13.19 s → 结算 13.19–14.72 s |

## 代码结构

```
godot-astra-game-replica/
  project.godot               Godot 4.6 / GL Compatibility / 1280×720 / vsync off
  scenes/main.tscn            仅挂 scripts/main.gd（场景全部代码构建）
  scripts/
    game_sim.gd              纯逻辑 RefCounted：状态机 + 数值 + 事件（smoke/perf/bot 共用）
    world_view.gd             程序化世界：顶点色地形 / 水面 shader / 树草花 / 篝火 / 81 件木屋 / 鱼群 / 浮漂 / 粒子
    character_view.gd         原创 Q 版小岛民（草帽 + 背带裤 + 背包）与动画
    hud.gd                    单 Control 自绘 HUD（胶囊 / 纸卡 / 进度条 / 风力条 / 气泡 / 帮助参数面板）
    sfx.gd                    代码合成 AudioStreamWAV 音效（18 条短音，零音频文件）
    main.gd                   接线：输入→sim.tick→视图/HUD/相机/音效/粒子；--autoplay
  shaders/water.gdshader      环岛海水：与 island_radius(θ) 同公式的岸线白沫 + 浅水焦散 + 深水渐变
  tools/
    autoplay_bot.gd           状态驱动自动演示（也供截图复用）
    smoke_astra_game.gd       166 项纯逻辑检查
    perf_astra_game.gd        真实 GPU 性能（6 用例，写 docs/perf.json）
    screenshot_astra_game.gd  12 张真实 GPU 截图矩阵
    verify.sh / build_media.sh
  docs/                       参考拆解 / TECH / 迭代记录 / 复刻来源与效果对照 / perf.json / shots/
  media/                      ember-isle-demo.mp4 + .gif
```

## 非目标 / 已知限制

- 未复刻：视频 69–70 s 的 **室内剖面 / 家具摆放 / 上楼 / 石砌壁炉交互**（用"落成后窗内暖光 + 烟囱烟"替代）；视频里"拖拽材料到标记"的拖拽手势（改为**点/按住任意处**连续安放）；鱼种图鉴、存档、多关卡、BGM/旁白。
- 视频未展示失败/胜利/计分——本项目的结算与计分是**原创补充**。
- 移动端触屏未做；只保证键鼠。
- 参考帧只在 `/tmp/astra_game_ref/`（不入库）；本仓库所有美术/文案/音效均为原创或代码合成。详见 `CREDITS.md`。
