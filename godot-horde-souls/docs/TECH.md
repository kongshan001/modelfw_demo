# TECH · 灰潮 · 断锋 / Ashen Tide

> 原创 3D「割草 + 类魂」vertical slice。Godot **4.6 stable** · **GL Compatibility** · 1280×720 · Intel HD Graphics 6000。
> 参考视频（B 站 BV1Gc1QzYESQ）只用于抽象玩法拆解；角色为 KayKit **CC0**，其余资产/UI/文案/关卡全部原创。
> 任务：T-20261130-014（父线程上下文：playbook / GT-G01 / GT-G02 / GT-S02 / game-assets）。

## 1. 范围与边界

| 项 | 内容 |
| --- | --- |
| 本任务 | 可玩 3D 动作切片：三波潮骸割草（夹精英）→ 三阶段 Boss；第三人称 SpringArm；轻重击/三连/重击、翻滚 i-frame、举盾/0.22s 弹反、处决、精力管理、锁敌、死亡/检查点/胜利 |
| 复用 | `tech_refs`: **GT-G01**（扁平数组 + MultiMesh 群怪、逻辑/渲染分离）、**GT-S02**（KayKit 动画名/骨骼注意事项）、**GT-T01**（README 媒体/验收流程）；`asset_ids`: `kaykit-knight`, `kaykit-rogue-hooded`, `kaykit-mage`（经 `game-assets/tools/import_asset.py` 导入 `assets/shared/`） |
| 新做 | 第三人称相机、战斗 FSM/数值、两类小怪与 MultiMesh 双池、盾骸卫/重骸 AI、三阶段 Boss、波次/检查点/胜利、程序化竞技场/武器/特效/UI/图标、smoke/perf/截图/Movie Maker 工具链 |
| 不复制 | 参考游戏名称/角色/关卡/UI/图标/字体/音频/数值/特效贴图；参考帧只在 `/tmp` |
| 引擎例外 | 无。任务明确 Godot 4.6 + GL Compatibility；没有改用 Mobile/Forward+ |

## 2. 文件架构

| 文件 | 职责 |
| --- | --- |
| `scenes/main.tscn` | 单根 `HsGame` |
| `scripts/hs_game.gd` | 主控：输入、相机、波次/Boss、战斗接线、锁定、hit-stop、autoplay、验收钩子 |
| `scripts/hs_player.gd` | 玩家 FSM：轻击三连/重击/格挡/弹反/翻滚/处决/饮药/受击/死亡；程序化大剑与圆盾 |
| `scripts/hs_horde.gd` | 潮骸群：64 槽扁平数组 + 2 个本体 MultiMesh + 软影 + 预警环；生成/分离/起手/受击/死亡池 |
| `scripts/hs_enemy.gd` | 精英/Boss：攻击表、前摇、攻击令牌、破韧/弹反失衡、处决、Boss 三阶段 |
| `scripts/hs_level.gd` | 程序化竞技场：地面 shader、断墙+连续隐形边界、北门、火盆/残火、巨剑、月轮、雾/环境光、Boss 紫焰 mood |
| `scripts/hs_fx.gd` | 斩击弧、火花、地面环、翻滚残影、伤害数字、瞬时光源 |
| `scripts/hs_hud.gd` | 中文 HUD：HP/精力/余烬瓶、波次/余敌、锁定标记、连击、Boss 血条/阶段、威胁/处决提示、暂停/陨落/胜利 |
| `scripts/hs_mesh_kit.gd` | 顶点色合批、材质/纹理、潮骸/裂齿/环形/刀光网格 |
| `shaders/hs_arena.gdshader` | 单 DrawCall 世界坐标石板/苔痕/裂缝/仪式环 |
| `tools/smoke_horde_souls.gd` | headless 107 项验收 |
| `tools/perf_horde_souls.gd` | 真实窗口性能采样 → `docs/perf_horde_souls.json` |
| `tools/screenshot_horde_souls.gd` | 1280×720 真 GPU 8 张截图 |
| `tools/video_demo.gd/.tscn` | Movie Maker 固定 30fps 的 10s 演示时间线 |

## 3. 运行 / 操作

```bash
godot --path godot-horde-souls
godot --path godot-horde-souls --resolution 1280x720
```

