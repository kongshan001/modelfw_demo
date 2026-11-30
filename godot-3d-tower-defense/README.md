# 暮苔隘口 · Emberwatch

一条环路、九座灯台、四类塔，六波来客与熔心巨像。原创 3D 塔防 vertical slice，Godot 4.6 / GL Compatibility / 1280×720。

- 引擎：Godot 4.6 stable（`4.6.stable.official.89cea1439`），GL Compatibility
- 设计分辨率：1280×720（`canvas_items` 拉伸）；截图/视频为真实 1280×720
- 资产：**0 个外部模型/贴图/音频/字体**；几何、图标、UI、音效全部运行时生成
- 参考：B 站 `BV1oa1SzYEEe`（《Fable5.2制作的仅1M的3D塔防游戏》）只用于抽象机制/构图研究；本作名称、角色、塔、地图、UI、文案、音频均原创

## 效果展示

![建造面板与射程预览](docs/shots/02_build_menu.png)

![第 5 波战斗](docs/shots/03_battle.png)

![第 6 波 · 熔心巨像](docs/shots/05_boss.png)

![10 秒演示 GIF](docs/media/emberwatch_10s.gif)

[完整 10 秒视频（MP4）](docs/media/emberwatch_10s.mp4)

> 更多真实 GPU 截图：[总览](docs/shots/01_overview.png) · [Lv3 塔面板](docs/shots/04_tower_panel.png) · [胜利](docs/shots/06_victory.png) · [失败](docs/shots/07_defeat.png) · [近景](docs/shots/08_closeup.png) · [autoplay 实跑结算](docs/shots/09_autoplay_final.png)。参考逐段拆解见 [`docs/参考拆解.md`](docs/参考拆解.md)。

## 30 秒上手

```bash
# 直接游玩（1280×720）
godot --path godot-3d-tower-defense

# 无头逻辑自测（107 项，末行 TD_SMOKE_OK）
godot --headless --path godot-3d-tower-defense -s tools/smoke_td.gd

# 真实 GPU 完整一局 autoplay（末行 TD_AUTOPLAY_OK）
godot --path godot-3d-tower-defense --resolution 1280x720 -s tools/autoplay_gpu.gd

# 720p 峰值性能（Intel HD 6000，vsync off）
godot --path godot-3d-tower-defense --resolution 1280x720 -s tools/perf_td.gd

# 8 张 1280×720 截图 / 10s 视频帧
godot --path godot-3d-tower-defense -s tools/screenshot_td.gd
godot --path godot-3d-tower-defense --resolution 1280x720 -s tools/video_td.gd
```

## 操作

| 输入 | 功能 |
| --- | --- |
| 左键点圆台 / 塔 | 选中空台打开建造面板；选中塔打开升级/出售/索敌面板 |
| 1 / 2 / 3 / 4 | 在选中空台建造：弩塔 / 重炮 / 雷塔 / 霜塔 |
| 悬停建造卡 | 显示该塔属性与 Lv1 射程预览圈 |
| U / X / T | 升级 / 出售（返还 70%）/ 切换索敌（最前/最近/最强） |
| Space | 准备阶段提前开波（按剩余时间奖励金币） |
| Tab / P / Esc | 1×→2×→3× / 暂停 / 继续 |
| R | 结算后重开 |
| M | 音效开关 |
| 滚轮 / 右键拖拽 / WASD | 缩放 / 平移 / 键盘平移 |
| Q / E | 小幅旋转视角（±13°，固定俯角） |

## 核心循环

1. **准备（18s / 之后 15s）**：点击金色圆台，用 60–95 金建塔；准备期可提前开波拿奖励。
2. **四塔克制**：弩塔单体物理、重炮 AOE 物理、雷塔链式魔法无视护甲、霜塔范围减速。锈壳怕炮/雷，疾行怕霜，集群怕炮/雷，Boss 必须集火。
3. **九台权衡**：内侧圆台能覆盖两段路，外侧只覆盖一段；位置就是收益。升级还是多建一座，是每波都要做的取舍。
4. **六波压力**：第 3 波锈壳、第 4 波唤灵者（边走边召唤骸尘）、第 6 波熔心巨像（护甲 6、减速抗性 50%、30% 血暴怒）。Boss 漏怪直接失败。
5. **结算**：20 生命；金 / 击杀 / 用时 / 灯火评分；重开刷新种子。

目标时长：普通玩家约 5–8 分钟。自动策略实测 5:27–5:39 通关。

## 技术特征

