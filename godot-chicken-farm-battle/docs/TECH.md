# TECH · 咯咯农场 · 鸡群出征（T-20261130-015）

> 引擎：Godot 4.6 stable · GL Compatibility · GDScript · 1280×720 横屏
> 类型：养殖/编队 + 波次防守 auto-battler vertical slice
> 参考：B 站 BV1btsr6aEZS（拆解见 [`参考拆解.md`](参考拆解.md)）；只复刻抽象玩法，美术/UI/数值/品牌原创。
> 本文是工程交接与自测说明；不替代独立 QA / 美术复评。

## 1. 目标、范围与选择

- 目标：跑通「孵化/获得鸡 → 喂食/词条/等级 → 编队/阵型/羁绊 → 六波魔物 → 谷粒 → 继续孵化/升级」。
- MVP：单场景、单关卡 6 波（第 6 波首领）、8 窝名册 / 6 窝上阵 / 每窝 4 只（24 只同屏）、5 种鸡、3 种小怪 + 1 首领、词条/羁绊/阵型、失败与胜利结算、重开。
- 非目标：音频、存档/跨局成长、多关卡、联网、抽卡、剧情、移动端触控适配、3D。
- **2D 判定**：参考视频是固定 16:9 的 2D 俯视/3/4 战场，单位与 UI 均为手绘/低模 2D 精灵；本项目选择 **Godot 4.6 GL Compatibility / 2D**，以还原同类的群战读图方式，并用 MultiMesh 满足 20+ 单位 + Intel 30fps。

## 2. 文件与架构

```
Main (Node2D, scripts/chicken_main.gd)
├─ FarmWorld (Node2D)            # 1280×720 烘焙农场背景 + 7 只院子鸡 Sprite2D
├─ BattleWorld (Node2D)          # 1280×720 烘焙战场背景
│  ├─ Chicken MultiMesh          # 24 实例，逐实例类型/帧/闪白
│  ├─ Monster MultiMesh          # 64 实例（含空洞），首领单独 Sprite2D
│  ├─ Boss Sprite2D              # 4 帧 192px 图集
│  ├─ Overlay (Node2D._draw)     # 影子/血条/投射物/技能 FX/预警圈
│  └─ FloatLayer (Label pool)    # 28 个飘字
└─ CanvasLayer(10) → UIRoot (Control)
   ├─ FarmRoot / BattleRoot      # 两套 HUD
   ├─ Toast / Banner
   └─ ModalLayer                 # 帮助 / 暂停 / 结算
ChickenSim (RefCounted, scripts/chicken_sim.gd)   # 纯逻辑，无 Node
ChickenArt (RefCounted, scripts/chicken_art.gd)   # 启动时程序化生成全部图像
ChickenData (RefCounted, scripts/chicken_data.gd) # 类型/词条/阵型/怪物/波次/路径
```

- **逻辑/视图分离**：`ChickenSim` 无 Node，可在 headless 跑完整局；主脚本只消费事件并渲染。复用 `game-tech/GT-G03` 的 BattleSim 思路。
- **扁平数组 + 定步长**：鸡/怪/投射物均用 `Packed*Array`；`tick(delta)` 以 1/60 固定步长、单帧最多 12 子步；倍速只缩放模拟时间；暂停冻结。复用 `game-tech/GT-G01`。
- **事件总线**：`take_events()` 输出 `toast/hatch/feed/sell/attack/hit/monster_dead/chicken_dead/skill/heal/leak/boss_*/wave_*/result` 等；视图不直接读私有逻辑。
- **捕获模式**：`set_capture_mode(true)` 停掉自动 tick；工具用 `capture_step(dt)` / `tool_advance` 手动步进，保证截图/GIF 可复现。
- **入口**：`scenes/main.tscn` 只有 `Main` 节点，世界/UI 全部程序化构建；无外部场景/贴图/音频。
- **对象池**：飘字 28 个 Label 复用；FX 数组上限 90；无逐单位 Node（战斗视图仅 2 个 MultiMesh + 1 首领 Sprite + overlay）。

