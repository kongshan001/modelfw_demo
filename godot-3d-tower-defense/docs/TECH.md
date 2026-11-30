# Emberwatch · 暮苔隘口 · 技术说明

- 任务：T-20261130-013（B 站《Fable5.2制作的仅1M的3D塔防游戏》复刻 · Game Engineer）
- 完成日期：2026-12-01
- 引擎：Godot 4.6 stable `4.6.stable.official.89cea1439`
- 渲染：GL Compatibility / OpenGL 4.1（Intel HD Graphics 6000 实测）
- 设计分辨率：1280×720，`canvas_items` 拉伸；截图/视频 1280×720
- 约束：无第三方运行时依赖；无外部模型/贴图/音频/字体文件；全部几何、图标、UI、音效运行时生成

## 1. 一句话与启动路径

一个 **约 5.9k 行 GDScript（含工具）** 的原创 3D 塔防 vertical slice：一条 `Curve3D` 石砖环路、9 个八角建造台、4 塔 × 3 级 × 3 索敌、6 波 + 熔心巨像；全部程序化低模、UI 自绘、音效合成。

```
scenes/main.tscn (Node3D + td_game.gd)
  └─ TDGame._ready()
       ├─ WorldEnvironment（近黑背景）
       ├─ TDWorld（island/path/pads/props/gate/portal/camera/火盆 MultiMesh）
       ├─ TDFx（固定对象池：spark/ring/beam/glow/puff）
       ├─ TDAudio（22050Hz 合成音效）
       ├─ 40 × TDProjectile（对象池）
       ├─ CanvasLayer → TDUI（1280×720 _draw HUD）
       └─ start_run(seed)（准备第 1 波）
```

| 文件 | 职责 |
| --- | --- |
| `scripts/td_game.gd` | 唯一输入入口、经济/波次/建造/索敌/弹丸结算、胜负/重开、debug API |
| `scripts/td_data.gd` | 塔/敌人/波次/经济/颜色/中文文案 |
| `scripts/td_world.gd` | Curve3D 路径采样、岛屿/路径/圆台/装饰/门/相机/火盆 MultiMesh |
| `scripts/td_art.gd` | 程序化低模工厂：顶点色合并、地形/石砖/塔/敌人/门/背景；2 张运行时纹理 |
| `scripts/td_camera.gd` | 透视斜俯视相机：平移/缩放/小幅旋转/震屏/屏幕→地面 |
| `scripts/td_enemy.gd` | 路径敌人：护甲/魔抗/减速抗性/召唤/暴怒/血条数据 |
| `scripts/td_tower.gd` | 塔模型重建、三索敌策略、四种攻击、升级/出售 |
| `scripts/td_projectile.gd` | 箭矢/炮弹对象池、追踪与抛物线、命中回调 |
| `scripts/td_fx.gd` | VFX 固定池（火花/环/光束/光晕/烟尘），无 per-effect Node |
| `scripts/td_ui.gd` | 自绘 HUD/图标/血条/建造卡/塔面板/波次/Boss/模态/暗角 |
| `scripts/td_audio.gd` | 运行时合成 16-bit 单声道 WAV；headless 不建播放器 |
| `tools/smoke_td.gd` | 107 项 headless 断言，末行 `TD_SMOKE_OK` |
| `tools/autoplay_balance.gd` | 无头平衡回归：策略自动打完整局 |
| `tools/autoplay_gpu.gd` | 真实 GPU 完整一局 autoplay + 截图，末行 `TD_AUTOPLAY_OK` |
| `tools/perf_td.gd` | 720p 真实 GPU 峰值探针，输出 `docs/perf_td.json` |
| `tools/screenshot_td.gd` | 8 张 1280×720 真实 GPU 截图 |
| `tools/video_td.gd` | 10s/30fps 帧序列（建塔→战斗→Boss→胜利） |
| `tools/probe_boss.gd` / `probe_shot.gd` / `probe_vfx.gd` | 开发/平衡/视觉诊断辅助 |

## 2. 相机与战场