| 输入 | 动作 |
| --- | --- |
| WASD / 鼠标 | 移动 / 环绕相机（SpringArm） |
| Q / Tab / 鼠标中键 | 锁定/切换锁定（精英/Boss/最近潮骸） |
| 左键 | 轻击；连续按出 3 连段（宽扇区 77°，可同时命中多只） |
| F | 重击（25 精力，4.0m，55 伤害） |
| 右键 | 举盾；起手 **0.22s** 内被命中 = 完美弹反 → 敌人 2.3s（Boss 1.65s）失衡/处决窗 |
| 空格 | 翻滚：**0.28s** i-frames，总 0.5s，20 精力 |
| Shift | 冲刺（消耗精力） |
| E | 处决失衡精英/Boss；靠近残火也可在波次间恢复 |
| H / 1 | 余烬瓶（3 瓶，0.5s 结算 +42 HP，可被打断） |
| R | 回到本波检查点 / 胜利后新一轮 |
| Esc / P | 暂停 |

## 4. 战斗数值

### 4.1 玩家

| 项 | 值 |
| --- | --- |
| HP / 精力 / 余烬瓶 | 120 / 100 / 3 |
| 轻击伤害 / 射程 / 半角 / 命中帧 / 总时长 | 22/24/30 · 3.2/3.3/3.6m · 1.35rad(77°) · 0.14/0.16/0.24s · 0.42/0.48/0.64s |
| 轻击精力 | 10/11/14；攻击中可在命中后 0.11s 接下一段 |
| 重击 | 55 伤害 / 4.0m / 1.15rad / 命中 0.36s / 总 0.86s / 25 精力 |
| 翻滚 | i-frame 0.28s / 总 0.5s / 初速 9.4m/s / 20 精力 |
| 格挡 | 正面约 165°；命中扣 16+0.55×伤害 精力；芯片伤害 12%；精力不足 → 破盾硬直 |
| 弹反 | 起手 0.22s 内、仅 `parryable` 攻击；+12 精力；敌人长失衡 |
| 精力回复 | 动作结束 0.35s 后 35/s；格挡/冲刺/受击重置延迟 |
| 受击无敌 | 0.8s；死亡 3s 后回本波检查点 |
| 处决 | E；精英即死，Boss -95 HP；回复 12 HP、+1 处决计数 |

### 4.2 敌人

| 敌人 | HP | 韧性 | 速度 | 攻击 | 前摇 | 伤害 | 备注 |
| --- | --- | ---: | --- | --- | --- | --- | --- |
| 潮骸 | 26×(1+0.07w) | 受击硬直 0.34s | 2.1–2.7 | 扑击 1 段 | 0.55s | 2 | 直立；宽扇区可割 |
| 裂齿 | 18×(1+0.07w) | 0.34s | 3.0–3.5 | 突进扑击 | 0.40s | 1.5 | 低矮四足，命中前跃近 |
| 盾骸卫 | 180 | 70 | 2.15 | 盾击 | 0.78s | 15 | 正面减伤 88%；转向 1.05rad/s，可绕背；可弹反 |
| 重骸 | 220 | 92 | 1.8 | 裂地重砸 | 1.05s | 24 | 慢速高伤；可弹反 |
| 潮骸君王 | 560 | 145 | 2.05 | 横扫/落斩/震荡/突进/三连 | 0.62–1.15s | 12–26 | 3 阶段；共享攻击令牌 |

- 小怪最多同时 **2 只起手**；精英/Boss 共享 1 个攻击令牌，避免不可读的叠加攻击。
- 盾骸卫的格挡只对来自正面 ±75° 的攻击生效；失衡/被弹反后全额受伤。
- Boss 阶段：100–66%（1）/66–33%（2：+震荡，速度 ×1.15，前摇 ×0.9）/33–0%（3：+三连、突进，速度 ×1.3，前摇 ×0.8）。阶段切换有 0.95s 不可弹反怒吼 AoE。
- Boss 死亡/阶段检查点：`boss_checkpoint_ratio` 记录最近阶段（1.0/0.66/0.33），死亡重试从该阶段继续（vertical slice 的可玩性取舍）。

## 5. 波次 / 检查点 / 流程

```
WAVE 0（14 潮骸） → WAVE 1（16 + 盾骸卫） → WAVE 2（20 + 盾骸卫 + 重骸）
→ BOSS（560 HP，3 阶段） → VICTORY
```

- 每波开始记录 `checkpoint_wave`；清场后 2.6s 进入下一波，回 22 HP、补满余烬瓶；第 3 波清场后 2.6s Boss 登场。
- 死亡：3s 暗场 → 回到本波检查点（全血/满瓶），本波小怪/精英重置；Boss 战从最近阶段重试。
- R：游玩中回本波检查点；陨落时立即重试；胜利后完整重开（清空战绩）。
- 同屏峰值：20 小怪 + 2 精英 = **22**；压力测试 34（32+2）。

## 6. 群怪实现（GT-G01 复用）