## 3. 数据与公式（`scripts/chicken_data.gd`）

### 3.1 五种鸡（每窝 4 只；下为每只 L1 基础值）

| id | 名称 | 定位 | HP | 攻击 | 攻速间隔 | 射程 | 技能（CD） |
| --- | --- | --- | ---: | ---: | ---: | ---: | --- |
| iron | 铁羽卫 | 前排 | 190 | 9 | 1.15s | 80 | 铁壁：整窝 40% 最大生命护盾 4s（10s） |
| pecker | 啄啄兵 | 近战 | 95 | 13 | 0.55s | 66 | 三连啄：对最近目标 3.2× 攻击（8s） |
| slinger | 弹弓手 | 远程 | 70 | 17 | 1.20s | 300 | 穿云箭：前方一线最多 4 个目标 1.8×（9s） |
| healer | 药草鸡 | 辅助 | 80 | 4 | 1.80s | 240 | 咕咕鼓舞：全队 15% 生命 + 攻速 20% 4s（11s）；普攻为治疗 |
| bomber | 爆竹鸡 | 特殊 | 90 | 20 | 1.90s | 270 | 轰天大爆：≤100 半径 2.2× + 0.8s 眩晕（9s）；普攻为 62 半径蛋雷 |

- 每窝 4 只；上阵最多 6 窝（24 只）。等级 Lv1–5：HP ×(1+0.22(L−1))、ATK ×(1+0.20(L−1))、攻速间隔 ×max(0.5, 1−0.02(L−1))、射程 +3(L−1)。
- 孵化：14 谷，随机 5 种之一 + 随机 1 词条；名册上限 8。喂食：12 + 8(L−1) 谷；卖出：8 + 6(L−1) 谷。
- 词条（6）：健壮 HP×1.25 / 快啄 间隔×0.85 / 锐喙 攻击×1.18 / 远眺 射程×1.22 / 群胆 全队攻击×1.08（光环，不叠加）/ 嗜血 造成伤害回复 18%。
- 羁绊（4）：≥2 铁羽卫 → 全队 HP×1.10；≥2 弹弓手 → 弹弓攻击×1.18；≥2 药草鸡 → 治疗×1.35；≥3 种鸡 → 全队攻速间隔×0.92。
- 阵型（3）：锋矢 攻击×1.15 / HP×0.92；方圆 HP×1.20 / 攻击×0.92；雁行 远程射程 +60 / 远程攻击×1.10 / HP×1.05。
- 每窝锚点由阵型提供（6 个锚点），再按类型 `prefer_x` 前后错位；每窝 4 只以固定三角偏移围绕锚点。

### 3.2 魔物与波次

| id | 名称 | 档位 | HP | 攻击 | 间隔 | 移速 | 射程 | 漏怪扣耐久 | 击杀谷粒 |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| slime | 黏黏怪 | 小怪 | 62 | 7 | 1.2s | 44 | 38 | 1 | 1 |
| fang | 牙牙兽 | 小怪 | 100 | 11 | 0.9s | 82 | 44 | 1 | 2 |
| golem | 独眼岩 | 精英 | 560 | 26 | 1.6s | 36 | 52 | 4 | 5 |
| boss | 荒原角王 | 首领 | 3400 | 44 | 2.0s | 28 | 120 | 10 | 30 |