| 参数 | 值 |
| --- | --- |
| 投影/FOV | 透视 / 36° |
| 俯角 | 52°（固定） |
| 基准 yaw | −4°；Q/E 可 ±13°（不自由环绕） |
| 默认距离 / 范围 | 51m / 34–68m |
| 平移 | 右键或中键拖拽；WASD/方向键；pan 边界 x ±15、z ±12 |
| 震屏 | 漏怪、Boss 暴怒/死亡、重炮开火 |
| 屏幕→地面 | `project_ray_origin/normal` 与 y=0.16 平面求交，用于点选圆台 |

- 地图 56×44m；岛面 2m 网格渐变顶点色 + 四周 4.8m 悬崖；没有 NavMesh/物理移动。
- 背景：`BG_COLOR #0E0B12` + 180×86m 竖向渐变背板 + 两枚加法月光光晕；UI 全屏暗角。
- 所有 3D 材质为 **unshaded + 顶点色烘焙光**（兼容 Intel/GL Compatibility，避免直射光在本机异常）。

## 3. 路径与建造位

- 13 个控制点的 `Curve3D`（Catmull-Rom 风格 handles），`bake_interval=0.4`；累计弧长 ~100m（smoke 断言 85–150m）。
- `pos_at(dist)`/`dir_at(dist)` 二分查表；敌人只沿弧长前进，无物理/导航；转向用 `atan2(-dir.x,-dir.z)`。
- 路径：5.2m 宽连续石面（6 列 × 0.4m 石砖，逐格顶点色 mosaic），0.28m 窄石缘 + 1.35m 泥土路肩；无重叠/缝隙（共享边顶点、分高度 8–14mm）。
- 9 个八角圆台：石台 + 金色双环 + 中心短矛；已建隐藏短矛；选中金圈；空台悬停建造卡显示该塔 Lv1 射程预览环。
- 道路/圆台/装饰/门/塔/敌人全部合并为极少的 `ArrayMesh` + 顶点色；接触影独立 1 个透明 mesh（prop shadow）或敌人小 Quad。

## 4. 塔 / 敌人 / 波次 / 经济

### 4.1 四塔（Lv1 数值，Lv2/3 成长见 `td_data.gd`）

| 塔 | 费用 | 伤害 | 间隔 | 射程 | 机制 | 克制 |
| --- | ---: | ---: | ---: | ---: | --- | --- |
| 穿林弩塔 | 60 | 15 | 0.55s | 8.6 | 单体物理箭矢 | 疾行/召唤者；怕重甲 |
| 鸣火重炮 | 95 | 36 | 1.65s | 9.4 | 抛物线炮弹，2.8m AOE | 集群/锈壳；射速慢 |
| 引雷尖塔 | 85 | 22 | 1.2s | 8.2 | 链式 3 目标，魔法无视护甲 | 锈壳/排怪；分散差 |
| 霜苔图腾 | 70 | 8 | 0.95s | 7.8 | 2.8m 霜爆 + 42% 减速 1.8s | 疾行/集群；减速抗性 |

- 升级 2 次（费用 55/85、80/120、75/110、60/90）；伤害 1.0/1.55/2.15、射程 1.0/1.08/1.16、间隔 1.0/0.94/0.88；霜减速 +8/+16%；雷链 3/4/5。
- 出售返还总投入 70%。
- 索敌：最前（最大路径 progress，默认）/最近（直线距离）/最强（当前 HP）；T 切换，面板显示。

### 4.2 敌人

| 敌人 | HP | 速度 | 护甲 | 其他 | 赏金 | 漏怪 |
| --- | ---: | ---: | ---: | --- | ---: | ---: |
| 苔甲行者 | 60 | 3.1 | 0 | 基础 | 6 | 1 |
| 灰风兽 | 42 | 5.6 | 0 | 疾行 | 5 | 1 |
| 锈壳兽 | 200 | 2.2 | 5 | 高护甲 | 12 | 2 |
| 唤灵者 | 130 | 2.8 | 0 | 每 4.5s 召唤骸尘，最多 3 | 14 | 1 |
| 骸尘 | 36 | 3.7 | 0 | 召唤物 | 2 | 1 |
| 熔心巨像 | 2400 | 1.2 | 6 | 魔抗 10%、减速抗性 50%、30% 血暴怒 +30% 速 | 150 | 20 |

