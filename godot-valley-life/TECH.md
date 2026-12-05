# TECH — 河谷旅人营地 · 灯下渡口（Godot 4.6 vertical slice）

> 任务：**T-20261205-003**（父线程 **T-20261205-002**，设计 brief）
> 引擎：**Godot 4.6 stable** · **GL Compatibility** · 1280×720 · 无第三方运行时依赖
> 依据：`docs/养成玩法brief.md` §4/§5/§6；场景复用 **T-20261205-001 `godot-lighting-layers`**
> 相关：[README](README.md) · [迭代记录](docs/迭代记录.md) · [来源与效果对照](docs/复刻来源与效果对照.md) · [balance_sim.json](docs/balance_sim.json) · [perf.json](docs/perf.json)

## 1. 交付范围

- 可玩 **Day 1 → Day 7** 的 3D 养成 vertical slice：采集（6 节点）→ 烹饪（5 道菜）→ 挂灯（3 灯位 + 不挂）→ 招待（6 类客人，日程固定）→ 夜间升级（3 设施 × L2）→ 下一日 / 河灯会 / 失败补办 / 重开。
- 复用十层光照河谷场景；新增营地、采集点、可操控玩家、固定跟随相机、交互提示、中文 HUD/面板、四时段光照。
- 真实 GPU autoplay 可完成 Day 1 全循环；两条流派 `balance_sim` 均可过河灯会。

## 2. 复用 / 新做（tech_refs / asset_ids）

| 类别 | 内容 |
| --- | --- |
| `tech_refs` | **GT-R16**（十层光照分层/参数/三机位/差异验收）、**GT-R17**（Godot GL 十层 fallback）、**GT-T01**（任务→README 媒体→验收门禁） |
| `asset_ids` | **无**。没有用 `game-assets/` 的 GLB；场景/角色/道具全部程序化。 |
| 直接复用 | `godot-lighting-layers` 的 `world.gd`（地形/水/瀑布/桥/踏脚石/树/草/灯/小旅人/影/AO）、10 个 shader、GL fallback 参数与视觉基线。复制到本项目后修改，**未改原 `godot-lighting-layers` 工程**。 |
| 新做 | `game_data.gd` 数值表；`day_sim.gd` 纯逻辑；`main.gd` 玩家/相机/交互/四时段/UI/面板/autoplay/测试钩子；营地/灶台/招牌/挂布/6 采集点/3 灯位/客人换色/交互光圈 shader；smoke/balance/perf/screenshot/media 工具。 |
| 未使用 | 不使用原 APK / 参考游戏的素材、角色、品牌、UI、图标、文案、数值表达；无 CDN/addons/音频/第三方字体文件。 |

## 3. 架构

```text
game_data.gd   —— 只读数值表（RefCounted，static）
day_sim.gd     —— 纯逻辑（RefCounted）：资源/篮子/菜/客人/灯位/升级/时间/结算/重开
main.gd        —— 3D + UI 接线：环境/光照/相机/玩家/交互/客人可视化/面板/事件/autoplay
world.gd       —— 程序化场景 + 营地/采集点/灯位/客人人形；复用光照接口
tools/         —— headless smoke / balance / perf / screenshot / media
```

- **逻辑/视图分离**：`DaySim` 不依赖 Node，smoke 与 balance_sim 直接驱动；`main.gd` 只把状态映射到 3D/UI。
- **确定性**：客人池按日固定；灯位只做优先级排序 + 价格/小费修正 + 节日灯位门槛，不做随机概率。
- **数值可调**：所有资源/成本/时长/客人/灯位/日程/时段参数在 `game_data.gd`；改数值不需要改逻辑。
- **事件流**：`DaySim.take_events()` → `main._drain_events()` → toast/灯光/客人/面板同步；UI 每 0.1 s 刷新一次。

## 4. 场景 / 玩家 / 交互 / 相机

### 4.1 空间

