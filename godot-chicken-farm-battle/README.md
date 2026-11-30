# 咯咯农场 · 鸡群出征

> 养一窝鸡，守一座农场。孵化、喂养、凑词条、排阵型，再带着 24 只鸡挡住六波魔物。
> Godot 4.6 · GL Compatibility · 1280×720 · 原创 2D 程序化美术 · 无外部素材/音频/第三方运行库。

参考研究：B 站 [BV1btsr6aEZS](https://www.bilibili.com/video/BV1btsr6aEZS)（以子OvO）。
本作只复刻「养鸡 → 编队 → 群战 → 资源 → 再养」的抽象循环与信息层级；角色、美术、UI、数值、文案、品牌均为原创。
拆解见 [`docs/参考拆解.md`](docs/参考拆解.md)。

## 效果展示

![农场：孵化 / 喂养 / 编队 / 羁绊](docs/shots/01_farm.png)

![战斗：第 3 波交战与技能特效](docs/shots/03_battle.png)

![首领波：荒原角王重砸预警](docs/shots/04_boss.png)

![10 秒演示 GIF：农场 → 战斗 → 首领 → 胜利](docs/media/chicken_demo.gif)

- 完整 10 秒 MP4（1280×720/15fps）：[`docs/media/chicken_demo.mp4`](docs/media/chicken_demo.mp4)
- 真实 GPU 全流程胜利结算：[`docs/shots/09_autoplay_victory.png`](docs/shots/09_autoplay_victory.png)
- 更多截图：[`docs/shots/`](docs/shots/)（帮助、失败、暂停、孵化）

## 一句话玩法

孵化一窝鸡（每窝 4 只）→ 喂食升级 / 抽词条 → 从上阵 6 窝里凑羁绊与阵型 → 出发，鸡群自动索敌、射击、扔蛋、治疗；魔物沿土路冲向左边的鸡舍，漏怪扣耐久，撑过 6 波（最后一波首领）就赢。

### 操作

| 输入 | 作用 |
| --- | --- |
| 鼠标 | 孵化 / 喂食 / 卖出 / 上阵 / 换阵型 / 出发 / 暂停 / 倍速 / 结算按钮 |
| 空格 | 农场出发；战斗中暂停/继续 |
| 1 / 2 / 3 | 锋矢阵 / 方圆阵 / 雁行阵 |
| M | 战斗倍速 ×1 → ×2 → ×3 |
| R | 结算后「再来一局」 |
| H | 农场帮助 |

## 系统一览

- **5 种鸡**：铁羽卫（前排护盾）、啄啄兵（近战连击）、弹弓手（远程单体）、药草鸡（治疗/鼓舞）、爆竹鸡（范围/眩晕）；每窝 4 只，同屏最多 24 只。
- **成长**：Lv1–5，喂食提升生命/攻击/射程；每窝孵化时随机 1 个词条（健壮/快啄/锐喙/远眺/群胆/嗜血）。
- **羁绊**：2 铁羽卫（全队 HP）、2 弹弓手（远程攻击）、2 药草鸡（治疗量）、3 种鸡（全队攻速）。
- **阵型**：锋矢（攻击 +15% / HP −8%）、方圆（HP +20% / 攻击 −8%）、雁行（远程射程 +60 / 远程攻击 +10%）。
- **4 种魔物**：黏黏怪、牙牙兽（小怪）；独眼岩（精英）；荒原角王（首领，50% 召唤、重砸预警）。
- **6 波**：96 个基础刷怪 + 首领召唤；每波 HP/攻击递增；清波得谷粒，胜利额外奖励。
- **鸡舍耐久 20**：漏怪扣 1/1/4/10；归零判负。暂停/×1-3/胜负结算/重开/返回农场。

## 运行与验收

```bash
# 直接运行
godot --path godot-chicken-farm-battle

# 无头启动 600 帧（0 ERROR）
godot --headless --path godot-chicken-farm-battle --quit-after 600

# 164 项 headless 验收
godot --headless --path godot-chicken-farm-battle -s tools/smoke_chicken.gd

# 固定种子平衡回归
godot --headless --path godot-chicken-farm-battle -s tools/balance_chicken.gd

# 真实 GPU 全流程自动对局（×3，结算截图）
godot --path godot-chicken-farm-battle --resolution 1280x720 -s tools/autoplay_chicken.gd

# 真实 GPU 性能（1280×720）
godot --path godot-chicken-farm-battle --resolution 1280x720 -s tools/perf_chicken.gd

# 8 张截图 / 150 帧视频采集
godot --path godot-chicken-farm-battle --resolution 1280x720 -s tools/screenshot_chicken.gd
godot --path godot-chicken-farm-battle --resolution 1280x720 -s tools/video_chicken.gd
```

### 实测结果

| 项 | 结果 |
| --- | --- |
| Smoke | `CHICKEN_SMOKE_OK checks=164` |
| 无头启动 | 600 帧 0 ERROR / 0 SCRIPT ERROR |
| 全流程自动局 | win=true，×3 实时 52.9s / 战斗 154.6s，100 kills，0 leaks，鸡舍 20/20，+437 谷 |
| 平衡 | 起手四窝 L1 第 6 波失败；六窝 L1 通关；演示 6 窝 153s 通关 |
| 性能（Intel HD 6000 / 1280×720 / GL Compatibility） | **avg 96.0 FPS，P50 10.24ms，P95 14.63ms，P99 18.90ms，min 33.3 FPS** |
| Draw calls | **avg 122.7 / peak 154** |
| 峰值单位 | 41（24 鸡 + 首领/精英/小怪 17） |
| 节点 / 对象 | 300 / 2363 |
| 媒体 | 8 + 1 张 1280×720 截图；10s MP4（1.1MB）/ GIF（3.2MB） |

> 性能口径：SubViewport 1280×720 真实 GPU，vsync off / `Engine.max_fps=0`，60 帧预热 + 480 帧采样；第 6 波 + 16 只摆位怪，`sim.speed=0.25` 保持密度。共享机器负载会带来波动；原始 JSON 在 [`docs/perf_T-20261130-015.json`](docs/perf_T-20261130-015.json)。

## 文件结构

```
godot-chicken-farm-battle/
├─ project.godot / icon.svg / scenes/main.tscn
├─ scripts/
│  ├─ chicken_data.gd      # 5 鸡 / 4 怪 / 6 波 / 词条 / 阵型 / 羁绊 / 路径
│  ├─ chicken_sim.gd       # RefCounted 纯逻辑：农场 + 战斗 + 事件
│  ├─ chicken_art.gd       # 全部程序化图像（图集/背景/图标）
│  └─ chicken_main.gd      # 场景/视图/输入/UI/结算
├─ shaders/unit_atlas.gdshader
├─ tools/                  # smoke / balance / autoplay / perf / screenshot / video
├─ docs/                   # 参考拆解 / TECH / 迭代记录 / 截图 / 视频 / 日志 / 美术清单
├─ README.md / CREDITS.md
```

- **逻辑/视图分离**：`ChickenSim`（无 Node）可在 headless 跑完整局；主脚本只消费事件并渲染。
- **实例化**：战斗 24 只鸡 / 64 个怪槽位各 1 个 MultiMesh；首领 1 个 Sprite2D；血条/投射物/FX 用一个 overlay `_draw` + 池化 Label。复用 `game-tech/GT-G01/GT-G02/GT-G03` 的扁平数组、定步长、逻辑/视图分离经验。
- **资源**：无外部图片/模型/音频/字体文件；启动时程序化生成约 8.6 MiB 未压缩纹理；字体使用 OS SystemFont（不随包分发；发布前建议换 OFL 子集并复测 draw calls）。

## 文档 / 许可

- 参考拆解：[`docs/参考拆解.md`](docs/参考拆解.md)
- 工程说明：[`docs/TECH.md`](docs/TECH.md)
- 迭代记录：[`docs/迭代记录.md`](docs/迭代记录.md)
- 美术清单：[`docs/ART_MANIFEST.md`](docs/ART_MANIFEST.md)
- 来源/许可：[`CREDITS.md`](CREDITS.md)

本作是 T-20261130-015 的可玩 vertical slice；不是完整商业版本。无音频、无存档、单关卡；平衡为切片近似。参考视频帧只在 `/tmp`，未进入本仓库。
