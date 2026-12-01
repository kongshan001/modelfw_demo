# 灯湾旅店 · Lantern Bay Inn

**轻度生存 × 旅店经营 · 可玩 vertical slice（Godot 4.6 / GL Compatibility / 1280×720）**

原创复刻实现：从 B 站参考视频《我的游戏正式上线了！》（`BV1bNEy6pEtz`，《梦境搁浅》）拆解出证据最强的抽象循环——**采集 / 耕种 / 射鱼 → 灶台烹饪 → 客人点单上菜 → 结账 → 擦桌 → 两天内赚够 150 金**。没有复制原游戏的名称、美术、UI、文案或音频；参考帧只放 `/tmp`，项目内资产为原创或 CC0/项目自有（见 [CREDITS](CREDITS.md)）。

## 效果展示

![庭院与旅店](shots/02_patio.png)

![烹饪面板](shots/06_cooking.png)

![夜晚湖景](shots/08_night.png)

![10 秒演示](media/lantern_bay_10s.gif)

- 10 秒 MP4：[media/lantern_bay_10s.mp4](media/lantern_bay_10s.mp4)
- 更多 1280×720 截图：`shots/01_title.png`（标题）、`03_farm.png`（菜地）、`04_guest_order.png`（客人点单）、`04b_closeup.png`（角色细节）、`05_serve_pay.png`（上菜结账）、`07_fishing.png`（湖边射鱼）、`09_result.png`（结算）。

## 玩法

1. **早上**：给菜地浇水、收获成熟作物，采香草、收鸡蛋；站到湖边按住左键瞄准水面，松开射鱼。
2. **灶台**：按 `E` 打开烹饪面板，用 5 种食材做 3 道菜（蔬菜汤 / 香草烤鱼 / 田园拼盘），托盘最多 4 份。
3. **营业**：客人从岛边走来入座点单（头顶气泡显示菜品与耐心），走到桌边按 `E` 上菜；客人吃完付钱并留下脏桌，按 `E` 擦干净才能迎接下一位。
4. **生存**：饱食随时间下降，饿了按 `F` 吃一份菜；冲刺消耗精力；饱食为 0 会掉健康，心情影响小费。
5. **打烊**：每天 150 秒；第 1 天结束进入第 2 天。两天结束（或健康归零）进入结算；按 `R` 重开。目标：**金币 ≥150 且健康 >0**。

### 操作

| 键鼠 | 行为 |
| --- | --- |
| `WASD` / 方向键 | 移动（屏幕相对） |
| `Shift` | 冲刺（消耗精力） |
| `E` | 互动（浇水 / 收获 / 采集 / 收蛋 / 烹饪 / 上菜 / 擦桌） |
| 按住左键 → 松开 | 站在湖边瞄准水面射鱼 |
| `F` | 吃一份菜 |
| `1/2/3` | 烹饪面板选择菜谱 |
| `Enter` | 开始 / 继续 / 烹饪 |
| `Esc` | 关闭烹饪面板 |
| `R` | 结算后重开 |
| `F3` | 调试层（FPS / draw calls / 状态） |

## 运行

```bash
cd godot-launch-replica
godot --path .
```

验收 / 证据：

```bash
godot --headless --path . --editor --quit
godot --headless --path . --quit-after 600
godot --headless --path . -s tools/smoke_launch.gd                 # 69 checks, LANTERN_BAY_SMOKE_OK / LAUNCH_SMOKE_OK
godot --path . --resolution 1280x720 -s tools/screenshot_launch.gd # 10 张 1280×720
godot --path . --resolution 1280x720 -s tools/perf_launch.gd       # 白天/夜晚 8s 采样
godot --path . --resolution 1280x720 -- --autoplay --autoplay-quit # 真实 GPU 自动完整一局
bash tools/build_media.sh                                          # 10s MP4 + GIF
```

### 实测结果

| 项 | 结果 |
| --- | --- |
| headless 600 帧 | 0 SCRIPT ERROR / 0 ERROR |
| smoke | **69/69**，`LANTERN_BAY_SMOKE_OK / LAUNCH_SMOKE_OK` |
| 截图 | 10 张 1280×720（真实 GPU） |
| 视频 | 10.0 s MP4（1280×720，3.6 MB）+ GIF（800×450，4.6 MB） |
| 自动完整一局（headless） | win=true，金币 333，服务 16 位，流失 0，302.5 s |
| 自动完整一局（真实 GPU，最终构建） | win=true，金币 352，服务 17 位，流失 0，302.9 s，0 ERROR |
| 720p 性能（Intel HD 6000） | 多轮：白天 **59.6–68.1 FPS / P95 22.0–28.8 ms**；夜晚 **57.1–68.2 FPS / P95 22.4–27.3 ms**；dc 237/247 |

> 性能采样时共享主机 loadavg 6–10；P95 已过 30fps 门槛；发布前建议在空载机复测 P99 与首帧。

## 内容量

- **客人 3 种**：旅人（Knight）、行商（Mage）、吟游诗人（Rogue Hooded）；3 张餐桌、每位独立订单/耐心/结账/脏桌。
- **资源 5 种**：萝卜、番茄、香草、湖鱼、鸡蛋；**菜品 3 种**；金币与心情/饱食构成成长与风险。
- **交互物**：6 块菜地、2 处香草、1 座鸡舍（2 只小鸡 + 鸡蛋）、3 处鱼群、1 个灶台、3 张餐桌、展示台/菜单牌/灯笼等装饰。
- **昼夜**：第 2 天傍晚转夜，湖面荧光睡莲、窗户/灯笼暖光、萤火虫。
- **无 Boss**：参考视频没有战斗 Boss；阶段目标为两天营业目标。

## 技术要点（详见 [TECH.md](TECH.md)）

- 纯逻辑 `InnSim`（RefCounted，无 Node）与视图分离，headless 直接可测。
- 程序化低模 + 顶点色 + 假光照；共享材质、MultiMesh 批花草/芦苇/睡莲、粒子/飘字/水花对象池、HUD 10Hz 刷新。
- GL Compatibility 真实 GPU（Intel HD Graphics 6000）：720p 实测见 TECH §7；KayKit/Foliage GLB 在 glTF 载入后改为 unshaded，规避本机 GL 直射光不可靠的问题。
- 自动试玩机器人与玩家共用交互 API，用于真实 GPU 完整一局验收。

## 资产与许可

见 [CREDITS.md](CREDITS.md)：KayKit 4 角色（CC0）、Khronos Fox（CC0 + CC-BY 4.0，需署名）、Foliage Forge 植被（项目自有）；其余全部原创；Godot MIT；无第三方运行时依赖；无音频。

## 已知限制

- 视频证据不足、未实现：船只航行、荷叶采集、牛/猪饲养、建造/室内家具、NPC 对话、石阵剧情、店员/分店。
- 目标/天数结构是根据经营常识的推断（视频未展示结算）；相机为正交、非像素级复刻；无音频/手柄/存档。
- 细节见 [TECH.md](TECH.md) §9；参考拆解见 [docs/参考拆解.md](docs/参考拆解.md)；迭代记录见 [docs/迭代记录.md](docs/迭代记录.md)。