| 区域 | 位置（世界坐标 x,z） | 内容 |
| --- | --- | --- |
| 营地 | 约 (4.2, 12.6) | 灶台 (3.3,13.45)、桌 (5.45,13.15)、3 客凳、招牌 (2.35,12.05)、挂布木架、营地灯 (4.8,12.0) |
| 桥头灯 | (4.45, 2.45) | 新增灯柱；客人从桥西头过桥进入 |
| 渡口灯 | (3.25, 6.2) | 沿用 T-20261205-001 的既有吊灯（东岸、踏脚石旁） |
| 采集点 | 河湾鱼篓 (2.95,4.55) / 渡口鱼梁 (-2.95,6.35) / 草地野菜 (2.9,14.4) / 老柿子树 (-5.25,4.05) / 石滩香菇 (-4.55,9.15) / 柴堆 (-6.55,11.85) | 6 个程序化小道具 + 地面光圈 + 单行标签 |
| 玩家出生 | (5.8, 14.4) | 营地南侧；固定 3/4 跟随相机 |

### 4.2 移动与过河

- `WASD/方向键`，3.4 m/s；`_walkable` 阻止进入河面（`|x|<2.22`），桥面带（`z≈1.0 ±0.86`）与踏脚石带（`z≈8.1 ±0.64`）可通行。
- 高度：`world.surface_y()` 返回桥面 1.23 / 踏脚石 0.36 / 地形 `height_at+0.02`；玩家 y 平滑跟随（12/s），不写物理刚体。
- 玩家模型复用“小旅人”：走路腿/臂摆动、身体轻起伏；黄昏挂灯前右手侧小提灯（发光球 + 光晕），挂灯后关闭。
- 客人：同一套低模人形换 coats/scarf/hat/pack；从桥西头沿折线路径走到客凳，离场反向走；无坐下骨骼动画。

### 4.3 相机

- 固定 3/4 跟随：位置 = 玩家 + (0, 4.6, 8.2)，看向玩家 + (0, 0.9, 0)，FOV 46；指数平滑。
- 相机高于地形 ≥1.2 m；不自由环绕、不做第一人称。
- 服务事件轻 shake（trauma²，`h_offset/v_offset` 正弦），不移动玩家/碰撞。
- 截图/媒体用照片机位：`camp / camp_close / bridge / bridge_lamp / bridge_dusk / bridge_lit / stones / ferry / fish / wide / night_camp / festival`；`set_photo_mode("follow")` 恢复。

### 4.4 交互

- 每帧找最近交互物（<=2.55 m）：采集点 / 灶台 / 未挂的灯位 / 等待中的客人；只显示一个底部提示。
- 地面光圈只在 8 m 内显示；世界标签只显示 **当前激活交互**（桥头/渡口/营地灯除外：已挂灯且 8 m 内显示“已挂”）。
- 采集光圈在成功后做 1.35 → 1 的 back tween；上菜/升级有金币/资源闪白与轻 shake；不弹只读文字。
- 夜晚/结算/结果面板会隐藏其余 HUD；烹饪面板打开时隐藏客人面板/提示；`H` 隐藏全部 UI（截图用）。

## 5. 四时段光照（接入原十层滑杆）

| 时段 | 太阳角/能量 | 冷暖 | 雾 | 曝光 | 辉光 | 调色/暗角 | 玩法读数 |
| --- | --- | ---: | ---: | ---: | ---: | --- | --- |
| 晨 | 35° / 1.55 | 0.55 | 0.024 | 0.95 | 0.50 | 饱和 0.90 / 暗角 0.45 | 露水/远山雾；找采集点 |
| 午 | 33° / 1.80 | 0.60 | 0.012 | 0.90 | 0.35 | 饱和 0.92 / 暗角 0.40 | 水面高光；路线清晰 |
| 暮 | 155° / 1.35 | 0.90 | 0.020 | 1.00 | 1.10 | 饱和 0.88 / 暗角 0.60 | **挂灯时刻**；客人剪影 |
| 夜 | 155° / 0.30 | 0.95 | 0.026 | 1.12 | 1.45 | 饱和 0.84 / 暗角 0.68 | 灯=亮源；结算/升级 |