- **程序化低模**：地形、石砖路、圆台、塔、5 类敌人 + 召唤物 + Boss、门、树/石/遗迹/火盆、UI 图标全部由 Box/Cylinder/Sphere 等原语与 `SurfaceTool` 顶点色合并生成；烘焙法线光照，适配 GL Compatibility。
- **路径**：13 控制点 `Curve3D` 平滑后按弧长采样；敌人只推进距离，不走导航/物理。
- **轻量资产**：仓库内 0 个外部 GLB/贴图/音频/字体；运行时仅 2 张程序化贴图（32×32 软光、320×180 暗角）；音效在运行时合成。游戏脚本/场景/图标约 **232KB**（工具/文档/媒体另计），接近参考视频“1MB 游戏”的资产预算语义，但不宣称 Godot 二进制约 1MB。
- **性能**：静态几何合并、火盆/余烬 2 个 MultiMesh、弹丸/VFX 固定对象池、血条由 2D HUD 统一绘制。1280×720 / Intel HD 6000 / vsync off 峰值（最终采样）：**56.9 FPS avg，P95 29.23ms，draw calls avg 191.4 / max 248，34 敌 + 9 塔**；三次采样 52.7–75.5 FPS / P95 25.39–30.54ms（共享主机 load 5–9），均过 30fps 硬线（`docs/perf_td.json`）。
- **无第三方运行时依赖**。

## 自测与证据

| 项 | 结果 |
| --- | --- |
| headless 600 帧 | 0 ERROR / 0 SCRIPT ERROR |
| smoke | 107 checks / 0 failures → `TD_SMOKE_OK`（建造合法性/扣钱、索敌、护甲/魔抗、击杀奖励、波次推进、漏怪扣命、升级/出售、胜负/重开） |
| 真实 GPU autoplay 整局 | 339.9s 通关，20 生命，116 kills，0 leaks，0 ERROR → `TD_AUTOPLAY_OK` |
| 720p 峰值 perf | `TD_PERF_OK`，最终 avg 56.9 FPS / P95 29.23ms / dc max 248；三次采样 52.7–75.5 FPS |
| 截图 | 8 张 1280×720 真实 GPU + autoplay 结算 → `TD_SHOTS_OK` |
| 视频 | 10.000s / 30fps / 1280×720 H.264（1.9MB）；GIF 840×420 / 10fps / 6.0MB |

原始性能 JSON：[`docs/perf_td.json`](docs/perf_td.json)；完整命令与输出摘要：[`docs/verification.txt`](docs/verification.txt)。

## 文件与文档

```text
godot-3d-tower-defense/
├─ project.godot / scenes/main.tscn / icon.svg
├─ scripts/            # 11 个 GDScript：数据/世界/美术/相机/敌人/塔/弹丸/VFX/UI/音频/主控
├─ tools/              # smoke / balance / autoplay GPU / perf / screenshot / video / probes
├─ docs/参考拆解.md     # 视频逐段拆解、构图/色值/IP 边界、参考 vs 实现
├─ docs/TECH.md        # 架构、参数、实测、复用/新做、限制
├─ docs/迭代记录.md     # 平衡与视觉迭代、踩坑、复现命令
├─ docs/shots/         # 8 张 1280×720 截图 + 09 autoplay 截图
├─ docs/media/         # 10s MP4 + GIF
└─ CREDITS.md          # 原创声明 / 复用 / 参考边界 / 许可证
```

## 已知限制

- 程序化美术为 MVP：塔/敌人由原语合并，无骨骼/逐帧动画；敌人是整体 bob/lean + 受击闪白 + 死亡尘。
- 没有屏幕空间 bloom/DOF，用加法光晕 + 暗角模拟参考的强后期；镜头固定俯角，不自由环绕。
- 无存档、无手柄/触屏、无多语言；CJK 依赖系统字体，外放需内置 OFL 字体。
- 截图/视频为 debug API 摆位；胜利/失败模态的时间/击杀/金币为 autoplay 代表值，不是当次摆拍真实统计（详见 TECH §10）。
- 平衡基于 1 条自动策略；尚未做真人盲测/多策略胜率。

## 参考与许可

- 参考视频：`BV1oa1SzYEEe`，仅研究抽象机制/构图；未复制其角色、塔、地图、UI、文案、音频或品牌。拆解见 [`docs/参考拆解.md`](docs/参考拆解.md)。
- 复用仓库内 GT-G01/GT-G02 与 island-defense/legion-td/slot-defense 的结构模式，详见 [`CREDITS.md`](CREDITS.md)。
- Godot Engine 4.6 · MIT；系统字体按其平台许可；本项目用于内部 Demo。