- 6 波共 96 个基础刷怪 + 首领召唤：W1 8 黏黏；W2 10 黏黏 + 3 牙牙；W3 8+6+1 独眼岩；W4 10+8+2；W5 12+10+3；W6 首领 + 8 黏黏 + 4 牙牙 + 2 独眼岩。
- 每波 HP ×(1+0.08(W−1))、攻击 ×(1+0.05(W−1))；首波延迟 3.0s，清波后 2.6s 下一波；清波 +4+波数谷粒；胜利额外 +20。
- 首领：≤50% 生命召唤 4 只黏黏（一次）；近身每 5.5s 重砸（0.85s 预警、140 半径、0.9× 攻击 + 屏震）；**免疫击退/硬直**，避免被远程永久钉在射程边缘（见迭代记录）。
- 魔物沿 12 节点折线路径从右侧林子走向鸡舍；在最近鸡的 `射程+16` 内停下攻击；到 x≤180 时扣鸡舍耐久并消失。鸡舍 20 耐久，归零判负。
- 胜负：所有波刷完 + 场上无魔物 → 胜利；鸡舍耐久 ≤0 → 失败。结算后「再来一局」用同名册重开，「返回农场」继续孵化/升级；失败可「新开一档」。

### 3.3 战斗索敌与技能

- 每只鸡 0.55–1.9s 攻击间隔；在自身射程内找最近魔物；弹弓/爆竹投掷投射物；近战立即结算；药草鸡普攻改为治疗最低 HP 比例队友。
- 技能按窝冷却，自动在条件满足时释放；技能事件驱动顶部 toast + FX/横幅。技能不影响阵型/编队规则。
- 伤害/治疗全部走同一 RNG（±5% 不启用于当前版本；固定伤害便于回归）；击杀有谷粒、羽毛/尘 FX、飘字；首领/精英死亡触发 0.05/0.12s 命中停顿与屏震。

## 4. UI 与信息层级（1280×720）

- **农场**：顶部标题/谷粒/鸡窝数/上阵数/帮助；左侧鸡舍 diorama（院子鸡、孵化按钮）；中部 2×4 名册卡（类型/Lv/词条/属性/上阵-喂食-卖出）；右侧 6 行出战鸡群（撤下）+ 4 条羁绊；底部阵型 3 按钮 + 大号「出发！」。孵化/满窝/谷粒不足的提示在按钮下动态替换。
- **战斗**：左「鸡舍 20/20」耐久条；中「第 N/6 波」+ 6 个进度 pip + 剩余怪/击杀；右谷粒/击杀/暂停 II/倍速 ×1-3；底部 6 个鸡群 chip（类型/Lv/词条/4 只存活点/HP 条）；首领阶段顶部额外显示「荒原角王 xx%」血条；toast 在顶部栏下方 / 农场左侧 diorama。
- **模态**：帮助（玩法、词条、羁绊、快捷键）、暂停（继续/返回农场）、结算（胜利/失败、用时/击杀/漏怪/耐久/谷粒、再来一局/返回农场/新开一档）。暂停覆盖层全屏遮罩，`sim.paused` 冻结逻辑。
- 配色：深绿半透明面板 `#1c2617`/`#283719`、奶油文字 `#f6efdd`、谷粒金 `#f3c453`、操作橙 `#ee8c3c`、玩家绿 `#93d45f`、危险红 `#e05a4e`、词条紫 `#c09cea`、治疗青 `#5fcbb3`。正文与面板对比 ≥4.5:1（奶油/深绿约 10:1，金/深绿约 8:1）。
- **字体**：`SystemFont`（PingFang SC / Hiragino Sans GB / Noto Sans CJK SC / Microsoft YaHei / WenQuanYi / Noto Sans SC）。不随包分发字体，避免 OFL 子集缺字问题；代价是 UI 文本 draw call 比打包 FontFile 高（见 §6）。
- 输入：空格 出发/暂停、1/2/3 阵型、M 倍速、R 结算后重开、H 帮助；鼠标按钮为主。

## 5. 程序化美术（`scripts/chicken_art.gd`）