- 每时段 1.2 s smoothstep 插值；切时段时 `world.set_lighting` + 天空 + tone/glow/grade 同步。
- 天气只做视觉“晴/薄雾”（第 2、5 天 +0.005 雾密度），无玩法惩罚（P2 四季/雨雪未实现）。
- GL 限制沿用父项目：直射光/SSAO 本机不可用；视觉靠 unshaded 自算光照 + 贴合地形投影影条带 + 顶点/接触 AO；保留规范 `DirectionalLight3D/OmniLight3D` 参数。
- 灯：`world.set_lamp_lit(key,on)` 控制玻璃/灯芯 emission、加法光晕、OmniLight；夜幕下暖光与蓝夜分离；灶台烹饪时蒸汽+火光。

## 6. 数值与成长（详见 `scripts/game_data.gd`）

- **篮子 6 格**（4 种食材共享）；木柴进材料钱包（brief §4.9 Day1 手算口径）。
- **初始**：铜钱 10、灯油 4、木柴 2、口碑 0；灯油上限 6，油价 2 钱。
- **5 道 MVP 菜**：清汤鱼 8 / 山菌汤 7 / 蜜渍山果 6 / 果香烤鱼 10（灶台 L2）/ 柿香菌煲 9（灶台 L2）；R6 为 P1。
- **烹饪**：L1 10 s、排队 1；L2 7 s、排队 2；开火即扣食材，跨夜完成。
- **客人**（成本/收益核心）：阿川（鱼汤 8+2，35 s）、柳担（山果 6+3，30 s，解锁买油）、沈篓（鱼汤/烤鱼 10+3，30 s，次日鱼节点 +1）、青弦（菌汤 7+5，40 s，口碑 +3）、陆丰（烤鱼 11+4，35 s）、河灯婆婆（菌煲 9+8，45 s）。客房 L2 再加 5 s 耐心。
- **灯位**：桥头（商旅小费 +1）、渡口（鱼价 +2，渡口 L2 再 +1）、营地（每位小费 +1）、不挂（只来 1 位，口碑 −1）；纯排序/修正，无随机。
- **设施 L2**：灶台 35+4；客房 40+5；渡口 30+4。**每晚只能升一条线**。
- **7 天平衡**（`balance_sim.json`，完美操作）：两条路线均过河灯会；渡口鱼宴 113 钱 / 38 口碑；营地甜点 145 钱 / 38 口碑。全满意日 D1–D6 口碑 31，D7 +7 = 38；门槛 30 允许 4 次失误。
- **失败前进**：河灯会失败保留设施/口碑，第 8 天补办；不重开、不清档。

## 7. UI

- 中文 SystemFont 回退；原创建材：深木/羊皮纸暖色，金色描边；不使用参考游戏 UI。
- 布局（1280×720）：
  - 左上：标题、第 N 天/时段/时钟/秋/天气、时段进度条、目标（14–18 px，自动换行）。
  - 右上：铜钱/灯油/口碑/木柴、画质下拉、FPS/dc/tris、隐藏 UI。
  - 右侧：客人卡（名字、想吃的菜、耐心条、过桥/等待/满足/离开）。
  - 左下：篮子 6 格 + 5 道成品菜计数。
  - 右下：收工→黄昏 / 进入夜晚 / 今晚不挂灯 / 买灯油 / 重开。
  - 底部：单一交互提示（18 px）；烹饪面板（5 道菜、进度、排队）；夜间结算 + 3 设施升级 + 买油 + 下一天；河灯会结果/重开。
- 冷却/禁用：资源不足、今晚已升级、锅满、灶台未解锁都会直接禁用按钮并给 toast。
- **已知偏差**：资源栏数字 16 px（brief 建议 ≥18）；交互提示 18 px；在 1280×720 可读，记录为 minor。

## 8. 性能（真实 GPU）

采样：**Intel HD Graphics 6000 / OpenGL 4.1 / GL Compatibility / SubViewport 1280×720 / vsync off / 预热 75 + 采样 300 帧**；第 7 天黄昏、3 客人、UI 可见；loadavg `n/a`。原始数据 [`docs/perf.json`](docs/perf.json)。