- 普通波血量 ×(1+0.10×(波-1))，速度 ×(1+0.012×(波-1))；Boss 不随波缩放。
- 物理伤害 = max(1, 伤害−护甲)；魔法 = 伤害×(1−魔抗)；减速 = slow×(1−减速抗性)。
- 血条由 UI 统一绘制（只画受伤目标），不增加每敌 3D 节点。

### 4.3 六波

| 波 | 名称 | 组成（出现时间/间隔） | 清波奖励 |
| ---: | --- | --- | ---: |
| 1 | 苔径初醒 | 苔甲行者 ×8（0/0.9s） | 25 |
| 2 | 风影疾行 | 行者 ×10（0/0.7）+ 灰风兽 ×4（8/0.8） | 30 |
| 3 | 铁壳推进 | 行者 ×6（0/0.8）+ 锈壳 ×4（6/2.4） | 35 |
| 4 | 亡语回响 | 灰风 ×8（0/0.5）+ 唤灵者 ×2（6/4）+ 行者 ×6（10/0.8） | 40 |
| 5 | 暮色合围 | 锈壳 ×7（0/2）+ 唤灵者 ×2（5/5）+ 灰风 ×12（9/0.45）+ 行者 ×8（14/0.7） | 50 |
| 6 | 熔心降临 | 行者 ×10（0/0.8）+ 灰风 ×8（5/0.6）+ Boss ×1（10）+ 唤灵者 ×3（16/5） | 80 |

- 开局 220 金 / 20 生命；首波准备 18s，后续 15s；提前开波奖励 `min(18, ceil(剩余×0.7))` 金。
- 1×/2×/3× 倍速（Tab）；P/Esc 暂停；Space 提前开波；R 结算后重开；M 静音。
- 决策点：① 四塔克制与“先升级还是先铺塔”；② 内/外圆台覆盖两段/单段的收益；③ Boss 波是否切“最强”索敌集火；④ 提前开波拿金币还是留时间调整。
- 平衡目标：普通玩家 5–8 分钟。无头/GPU autoplay 5.4–5.7 分钟通关；Boss 2400 HP、漏 Boss 直接失败作为终局压力。

## 5. UI / 输入

- 1280×720 自绘 `Control._draw`；`SystemFont`（PingFang SC/Noto Sans CJK/Hiragino/微软雅黑）不打包字体。
- 顶部左：生命/金币/波次 3 chips；顶部中：波次名 + 状态/场上/已清除 + Boss 条；右上：暂停/倍速/音效；左下：空台 4 张建造卡 + 悬停 tooltip，或已建塔的升级/出售/索敌面板；右下：下一波预览/倒计时/提前开波，或本波进度 + 下一波；底部：操作提示；中央：波次横幅/敌人介绍 toast；结算模态 + 重开。
- 暗角 320×180 运行时光栅 + 面板 StyleBoxFlat 圆角；图标全部 `draw_*` 程序化（心/币/旗/弩/炮/雷/霜/敌形）。
- 输入顺序：结算模态 → UI 按钮 → UI 阻挡区 → 世界点选；圆台命中用屏幕射线投地；悬停卡预览射程。
- 无手柄/无触屏适配（见限制）。

## 6. VFX / 音频 / 轻量预算

- VFX 固定池：56 spark / 18 ring / 24 beam / 24 glow / 16 puff，预分配隐藏；`clear_all()` 供重开/工具清理；火花、冲击环、链条光束、霜爆、爆炸、死亡尘、Boss 光环。
- 音效：运行时合成 22050Hz/16-bit/单声道 WAV，正弦/方波/锯齿/噪声 + 包络，共 18 个短音效（箭、炮、雷、霜、建造、升级、出售、击杀、漏怪、波次、胜利/失败、Boss 暴怒/倒下等）；headless 直接跳过播放器。
- **资产预算**：仓库内 **0 个外部 3D/贴图/音频/字体** 运行资产（`find` 校验）。运行时贴图仅 2 张：
  - 32×32 软光（火花/光晕/火焰）；
  - 320×180 暗角。