| 资产 | 尺寸 | 生成方式 | 用途 |
| --- | --- | --- | --- |
| `chicken_atlas` | 256×320 | 2× 超采样 → Lanczos；5 种 ×4 帧（待机/啄/攻击/受击） | MultiMesh + 卡片头像 |
| `monster_atlas` | 320×240 | 黏黏怪/牙牙兽/独眼岩 ×4 帧 | 怪物 MultiMesh |
| `boss_sheet` | 768×192 | 4 帧 192px 角王（待机/步/重砸/受击） | 首领 Sprite2D |
| `farm_bg` | 1280×720 | 天空/远山/草地/鸡舍/栅栏/土路/树/花 | 农场背景 |
| `battle_bg` | 1280×720 | 草地/折线土路/右侧林子/岩石/草垛/鸡舍/暗角 | 战斗背景 |
| `icons` | 256×32 | 8 个 32px 图标：谷粒/心/蛋/骷髅/旗/星/羽毛/爪印 | HUD/卡片 |

- 全部图像在运行时用 `Image` 绘制（圆/椭圆/线/三角/渐变 + 轻噪点），无外部 PNG/GLB/音频；不引入第三方运行库。
- 运行期未压缩纹理约 **8.6 MiB VRAM**（鸡 0.33 + 怪 0.31 + 首领 0.59 + 两张背景 7.37 + 图标 0.03 MiB，RGBA8）；仓库内无这些二进制，只有生成代码。
- 角色语言：奶油色鸡身 + 红冠/橙喙 + 深棕描边；铁羽卫（灰盔+木盾）、啄啄兵（红头带）、弹弓手（草帽+弹弓）、药草鸡（叶子+药袋）、爆竹鸡（引线+蛋雷）。魔物：绿黏黏、紫牙牙、独眼岩、棕色角王；与绿色农场背景明度/色相分离。`docs/ART_MANIFEST.md` 有清单。

## 6. 性能与证据

### 6.1 性能口径

- 1280×720；`SubViewport` 原生渲染（真实 GPU）；vsync off、`Engine.max_fps=0`；60 帧预热 + 480 帧采样；GL Compatibility / Intel HD Graphics 6000。
- 场景：演示名册 24 只鸡 + 第 6 波首领 + 16 只摆位怪，`sim.speed=0.25` 保持密度；UI 全部可见。
- 结果 `docs/perf_T-20261130-015.json` / `docs/logs/perf_T-20261130-015.log`：

| 指标 | 值 |
| --- | ---: |
| 平均 FPS | **96.0** |
| P50 帧时 | 10.24ms |
| P95 帧时 | **14.63ms** |
| P99 帧时 | 18.90ms |
| 最低 FPS（单帧） | 33.3 |
| Draw calls 平均/峰值 | **122.7 / 154** |
| 峰值单位（鸡+魔物） | **41**（24 鸡 + 17 怪） |
| 节点 / 对象 | 300 / 2363 |

- 结论：1280×720 / Intel HD 6000 余量充足；P95 14.63ms 远优于 30fps 硬线 33.3ms。draw calls 高于「打包字体」项目的 ~125 目标值但低于峰值 450–550；主要成本是 SystemFont 文本与卡片，单位/背景只有 2 个 MultiMesh + 1 张背景 + overlay。
- 说明：机器为共享环境，其他 worker/浏览器会带来波动；正式复测应 fresh 进程、记录 loadavg。当前 480 帧样本的中位数/P95 足够稳定。

### 6.2 真实 GPU 全流程

- `docs/logs/autoplay_T-20261130-015.log`：演示名册 ×3 倍速打完整局，
  **win=true，real 52.9s，battle 154.6s，100 kills，0 leaked，coop 20/20，grain 437**；0 SCRIPT ERROR。
- `docs/shots/09_autoplay_victory.png` 为该局真实结算截图（1280×720）。
- 平衡回归 `docs/logs/balance_T-20261130-015.log`：