- **节点数固定**：`HsHorde` 只有 4 个子节点（2 个本体 MultiMesh + 软影 MultiMesh + 预警环 MultiMesh），生成 18/34 只都不变；逻辑在 64 槽 `Packed*Array` 中。
- **两类小怪**：`type` 字节数组区分；两个 MultiMesh 共用一份顶点色材质，非当前类型的实例缩放为 0.001 隐藏；仍然是常数个 DrawCall。
- **FSM**：SPAWN → CHASE → WINDUP(0.55/0.40) → STRIKE(0.12) → RECOVER(0.55) → CHASE；受击 STAGGER 0.34s；死亡 DYING 0.4s 缩小后与末尾交换回收。
- **分离**：n≤64 的 O(n²) 成对推挤（峰值 22 时 231 对），外加玩家 1.05m 推挤；上限 19.6m；敌人不依赖物理刚体，因此无 O(N²) 物理查询。
- **渲染**：实例 transform 含 yaw/前倾/死亡缩放/行走 bob；instance color 做受击白闪、起手橙、失衡青；地面预警环与本体共用实例槽位。
- **为什么不用逐只 Node**：参考 Legionfall 的每单位 7.8 draw call 教训；本作峰值 22 只仅增加 4 个节点/少量 dc。

## 7. 相机 / 渲染 / UI

- 第三人称：`CameraPivot → CameraYaw → SpringArm3D(len 6.3, pitch -0.44) → Camera3D(FOV 66)`；鼠标环绕，锁定后 yaw 平滑指向目标；SpringArm 碰撞 mask=world。
- GL Compatibility（本机 Intel HD 6000）：方向光对标准材质不稳定，因此竞技场/群怪/武器采用 **unshaded + 顶点色烘焙明暗**；角色保留 KayKit 贴图并用环境光/微弱自发光提亮。无实时阴影/SSAO/Glow；软影为程序化径向贴图。
- 地面：单 PlaneMesh + `hs_arena.gdshader`，世界坐标石板/苔痕/裂缝/两圈仪式环；1 DrawCall。
- 环境：ProceduralSky 暗青、指数雾、Filmic tonemap；4 火盆 + 残火 OmniLight（无阴影）；Boss 战切换到紫焰门灯/雾色（`set_boss_mood`）。
- HUD：`Control._draw` 按 1280×720 设计坐标整体缩放；SystemFont（PingFang/Hiragino/Noto CJK 回退），不随项目分发字体。威胁提示/锁定标记/Boss 阶段/处决提示均为 2D 投影。
- 预警环修复：环形网格外半径 0.5，缩放必须 ×2R 才是真实半径；QuadMesh 尺寸 2，缩放 R 才是真实半径。修复前预警只有实际 AoE 的一半（见迭代记录）。

## 8. 性能（真实 GPU）

采样：Intel HD Graphics 6000 / OpenGL 4.1 / Godot 4.6 GL Compatibility；vsync off、`Engine.max_fps=0`；1280×720 真实窗口；HUD 可见；每场景 60 帧预热，8s / 6s 采样；最新 loadavg `3.54 3.94 4.81`、较早一次 `3.31 4.29 4.48`（i7-5650U）。原始 JSON：`docs/perf_horde_souls.json`。

| 场景 | 同屏敌人 | avg FPS | P95 | P99 | draw calls | objects | primitives |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 第 3 波峰值（20+2） | 22 | **61.9** | **23.09 ms** | 30.87 ms | **123** | 278 | 46,301 |
| Boss 实战 | 1 | **92.8** | **15.41 ms** | 18.55 ms | 87 | 246 | 33,292 |
| 压测 32+2 | 34 | **64.4** | **20.45 ms** | 25.12 ms | 123 | 265 | 50,379 |

- 最新采样 loadavg `3.54 3.94 4.81`。同一构建较早一次运行（loadavg 3.31–4.48）第 3 波为 **51.0 FPS / P95 27.14ms / P99 72.97ms / 119 dc**；两次都过 P95 33.3ms 硬线，但说明共享主机/GL 驱动会带来 15–20% 波动，P99 尖峰是已知风险。
- 22 只敌人只增加约 **4 个节点**、draw calls 123（含 HUD/场景），峰值 34 只 123 dc。
- 性能口径：真实窗口、HUD 可见、vsync off、`Engine.max_fps=0`；截图工具的影像不是性能结论。

## 9. 验收结果

```bash
# 无头 600 帧：无 ERROR / SCRIPT ERROR
godot --headless --path godot-horde-souls --quit-after 600

# 107 项 smoke（末行）
godot --headless --path godot-horde-souls -s tools/smoke_horde_souls.gd
# HORDE_SOULS_SMOKE_OK checks=107

# 真实 GPU autoplay 完整局（0 ERROR，退出码 0）
godot --path godot-horde-souls --resolution 1280x720 -- --autoplay
# HORDE_SOULS_AUTOPLAY_WIN time=91.9 deaths=0 kills=54 parries=7

# 8 张 1280×720 截图 + 10s MP4/GIF
godot --path godot-horde-souls --resolution 1280x720 -s tools/screenshot_horde_souls.gd
# HORDE_SOULS_SHOTS_OK count=8 size=(1280, 720)
```