| 画质 | 平均 FPS | 平均 | P95 | P99 | 最大 | dc | tris |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 高 | **101.0** | 9.90 ms | **15.27 ms** | 22.55 ms | 30.60 ms | 131 | 50,786 |
| 中 | **96.1** | 10.40 ms | **16.82 ms** | 23.08 ms | 31.18 ms | 129 | 50,466 |
| 低 | **85.8** | 11.65 ms | **21.36 ms** | 31.10 ms | 32.59 ms | 128 | 49,592 |

- 目标 Intel 30 FPS+ / P95 ≤33.3 ms，三档均远超；低画质关闭 AO 贴片、辉光 45%、阴影精简；低档 FPS 受共享机噪声影响，不据此得出“低档更慢”的结构结论。
- 截图工具里的 10 FPS 是 `--fixed-fps 60` 写盘瞬间读数，不是性能结论。
- 世界 tris 约 50.8k、dc 131（UI 占约 100+），较父项目 +10k tris/+9 dc，符合新增营地/客人/UI 的预期。

## 9. 验收（本任务实际执行）

| # | 项 | 结果 |
| ---: | --- | --- |
| A1 | Day 1 可完成“采→炊→挂灯→上菜→升级/下一日” | **真实 GPU autoplay**：篮子 6/6、2 道菜、2 客人、收入 21、口碑 4、第 2 天，0 ERROR |
| A2 | 7 天可走完；河灯会可达；失败可第 8 天补办 | `balance_sim` 2/2 路线 win；smoke 覆盖 fail → day 8 |
| A3 | 至少 2 条可行升级路线 | 渡口鱼宴 113 钱 / 38；营地甜点 145 钱 / 38，均 `pass=true` |
| A4 | 首次交互 ≤60 s | 出生点到河湾鱼篓 ~2 m，交互范围 2.55 m；autoplay 首采 <1 s（人类未计时） |
| A5 | 有意义的取舍 | 设计/实现提供：6 格篮子、灯位、每晚一条升级线；**未做 5 人 playtest** |
| A6 | 性能 1280×720 / Intel ≥30 FPS | 高 101.0 FPS / P95 15.27 ms；中 96.1 / 16.82；低 85.8 / 21.36；dc 131 |
| A7 | headless 0 ERROR；smoke ≥60 项且末行 OK | 600 帧 0 ERROR；**161 checks / 0 failures**，`VALLEY_LIFE_SMOKE_OK` |
| A8 | ≥6 张 1280×720 + 10 s GIF/MP4 | **10 张**截图；MP4 10 s/1.4 MB；GIF 10 s/4.2 MB |
| A9 | 场景复用；四时段光照；不新造河水/树木 | 复用 world/shaders；四时段参数接入；新增仅营地/道具/灯位/客人 |
| A10 | 原创可追溯 | [CREDITS.md](CREDITS.md) / [来源对照](docs/复刻来源与效果对照.md)；无 APK/第三方素材 |

```bash
# 实际跑过的命令（退出码 0）
godot --headless --path . --editor --quit
godot --headless --path . --quit-after 600
godot --headless --path . -s tools/smoke_valley_life.gd          # 161 / 0, VALLEY_LIFE_SMOKE_OK
godot --headless --path . -s tools/balance_sim.gd                 # 2/2, BALANCE_SIM_OK
godot --path . --resolution 1280x720 --quit-after 1800 -- --autoplay  # VALLEY_LIFE_AUTOPLAY_DONE
godot --path . --resolution 1280x720 -s tools/perf_valley_life.gd # PERF_VALLEY_LIFE_OK
godot --path . --resolution 1280x720 --fixed-fps 60 -s tools/screenshot_valley_life.gd  # 10 shots OK
godot --path . --resolution 1280x720 --fixed-fps 30 --write-movie /tmp/valley.avi --quit-after 336 -- --movie
bash tools/build_media.sh /tmp/valley.avi
```