| 阵容 | 结果 | 时长 | 波 | 击杀/漏怪 | 鸡舍 | 存活 |
| --- | --- | ---: | ---: | --- | ---: | ---: |
| 起手四窝 L1 | lose | 179.3s | 6 | 74 / 11 | 0 | 6/24 |
| 只上两窝 L1 | lose | 96.2s | 3 | 13 / 20 | 0 | 4/24 |
| 演示名册 6 窝 | win | 153.0s | 6 | 100 / 0 | 20 | 24/24 |
| 六窝 L1 | win | 173.7s | 6 | 100 / 0 | 20 | 24/24 |
| 六窝弹弓 L3 | win | 121.2s | 6 | 100 / 0 | 20 | 22/24 |

## 7. 测试与验收

| 命令 | 结果 |
| --- | --- |
| `godot --headless --path godot-chicken-farm-battle --quit-after 600` | 0 ERROR（`docs/logs/headless_boot_T-20261130-015.log`） |
| `godot --headless --path godot-chicken-farm-battle -s tools/smoke_chicken.gd` | **CHICKEN_SMOKE_OK checks=174** |
| `godot --headless --path godot-chicken-farm-battle -s tools/balance_chicken.gd` | CHICKEN_BALANCE_OK cases=5 |
| `godot --path godot-chicken-farm-battle --resolution 1280x720 -s tools/autoplay_chicken.gd` | win=true，0 ERROR |
| `godot --path godot-chicken-farm-battle --resolution 1280x720 -s tools/perf_chicken.gd` | CHICKEN_PERF_OK（avg 96.0 / P95 14.63ms） |
| `godot --path godot-chicken-farm-battle --resolution 1280x720 -s tools/screenshot_chicken.gd` | 8 张 1280×720 + 09 自动局截图 |
| `godot --path godot-chicken-farm-battle --resolution 1280x720 -s tools/video_chicken.gd` | 150 帧 @15fps → `docs/media/chicken_demo.mp4` / `.gif` |

**Smoke 覆盖（174 项）**：数据完整性；起手 4 窝自动上阵；孵化扣费/上限/种子复现；喂食费用/满级/成长倍率；卖出返还与自动下阵；上阵 6 窝上限/撤下/不存在；三种阵型 HP/射程倍率；4 种羁绊与群胆光环倍率；开战 24 只鸡；3.2s 第 1 波；自动索敌/近战/远程/技能；击杀谷粒；清波事件；漏怪扣耐久；耐久归零判负；首领 50% 召唤与重砸预警/伤害；真清场判胜与胜利奖励；×1/×3 时间缩放；暂停冻结；撤退保留谷粒；重开重置；主场景 UI 实际按钮信号（孵化/阵型/出发/暂停/倍速）与 8 卡位/6 行/3 阵型/6 chip/结算/返回农场。

## 8. 复用与新增（复刻硬门禁）

- **复用**：
  - `game-tech/GT-G01`（Swarmforge）：扁平 `Packed*Array` + 固定步长 + MultiMesh 单位渲染 + 对象池思路；本项目 24/64/48 上限，draw calls 122.7 avg。
  - `game-tech/GT-G03`（修仙 auto-battler）：`RefCounted` 逻辑/视图分离、事件总线、固定种子、capture 模式；本项目 `ChickenSim` 直接复用该结构。
  - `game-tech/GT-G02`（Legionfall）：波次/核心血量/胜负/重开与「每单位 Node 会爆」的教训；本项目从一开始就用 MultiMesh + overlay 而非逐单位 Node。
  - 参考仓库同级工程：`godot-swarm-autobattler` 的 MultiMesh/事件/性能口径，`godot-cultivation-autobattler` 的 sim/tool 模式，`godot-slot-defense` 的截图/perf 工具模式。
- **新做**：养殖—编队—守舍循环、孵化/喂食/词条/羁绊/阵型、5 种鸡/4 种魔物/6 波、农场与战场程序化美术、全部 UI 与数值、MultiMesh 2D 图集 shader、测试/截图/视频/性能工具。
- **未复用**：`game-assets/` 的 KayKit/Fox/Tripo 等 3D 资产（本项目为 2D 手绘风，且不需要 GLB）；`asset_ids: []`；没有下载/复制任何参考游戏素材。