- smoke 覆盖：资源/相机/输入、精力消耗/回复、翻滚 i-frames、格挡/破盾、0.22s 弹反与非弹反、扇区多杀、盾骸卫正面减伤/绕背/失衡/处决、锁定、三波推进、Boss 三阶段/阶段检查点、死亡/重生/完整重开、MultiMesh 结构、hit-stop 恢复。
- autoplay 原始日志：`docs/verification-autoplay.txt`；无 `ERROR`/`SCRIPT ERROR`。
- 截图：`docs/shots/01..08`；视频：`docs/horde_souls.mp4`（10.0s/30fps/1280×720）与 `docs/horde_souls.gif`（10s/12fps/640w，约 2.8MB）。
- 视频由 Godot Movie Maker 固定 30fps 录制（`/tmp/hs_movie.avi`），ffmpeg 裁掉 1.6s 预热后编码；参考帧与中间帧不入库。

## 10. 复用 / 新做对照

| 类别 | 内容 |
| --- | --- |
| GT-G01 | 扁平 `Packed*Array` + 空间/成对分离 + MultiMesh 池 + 固定节点数的思路；本作按近战读招需求改为逐单位 FSM，没复制 Swarmforge 代码 |
| GT-S02 | KayKit GLB 直接 `load()`、AnimationPlayer 动画名（Idle/Running_A/1H/2H/Block/Dodge/Hit/Death）、骨骼/正面 +Z 的注意事项 |
| game-assets | KayKit Knight / Rogue_Hooded / Mage（CC0），导入路径 `assets/shared/<id>/`；哈希由库校验 |
| 自己项目 | `godot-dream-parry` 的 0.18s 弹反/0.26s i-frame 时间窗与 HUD/工具风格的思路参考；本作第三人称、群怪、波次与 Boss 全部新写 |
| 真新做 | 相机/战斗/群怪/精英/Boss/关卡/程序化武器/UI/VFX/shader/验收/视频工具链 |

## 11. 已知限制 / 风险

1. **只有 1280×720 实测**；没有 1920×1080 原生窗口的实时性能承诺（本机 1440×900 屏）。
2. 第 3 波 P99 约 73ms 的尖峰（loadavg 3.3 下）需在更大规模/更干净环境复测。
3. 无音频、无手柄、无本地化；中文字体走系统字体，Linux/Windows 发行需自带 Noto Sans SC。
4. 群怪不参与静态碰撞（可穿过断柱），只靠分离力与边界；极端情况下可能视觉重叠。
5. 盾骸卫的“绕背”依赖玩家主动走位；autoplay 有引诱盾击→弹反的兜底逻辑，但人类手感仍需 playtest。
6. Boss 阶段检查点（保留 100/66/33%）是本 vertical slice 的可玩性取舍，不是参考原机制。
7. 参考视频完整 1080p 下载受 B 站限速，拆解基于 119s 实帧 + 全片 5s 故事板；未做全片逐帧。
8. Autoplay 是验收机器人，不是难度证明；“能通关”不等于“人类好玩”。
9. Movie Maker 录制时 Godot 报过 ObjectDB leak warning（已通过退出前释放场景降低）；它不影响游戏运行/0 SCRIPT ERROR 验收。
10. 截图从 1280×720 真实 GPU SubViewport 读取；截图中的 FPS 读数不作为性能结论。

## 12. 复现命令

```bash
# 导入
godot --headless --path godot-horde-souls --editor --quit
# 无头回归
godot --headless --path godot-horde-souls --quit-after 600
# smoke
godot --headless --path godot-horde-souls -s tools/smoke_horde_souls.gd
# 性能
godot --path godot-horde-souls --resolution 1280x720 -s tools/perf_horde_souls.gd
# 真实 GPU autoplay
godot --path godot-horde-souls --resolution 1280x720 -- --autoplay
# 截图
godot --path godot-horde-souls --resolution 1280x720 -s tools/screenshot_horde_souls.gd
# 视频（Movie Maker 30fps → ffmpeg 裁剪/编码）
godot --path godot-horde-souls --resolution 1280x720 --write-movie /tmp/hs_movie.avi --fixed-fps 30 res://tools/video_demo.tscn
ffmpeg -y -ss 1.6 -t 10 -i /tmp/hs_movie.avi -c:v libx264 -pix_fmt yuv420p -crf 19 -an godot-horde-souls/docs/horde_souls.mp4
```
