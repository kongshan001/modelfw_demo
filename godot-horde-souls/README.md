# 灰潮 · 断锋 / Ashen Tide

原创 3D「割草 + 类魂」动作 vertical slice：三波潮骸把小怪成片扫倒，再用 **0.22s 弹反 / 0.28s 翻滚无敌帧 / 精力管理** 面对盾骸卫与三阶段潮骸君王。Godot 4.6 · GL Compatibility · 1280×720。

> 参考 B 站《疯狂割草！但又是类魂？这真的是同一个游戏吗？》（`BV1Gc1QzYESQ`）。拆解结论：**同一款 2.5D 俯视动作肉鸽的双层体验**，不是两款游戏；本项目按任务要求改为第三人称，只迁移抽象机制。参考帧仅在 `/tmp`，未复制任何角色/场景/UI/品牌/音频。详见 [docs/参考拆解.md](docs/参考拆解.md) 与 [CREDITS.md](CREDITS.md)。

## 效果展示

![第 1 波：潮骸与裂齿涌入](docs/shots/01_arena_wave.png)

![0.22s 弹反盾骸卫](docs/shots/03_parry_shield.png)

![Boss 一阶段：断锋落斩预警](docs/shots/05_boss_phase1.png)

![10 秒演示 GIF](docs/horde_souls.gif)

[完整演示视频（MP4，10s / 30fps / 1280×720）](docs/horde_souls.mp4)

更多截图：[07 第 3 波群怪](docs/shots/07_horde_wide.png) · [06 Boss 三阶段](docs/shots/06_boss_phase3.png) · [08 胜利结算](docs/shots/08_victory.png)

## 运行

```bash
godot --path godot-horde-souls
# 或
godot --path godot-horde-souls --resolution 1280x720
```

- Godot **4.6 stable**，渲染器 **GL Compatibility**；无第三方运行时依赖；GLB 直接 `load()`。
- 内部设计分辨率 1280×720，可窗口化拉伸。
- 无音频；本作是玩法/手感垂直切片。

## 操作

| 输入 | 动作 |
| --- | --- |
| `WASD` | 相机相对移动 |
| 鼠标 | 第三人称环绕（SpringArm） |
| `Q` / `Tab` / 鼠标中键 | 锁定 / 切换目标（精英、Boss、最近潮骸） |
| 左键 | 轻击三连（宽扇区，可同时命中多只） |
| `F` | 重击（25 精力，55 伤害） |
| 右键 | 举盾；起手 **0.22s** 内被打 = 完美弹反 → 敌人长失衡 / 处决窗 |
| 空格 | 翻滚（**0.28s** i-frames，20 精力） |
| `Shift` | 冲刺（消耗精力） |
| `E` | 处决失衡精英/Boss；波次间在残火旁回复 |
| `H` / `1` | 余烬瓶（3 瓶，+42 HP，0.5s 结算，可被打断） |
| `R` | 回到本波检查点 / 胜利后新局 |
| `Esc` / `P` | 暂停 |

## 一局怎么玩

1. **第 1 波**：14 只潮骸/裂齿，练轻击三连与翻滚；清场后回血、补满余烬瓶。
2. **第 2 波**：16 只小怪 + **盾骸卫**。它正面免疫（只吃 12% 伤害）且转向慢：等盾击前摇 → 弹反 → `E` 处决，或者绕到侧后方。
3. **第 3 波**：20 只小怪 + 盾骸卫 + **重骸**；重骸的裂地重砸可弹反，也可翻滚躲开。
4. **Boss**：潮骸君王 560 HP、三阶段（100–66 / 66–33 / 33–0%）。横扫/落斩可弹反；紫色**潮涌震荡**不可弹反，必须翻滚；三阶段三连断潮惩罚贪刀。
5. 死亡 3 秒后回本波检查点；Boss 战从最近阶段重试。胜利结算显示用时/击杀/死亡/弹反/闪避/处决。

## 自测与结果

```bash
# 无头 600 帧：0 ERROR / SCRIPT ERROR
godot --headless --path godot-horde-souls --quit-after 600

# 107 项 smoke，末行 HORDE_SOULS_SMOKE_OK checks=107
godot --headless --path godot-horde-souls -s tools/smoke_horde_souls.gd

# 真实 GPU autoplay 完整局：HORDE_SOULS_AUTOPLAY_WIN time=91.9 deaths=0 kills=54 parries=7
godot --path godot-horde-souls --resolution 1280x720 -- --autoplay

# 8 张 1280×720 真实 GPU 截图
godot --path godot-horde-souls --resolution 1280x720 -s tools/screenshot_horde_souls.gd

# 真实窗口性能采样
godot --path godot-horde-souls --resolution 1280x720 -s tools/perf_horde_souls.gd
```