## 9. 已知限制 / 风险

1. **无音频**：任务未要求；未做叽叽/音效，避免版权与音频依赖。
2. **单关卡 / 无存档**：6 波 + 首领，结算后可回农场继续；刷新页面重置。跨局成长/多关卡不在本切片。
3. **字体**：使用 OS SystemFont，未随包分发字体；机器无 CJK 字体时会回退/缺字。打包发布应改为 OFL 子集 FontFile，并按 §6 重新测 draw calls。
4. **平衡是切片近似**：起手 L1 四窝会在第 6 波失败，六窝 L1 可通关；演示名册无伤通关。不是完整经济/难度曲线；数值可热改 `chicken_data.gd`。
5. **单位不移动（防守站位）**：鸡在锚点附近攻击/扑腾，不追怪；魔物沿固定折线路径进攻。没有寻路/碰撞/分离；这是为了 20+ 单位的可读性与性能。首领重砸的视角是固定 2D。
6. **首领免疫击退/硬直**：否则被 4 个弹弓手永久钉在射程边缘（v1 缺陷，见迭代记录）；这是有意规则，不是遗漏。
7. **UI 小字**：卡片词条/羁绊 9–10px，在 1280 1080p 下可读；若降到 720p 窗口需重排/放大。25% 缩略只保证图标/颜色/层级。
8. **性能测试为 SubViewport 离屏真实 GPU**：不是窗口合成 FPS；窗口下可能受其他进程/窗口遮挡影响。共享机器负载会带来波动。
9. **无独立 QA / 美术复评**：本报告是 engineer 自测；发布前仍需独立 QA 与美术复评（按仓库门禁）。
10. **参考视频只到 1080p 匿名流**：战斗单位小、部分数值看不清；拆解中已标推断/未确认。

## 10. 交付物 / 命令

```bash
# 运行
godot --path godot-chicken-farm-battle

# 无头启动 + smoke
godot --headless --path godot-chicken-farm-battle --quit-after 600
godot --headless --path godot-chicken-farm-battle -s tools/smoke_chicken.gd

# 平衡 / 全流程 / 性能 / 截图 / 视频
godot --headless --path godot-chicken-farm-battle -s tools/balance_chicken.gd
godot --path godot-chicken-farm-battle --resolution 1280x720 -s tools/autoplay_chicken.gd
godot --path godot-chicken-farm-battle --resolution 1280x720 -s tools/perf_chicken.gd
godot --path godot-chicken-farm-battle --resolution 1280x720 -s tools/screenshot_chicken.gd
godot --path godot-chicken-farm-battle --resolution 1280x720 -s tools/video_chicken.gd
# 视频帧编码
ffmpeg -y -framerate 15 -i /tmp/chicken_video/frame_%04d.png -c:v libx264 -pix_fmt yuv420p -crf 20 -movflags +faststart docs/media/chicken_demo.mp4
```

- 截图：`docs/shots/01_farm.png` … `08_hatch.png` + `09_autoplay_victory.png`（均 1280×720）。
- 视频：`docs/media/chicken_demo.mp4`（10s，1.1MB）+ `chicken_demo.gif`（10s，800×450，10fps，3.2MB）。
- 日志：`docs/logs/`。

## 11. 许可 / 来源

- 代码、数值、角色、场景、UI、文案、程序化图像：本项目原创。
- 参考视频只做抽象机制/视觉语言研究；没有复制《全军出鸡》的名称、角色、UI、数值、音频、素材或品牌；参考帧只在 `/tmp`，未入库。
- 引擎 Godot 4.6（MIT）；无第三方运行时库；字体由 OS 提供，不随包分发。
- 复用 `game-tech/GT-G01/GT-G02/GT-G03` 的结构与经验，未复制其资产/角色/UI。
- 详见 `CREDITS.md` 与 `docs/ART_MANIFEST.md`。

---

*T-20261130-015 · 2026-12-01 · game-engineer（worker）*