- 运行时代码/场景/图标约 **232KB**（`du -ch scripts scenes project.godot icon.svg`），工具与文档不计；无 GLB、PNG/JPG、WAV/OGG、TTF。与参考视频“1M 游戏”的可比口径是「零外部二进制素材 + 程序化」，不宣称 Godot 二进制约 1MB。
- 优化：静态地形/路径/装饰各 1 mesh；塔 2 mesh/座；敌人 1 mesh + 1 影；血条 2D 统一绘制；火盆/余烬 2 个 MultiMesh（1 dc/个）；VFX 池；投影/UI 自绘；`Performance` 三次采样峰值 dc 245–259（最终 248）。

## 7. 实测（真实 GPU / 1280×720 / vsync off / Engine.max_fps=0）

环境：macOS，Intel HD Graphics 6000，OpenGL 4.1，Godot 4.6 stable。

| 工具 | 结果 |
| --- | --- |
| `godot --headless --quit-after 600` | **0 ERROR / 0 SCRIPT ERROR** |
| `smoke_td.gd` | **107 checks / 0 failures**，末行 `TD_SMOKE_OK` |
| `autoplay_balance.gd`（headless） | 326.9s 通关，20 生命，114 kills，0 leaks |
| `autoplay_gpu.gd`（真实 GPU） | **339.9s 通关，20 生命 / 116 kills / 0 leaks / 0 ERROR**；wall 48.4–52.8s（0.1s/帧加速，主机负载 6–9）；`TD_AUTOPLAY_OK` |
| `perf_td.gd` 峰值 | 最终采样 **avg 56.9 FPS / P95 29.23ms / P99 39.25ms / max 116.57ms / dc avg 191.4 / dc max 248 / objects 521 / enemies_peak 34 / projectiles_peak 4 / 9 塔**；三次采样 52.7–75.5 FPS、P95 25.39–30.54ms（共享主机 load 5–9），全部 `TD_PERF_OK`；原始 JSON `docs/perf_td.json` |
| 截图 | 8 张 1280×720 真实 GPU（`docs/shots/01…08`）+ autoplay 结算（`09_autoplay_final.png`）；`TD_SHOTS_OK` |
| 视频 | 300 帧 / 30fps / 10.000s / 1280×720 H.264；GIF 840×420 / 10fps / 6.0MB；`TD_VIDEO_OK` |

> 性能口径：探针用 1/60 `debug_tick` 保持峰值实体，同时逐帧渲染；vsync 关闭，Intel HD 6000。三次采样 avg 75.5 / 52.7 / 56.9 FPS，P95 25.39 / 30.54 / 29.23ms；共享主机 load 5–9，重复测量差 15–40%，以最差 P95 30.54ms 仍过 30fps 硬线为结论。窗口截图里的 FPS 不作为性能结论。

## 8. 测试覆盖（smoke 107 项摘要）

- 启动：世界/HUD/VFX 创建；9 圆台、4 塔、6 波、Boss 数据、每塔 2 次升级。
- 路径：总长 85–150m、采样点 >80、起点/终点贴合、圆台靠近路径且互不重叠、10+ 火盆、门/出生门存在。
- 建造：空台成功/扣钱/占用/隐藏标记；重复/未选/金币不足/失败不扣钱；升级到 Lv3、满级拒绝、出售 70% 返还、圆台空出。
- 选中/射程：目标环/范围环可见，半径等于塔射程，卖出/取消隐藏。
- 索敌：最前/最近/最强三种策略各选正确目标，循环回最前。
- 伤害：锈壳护甲 5（物理 20→15）、魔法 20 不受护甲、击杀奖励 6、死亡移出、Boss 暴怒/150 金/引用清空。
- 战斗：弩塔弹丸命中；重炮 AOE 命中两个目标；霜爆减速+伤害；链雷命中 ≥2 目标。
- 波次：第 1 波 8 只全部出完、清场回准备、推进第 2 波、波次奖励；自动开波；提前开波加钱；第 6 波 Boss 出现、22 总数、清场胜利。
- 漏怪/失败：普通扣 1、漏怪计数、移出列表；锈壳扣 2 到 0 判负；重开恢复。
- 召唤/Boss：唤灵者召唤骸尘；Boss 减速抗性 50%（0.6→0.3）、到期恢复。
- 重开/倍速/暂停：全部状态重置；倍速 1→2→3→1；暂停/继续；敌人按速度沿弧长前进；HUD 绑定；headless 音频关闭。