- 最近一次真实 GPU autoplay：**91.9s 通关、0 死亡、54 击杀、7 次弹反**，退出码 0，日志 0 ERROR；原始日志 [docs/verification-autoplay.txt](docs/verification-autoplay.txt)，汇总 [docs/verification-results.md](docs/verification-results.md)。
- 性能（Intel HD Graphics 6000 / 1280×720 / vsync off / loadavg 3.3–4.5）：

| 场景 | 同屏敌人 | avg FPS | P95 | P99 | draw calls |
| --- | ---: | ---: | ---: | ---: | ---: |
| 第 3 波峰值 | 22 | **61.9** | **23.09 ms** | 30.87 ms | 123 |
| Boss | 1 | 92.8 | 15.41 ms | 18.55 ms | 87 |
| 压测 32+2 | 34 | 64.4 | 20.45 ms | 25.12 ms | 123 |

采样 loadavg `3.54 3.94 4.81`；同一构建较早一次运行（loadavg 3.31–4.48）第 3 波为 51.0 FPS / P95 27.14ms / P99 72.97ms，说明 GL 驱动与共享主机会有 15–20% 波动。P95 均 < 33.3ms（30fps 硬线）。原始数据 [docs/perf_horde_souls.json](docs/perf_horde_souls.json)。

## 设计要点

- **群怪实例化**：潮骸/裂齿两类小怪用 2 个 MultiMesh 本体 + 软影 + 预警环，共 4 个渲染子节点；最多 64 槽池，逻辑在扁平数组中；同屏 22 只 119–123 draw calls。
- **可读的战斗**：敌人/精英/Boss 各有地面预警（橙=可弹反、紫=不可弹反）、武器发光、HUD 键位提示；精英/Boss 共享攻击令牌，最多 2 只小怪同时起手。
- **第三人称手感**：SpringArm 相机碰撞、锁定目标投影、hit-stop 0.045–0.1s、屏震、斩击弧、翻滚残影、弹反金环/火花、伤害数字。
- **原创视觉**：灰潮石板竞技场、断墙+连续隐形边界、北门/残火/巨剑/月轮、程序化大剑/巨刃/王冠/盾牌、中文 HUD。参考游戏的具体美术/UI/品牌/音频均未使用。
- **IP 边界**：[docs/参考拆解.md](docs/参考拆解.md) 记录“可借鉴抽象/禁止复制”清单；KayKit 角色 CC0，详见 [CREDITS.md](CREDITS.md)。

## 目录

```
godot-horde-souls/
  scenes/main.tscn
  scripts/hs_game.gd / hs_player.gd / hs_horde.gd / hs_enemy.gd
  scripts/hs_level.gd / hs_fx.gd / hs_hud.gd / hs_mesh_kit.gd
  shaders/hs_arena.gdshader
  assets/shared/kaykit-*/           KayKit CC0（Knight / Rogue_Hooded / Mage）
  tools/smoke_horde_souls.gd         headless 107 项
  tools/perf_horde_souls.gd          1280×720 性能
  tools/screenshot_horde_souls.gd    8 张截图
  tools/video_demo.gd/.tscn          Movie Maker 10s 演示时间线
  docs/参考拆解.md / TECH.md / 迭代记录.md / verification-*.md / shots/ / horde_souls.mp4 / .gif
  CREDITS.md
```

## 已知限制

- 只实测 1280×720；无 1920×1080 真实窗口性能承诺。第 3 波 P99 在两次采样间为 30.9–73ms（共享主机/GL 波动），需在干净环境复测。
- 无音频/手柄/本地化；中文字体使用系统字体，发行需自带可再分发中文字体。
- 群怪不参与静态碰撞（靠分离力与边界），极端情况可能穿过断柱/视觉重叠。
- 盾骸卫“绕背”依赖主动走位；autoplay 有“引诱盾击→弹反→处决”的兜底，人类手感仍需 playtest。
- Boss 阶段检查点（保留 100/66/33%）是本垂直切片的可玩性取舍，不是参考原机制。
- Autoplay 是验收机器人，不是难度/趣味性证明。

## 许可

Godot 4.6 MIT；KayKit 角色 CC0-1.0（Kay Lousberg）；本项目其余代码/场景/UI/文案原创。参考视频只做抽象研究，帧不入库。详见 [CREDITS.md](CREDITS.md)。