**smoke 覆盖**：初始/采集/节点耗尽/篮子 6 格/木柴不占篮/烹饪扣料/队列/10 s 出锅/L2 解锁/成本/每晚一条线/客房容量/耐心 +5/渡口鱼次数/挂灯时段/无油/不挂灯/完美 vs 60% vs 无菜/超时/买油/沈篓次日鱼/日循环/河灯会 3 位全满意/口碑不足/失败第 8 天/重开/主场景 6 节点 3 灯 5 菜/UI/场景复用/11 shader 编译。

## 10. 复现 / 工具

- `tools/smoke_valley_life.gd`：纯 DaySim + 主场景节点/UI/shader 检查；末行 `VALLEY_LIFE_SMOKE_OK`。
- `tools/balance_sim.gd`：两条路线逐日模拟并写 `docs/balance_sim.json`；末行 `BALANCE_SIM_OK`。
- `tools/perf_valley_life.gd`：SubViewport 1280×720 高/中/低采样，写 `docs/perf.json`；末行 `PERF_VALLEY_LIFE_OK`。
- `tools/screenshot_valley_life.gd`：10 张 1280×720 真实 GPU 截图；末行 `VALLEY_LIFE_SHOTS_OK`。
- `tools/build_media.sh`：AVI → MP4/GIF。
- 测试钩子：`debug_setup(day, phase_key, opts)`、`debug_serve_waiting()`、`debug_end_dusk()`、`debug_next_day()`、`debug_advance(dt)`、`debug_set_clean(on)`、`debug_capture_mode(on)`、`get_state()`。

## 11. 与 brief 的差异 / 假设 / 已知限制

1. **原 APK / 原循环未收到**：本作按 brief 原创；后续给录屏/APK 再对齐。不是 1:1 复刻。
2. **木柴不占篮子**（材料钱包）；篮子只装 4 种食材——与 brief §4.9 Day1 手算一致，但与 §4.1 表格“木柴占格”有字面差异。
3. **季节/天气为 P2**：只有四时段 + 视觉晴/薄雾；没有四季/雨雪/生存条。
4. **灯位过滤是确定性的**：偏好排序 + 小费/鱼价修正 + 河灯会“桥头/营地才来河灯婆婆”；不做随机客人抽卡（brief §6.4 可复现）。
5. **钓鱼不做小游戏**：河鱼通过“河湾鱼篓 / 渡口鱼梁”采集点获得（brief §6.1 把钓鱼小游戏列为 P1）。
6. **MVP 只到 L2**：3 设施 × L2、5 菜、6 类客人数据；R6、L3、果园/灯架线未实现。
7. **客人是站姿**：没有坐下骨骼动画；客凳/桌是场景道具。
8. **UI**：资源数字 16 px，低于 brief 建议 18 px；无手柄/触屏焦点导航；SystemFont 在无 CJK 字体机器可能方框。
9. **无存档/音频/手柄/触屏/多语言**；无云同步/账号。
10. **相机固定跟随**，不做自由环绕/第一人称；照片机位是工具钩子。
11. **性能来自共享构建机 + SubViewport**；窗口缩放/HiDPI 需复测；截图 FPS 不是性能结论。
12. **未做独立 QA / 美术复评 / 5 人 playtest**；A5 的人类验证仍待执行。
13. GL 限制沿用父项目：影子是投影条带（无真实遮挡）、AO 是顶点+接触贴片、无真实反射/折射；规范引擎灯路径保留但本机不产生照明。

## 12. 许可 / 原创边界

- **代码/几何/材质/UI/文案/角色**：本项目原创或复用本项目 T-20261205-001 的原创资产；Godot 4.6（MIT）；系统 CJK 字体仅运行时回退；ffmpeg 仅编码。
- **不复制**：原 APK/参考游戏的美术、角色、品牌、UI、图标、文案、数值表达；参考帧只在 `/tmp`，未入库。
- 详见 [CREDITS](CREDITS.md) 与 [来源与效果对照](docs/复刻来源与效果对照.md)。