## 9. 复用 vs 新做（`tech_refs` / `asset_ids`）

**复用（仓库内允许，已在 CREDITS 链接）**

- `game-tech/GT-G02`（Legionfall RTS+TD）：固定建造点、塔升级/出售、波次/经济/漏怪、smoke/probe/perf 工具结构；本作按「纯塔防 + 预置圆台 + 4 塔」裁剪。
- `game-tech/GT-G01`（Swarmforge 实例化）：火盆/余烬用 MultiMesh（2 dc），VFX/弹丸对象池，静态几何合并；本作规模只有 ~35 敌，不需要 3000 单位扁平数组。
- `godot-island-defense/scripts/camera_rig.gd`：相机平移/缩放/震屏/屏幕→地面的结构；本作改为透视、52° pitch、34–68m 距离。
- `godot-island-defense/scripts/projectile.gd`：抛物线弹丸插值；本作加对象池、AOE 与来源塔统计。
- `godot-island-defense/scripts/models.gd`：低模原语 + 顶点色合并 + 烘焙法线的思路；本作重写为 `td_art.gd`（含地形/石砖/UI 图标）。
- `godot-legion-td/scripts/legion_tower.gd`：索敌“按核心/路径进度打分”的概念；本作抽象成 first/closest/strongest 三策略。
- `godot-slot-defense`：对象池/VFX 池、合成音效、smoke 用 `debug_tick` 驱动同一状态机的做法（结构参考，未复制代码）。

**新做**

- 环形 Curve3D 路径 + 连续石砖 mosaic 网格；9 个八角预置圆台；悬停建卡射程预览。
- 四塔四种攻击的完整实现（物理箭矢/抛物线 AOE/链式魔法/霜爆减速）、3 级成长、3 索敌。
- 5 种普通敌 + 召唤物 + Boss（护甲/魔抗/减速抗性/召唤/暴怒）。
- 6 波节奏、提前开波经济、Boss 漏怪直接失败、autoplay 平衡、结算/重开。
- 全中文原创 HUD/图标/文案/配色；程序化岛屿/门/背景/音效/截图/视频。
- `asset_ids`：**空**（没有从 `game-assets/MANIFEST.json` 引入任何 GLB/贴图；全部运行时生成）。

## 10. 已知限制与风险

1. **程序化美术为 MVP**：塔/敌人由 Box/Cylinder/Sphere 合并，近景细节有限；没有骨骼/动画，敌人是整体 bob/lean + 受击闪白 + 死亡尘。
2. **无屏幕空间 bloom/DOF**：用加法光晕 sprite + 暗角模拟参考的强后期；没有复制参考滤镜/调色。
3. **截图/视频为 staged**：用 debug API 摆位/建塔/生成敌人；胜利/失败模态的时间/击杀/金币填入 autoplay 的代表值（5:26/114 kills/0 leaks；4:48/88 kills/7 leaks），不是当次摆拍的真实统计；真实整局数字见 §7 autoplay。截图前清空 VFX 池，避免冻结的建造环残留。
4. **FX 在 `set_process(false)` 工具中不推进**（截图/视频用 debug_tick）：因此工具里会主动 `fx.clear_all()`；正常游戏 `_process` 下特效按真实时间衰减。
5. **无存档/无手柄/无触屏适配/无多语言**；相机不自由环绕，固定 pitch。
6. **平衡为垂直切片**：autoplay 1 策略可 5.4–5.7 分钟通关；普通玩家/不同策略的胜率未做真人盲测；Boss 2400 HP 与漏 Boss 直接失败需要继续 playtest。
7. **依赖系统 CJK 字体**：若目标机器缺少 PingFang/Noto CJK，中文可能回退/方框；发布需内置 OFL 字体。
8. **1MB 宣称不可比**：本作 0 外部资产、运行时代码约 232KB；Godot 引擎/导出体积不在 1MB 口径内。

## 11. 参考边界

只研究抽象机制/构图/节奏；未使用参考视频/游戏的任何角色、塔、地图、UI、文案、音频、商标或素材。完整拆解见 [`参考拆解.md`](参考拆解.md)；许可见 [`../CREDITS.md`](../CREDITS.md)。
