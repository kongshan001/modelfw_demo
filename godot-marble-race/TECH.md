# TECH — 滚珠冲刺 · Rolling Rush（Godot 4.6）

> 任务：`T-20261130-011`（父任务 `T-20261130-008`，Three.js 版弹珠下坡竞速）
> 引擎：Godot **4.6 stable** · **GL Compatibility** · 1280×720 逻辑画布 · 无第三方运行时依赖
> 代码/赛道/几何/材质/UI/媒体均为本任务原创；`asset_ids=[]`；`tech_refs=GT-T01`；另参考 GT-G01 的 MultiMesh/共享材质批处理思路（未列入任务 tech_refs）

## 1. 范围与 IP 边界

| 项 | 内容 |
| --- | --- |
| 本任务 | 用 Godot 4.6 原生实现同玩法：RigidBody3D 弹珠、蛇形下坡赛道、玩家 + 3 AI、检查点/终点/排名/计时、加速带/滚石/侧风/AI 冲刺；可玩、可测、可出片 |
| 只复用抽象 | 下坡弹珠、重力滚动、追逐相机、检查点/终点、排名/计时、加速带/障碍/AI 变数；自有品牌「滚珠冲刺 / Rolling Rush」与 T-008 的配色语言 |
| 未使用 | Three.js 版代码/资产；参考站/视频的代码、模型、贴图、字体、UI、赛道数据或品牌；KayKit/Fox 等外部模型；外部字体/贴图/CDN |
| 平台例外 | 无。任务明确要求 Godot 4.6 + GL Compatibility；没有改用 Mobile/Forward+。 |

## 2. 复用与本任务新增

| 类别 | 内容 |
| --- | --- |
| `tech_refs` | `GT-T01`（任务 JSON 正式声明：技能路由/任务交付/README 媒体/QA 门禁）；另阅读 `GT-G01` 作为 MultiMesh + 共享材质批处理思路参考（只借鉴模式，不复制 Swarmforge 代码/资产） |
| 项目内复用 | `godot-voxel-topdown`：GL Compatibility 的 SubViewport 截图、性能探针、headless smoke、Movie Maker/30fps 帧采集流程；`godot-garden`：SystemFont 中文字体回退与程序化 Panel UI 风格。均为思路/风格复用，代码为本任务新写 |
| 直接复用 | Godot Engine 4.6（MIT）；macOS 系统字体（PingFang SC 等，运行时回退，不随项目分发）；ffmpeg 仅用于 MP4/GIF 编码 |
| 真新做 | 手写赛道/断面/碰撞、RigidBody3D 物理与转向/跳跃/加速带、AI 驾驶与避障、侧风/AI 冲刺、检查点/排名/结算、中文 HUD/标题/结算、小地图/进度条、弹珠空间 shader、粒子/相机/工具链/媒体 |
| 未使用 | 无外部资产、无第三方位移/物理库、无 CDN、无外部字体文件 |

## 3. 文件职责

| 文件 | 职责 |
| --- | --- |
| `scenes/race.tscn` | 主场景根 `Node3D` + `race_scene.gd` |
| `scenes/demo.tscn` | 10 s 演示时间线根 `Node` + `demo_race.gd` |
| `scripts/race_scene.gd` | 状态机 `MENU/COUNTDOWN/RACING/FINISHED`、事件、排名、相机、UI 接线、验收接口 |
| `scripts/track.gd` | Catmull-Rom 中心线、弧长采样、半管/护栏、`ConcavePolygonShape3D`、跳台、隧道、加速带 Area、检查点门架、警示环、查询 `(s,u,h)` |
| `scripts/world.gd` | 天空/雾/glow、崖壁/树/石/远山（unshaded 烘焙顶点光） |
| `scripts/marble_racer.gd` | RigidBody3D 弹珠、俯冲/刹车/转向/跳跃/加速、进度/检查点/出界、尘土/加速粒子、贴地影 |
| `scripts/ai_driver.gd` | 前视选道、加速带瞄准、滚石 ETA 预测、前车避让 |
| `scripts/boulder.gd` | `AnimatableBody3D` 球体摆滚石 + 原创低模岩石视觉 |
| `scripts/race_ui.gd` | 中文 HUD、标题页、结算页；10 Hz 计时/速度，5 Hz 进度/排名/小地图 |
| `scripts/progress_widget.gd` | 进度条：`ColorRect`/`TextureRect`，无 `_draw` 重绘 |
| `scripts/minimap_widget.gd` | 小地图：静态路径只画一次 + 4 个标记精灵 |
| `scripts/race_fx.gd` | 火花/落地尘土/加速/冲线彩带/空气微尘（CPUParticles3D） |
| `scripts/tex_kit.gd` | 运行时径向 alpha 纹理（软影/粒子/标记共用） |
| `shaders/marble.gdshader` | 弹珠 unshaded 假主光/高光/边缘光/程序化旋涡 |
| `tools/` | smoke / perf 720p / perf 1080p / 截图 / 帧采集 / 媒体 / 一键验收 |

## 4. 赛道

### 4.1 中心线与断面

- 41 个手写控制点，Catmull-Rom 每段 16 采样，按弧长重采样 `STEP=1.0`：**1,866 个样本 / 1,864.52** 总长。
- 终点 `finish_s = total - 90 = 1,774.52`；起点门 `s=30`；2×2 发车格 `s=18/18/12/12`，车道 `u=±1.8`。
- 每样本：切线 `t`（邻点差）、右向 `r = normalize(t × UP)`、上向 `u = r × t`；曲率用 ±2 样本平滑、`bank = clamp(k·6.0, ±0.16)`。
- 断面横向 13 个顶点：外侧顶帽（u=±5.7, 高 1.45）→ 内墙（u=±5.2）→ 8 段碗形路面 → 右侧镜像。碗深 `0.95·(u/5.2)²`，护栏高 `1.45`。
- 跳台 2 个：中心 `finish_s×{0.135, 0.585}`，长 18/20，高 1.25/1.45；剖面为 smoothstep 上升（t<0.12）→ 平台（t<0.80）→ 下落（0.80–1.0），高速时自然把弹珠抛起。
- 隧道 2 段：中心 `finish_s×{0.347, 0.700}`，长 40/38；拱顶高 `5.6+1.9·(1−(u/5.6)²)`（中心 7.5），金色灯带在 4.2；无顶棚碰撞（球正常跳跃高度碰不到）。
- 加速带 8 条：`finish_s×{0.05,0.16,0.27,0.38,0.49,0.60,0.71,0.83}`，车道 `{-2.4,+2.4,0,-2.4,+2.4,0,-2.4,+2.4}`；视觉金色 chevron + Area3D（mask=2，尺寸 3.2×1.5×5.6）。
- 摆滚石 8 颗：`finish_s×{0.10,0.21,0.32,0.43,0.54,0.65,0.76,0.87}`，半径 0.68，横向正弦摆动（幅 1.9–2.7，速度 0.6–0.93），`AnimatableBody3D` + 提示环。
- 检查点：`finish_s×{0.25,0.5,0.75}` = **443.63 / 887.26 / 1330.89**；门架 + Label3D；终点门架 `finish_s`；起点门 `s=30`。
- 画线：中央虚线（每 14 m）、墙顶金/青护栏条、检查点青色横带、终点金色/格纹、发车格色块，全部合批为 2 个 unshaded 网格。

### 4.2 碰撞

- 赛道视觉网 = 碰撞网：`ArrayMesh.create_trimesh_shape()` → `ConcavePolygonShape3D`（**44,760** 面），`backface_collision=true`，挂在 `StaticBody3D`（layer 1）。
- 三角面绕序：视觉材质 `CULL_DISABLED`，碰撞开双面，避免 GL 驱动/绕序差异导致球体穿地。headless smoke 在 s=60/500/1100/1600 向下射线 4/4 命中。
- 弹珠层 2，mask 1|2|4（赛道/弹珠/滚石）；滚石层 4，mask 2；加速带 Area mask 2。

## 5. 弹珠物理

| 参数 | 值 | 说明 |
| --- | --- | --- |
| 球半径 | 0.55 | `SphereShape3D`；`continuous_cd=true`，`contact_monitor=true`，`max_contacts_reported=4` |
| 物理 tick | 60 Hz | `physics/common/physics_ticks_per_second=60`；`physics_interpolation=true`（相机/标记关闭插值） |
| 重力 | 24 | `physics/3d/default_gravity=24` |
| 摩擦 / 弹跳 | 0.78 / 0.08 | `PhysicsMaterial` |
| 切向俯冲 | 4.2 | 持续基准推力（玩家与 AI 一致） |
| W 额外推力 | 3.3 | 按住 W/↑ |
| 刹车 | 8.5 | 按住 S/↓ |
| 转向 | 11.0 | 沿局部 right；空中 ×0.34；横向速度 >8.5 时阻尼 6.0 |
| 跳跃 | 7.2 | 沿局部 up，冷却 0.85 s |
| 加速带 | +6.2 冲量 + 13.5 推力 × 1.35 s | 每颗弹珠冷却 1.6 s |
| 空气阻力 | 0.006·v² | 反向速度 |
| 限速 | 44 | 防隧穿/失控 |
| 侧风 | ±7.4 | 3.2 s，全场 |
| AI 冲刺 | +3.4 | 1.6 s |

- **查询**：每 tick 以中心线样本为局部坐标系，`s = s_i + (p−c)·t`，`u=(p−c)·r`，`h=(p−c)·up − (0.95·(u/5.2)² + ramp_lift(s))`；上一帧索引 ±28 提示，边界则回退全局搜索。检查点/终点/出界/相机/AI 共用。
- **进度/检查点**：`s` 单调上涨时依次检测 3 个 CP；记录比赛时间分段与 `_respawn_s`。终点 `s≥finish_s` 记录 `finish_time` 并冻结输入。
- **出界**：`h<−8` 或 `y<track_y−16` 或 `|u|>HALF_W+7` → 重置到最近检查点（时间继续），OOB 计数 +1；起点/重开后 1 s 免疫。
- **R 重置**：回最近检查点，OOB 计数不增加。
- **发车**：3.0 s 倒计时冻结，GO 后 `freeze=false` + 沿切线 1.8 冲量；重开重置位置/时间/分段/事件 RNG。

## 6. AI 与变数

- 3 名 AI：琥珀（skill 1.02）、青瓷（0.99）、夜蓝（0.96）；初始车道 = 发车格。
- 前视 `11 + 0.48·v`；目标车道 = 基准车道 + sin 慢波 ±1.15；4–34 m 内若加速带横向可及则瞄准；滚石用当前 `u + vel·ETA` 预测，若与目标车道重叠则换到空间更大的一侧；前车 0.5–7.5 m 内横向让位 1.7。
- 输出 `{steer, throttle, brake, jump}`；throttle = 0.60 + 0.30·skill + 0.10·sin；低速小概率跳跃。
- **变数（针对“领先不失误必第一”）**：
  1. 8 条加速带（线路选择 + 冷却）；
  2. 8 颗摆滚石（撞上弹开/失速，可跳，AI 预测避让）；
  3. 侧风：首轮 12–16 s，之后 16–22 s，3.2 s，横向 ±7.4；
  4. AI 间歇冲刺：首轮 8–12 s，之后 9–15 s，随机 AI 1.6 s +3.4。
- 事件 RNG 使用 `RandomNumberGenerator` + `set_seed()`；演示/截图/性能固定种子；默认每局随机。

## 7. 相机与控制

- 追尾：位置 = 赛道中心线在 `s−(8.4+0.055v)`、`u=0.55·player_u`、高 `5.0+0.018v`；目标 = 玩家 + 前向 `3.0+0.045v` + 上 1.0；FOV `66+0.16v`（上限 78）。用赛道局部帧而非纯玩家后向，避免弯道把相机送进崖壁。
- 高空：`s−(13+0.06v)`、高 12.5、FOV 62；`C` 切换，切换时 snap。
- 标题：起点上方缓慢轨道；结算：玩家周围 9 单位、高 6 缓慢环绕。
- 相机在 `_process` 中插值（`1−e^(−7.5Δt)`）；`physics_interpolation_mode=OFF` 避免 3D 插值警告；碰撞 shake 0.08–0.3。
- 输入在运行时 `InputMap` 注册（A/D、←/→、W/↑、S/↓、空格、C、R、Enter），与仓库其它 demo 一致，便于 headless 测试。

## 8. 渲染与 UI

### 8.1 GL Compatibility 直接光坑（关键）

- 本机 Intel HD 6000 / OpenGL 4.1 / GL Compatibility 下，`DirectionalLight3D` 与 `OmniLight3D` 对标准材质网格不产生光照（无环境光时网格全黑；单独测试工程复现；`godot-garden` README 也记录同问题）。
- 本作把赛道/崖壁/门架/隧道/树/石/远山全部改为 **unshaded + 烘焙顶点光**：法线点乘假太阳 `(-0.48,0.62,0.62)` 与冷补光 `(0.5,0.3,-0.8)`，写入顶点色；雾/天空/glow 仍由 `Environment` 提供。
- 弹珠使用自定义空间 shader：视图空间法线 + 假主光 + 高光 + 边缘光 + UV 旋涡；玩家金色腰带。灯光节点保留（给支持直射光的驱动/Forward+），但不影响 unshaded 视觉。
- 天空：`ProceduralSkyMaterial`（紫顶/桃色地平线/暖地面），Filmic + exposure 0.9，指数雾（色 `e8a37c`，密度 0.0026），glow intensity 0.30 / threshold 1.3。
- 无实时阴影/SSAO/SDFGI/体积雾；弹珠使用贴地软影（程序化径向纹理 Quad）。

### 8.2 几何/材质

- 赛道 1 个 `ArrayMesh` + unshaded 顶点色；崖壁 2 个 ribbon（每侧 1 个 mesh，逐面顶点色 + 6 层色带）；树/石/远山各 1 个 `MultiMesh`（树 440、岩石 531、远山 5）；门架/隧道/警示环/加速带/画线合并为少量网格。总三角形 92,294，draw calls 119（含 UI）。
- 崖壁：6 层偏移/高度 `[0,1.8,4.8,9.2,16,25] / [0,5.2,9.8,15.2,21,27]` + 低频/高频起伏 + 横向抖动；底部 3 层压暗，顶部橄榄/砂岩。
- 弹珠：4 × SphereMesh（24×14）+ shader；贴地软影 4；尘土/加速 CPUParticles 每颗 2 个；火花/落地/彩带/微尘在 `RaceFX`。

### 8.3 UI

- 1280×720 设计稿：左上计时/检查点/名次/风，右上实时排名（4 行），左下速度/加速，底部进度条 3 CP + 终点 + 4 弹珠，右下水墨小地图；顶部事件横幅、中央倒计时/提示；标题页与结算页；中文系统字体。
- 进度条：全部 `ColorRect`/`TextureRect`，更新只改 position/size，`_draw` 不参与每 0.1 s 重绘。
- 小地图：整条赛道 XZ 旋转 90°（长轴横向）+ 静态 `MiniMapPath` 只画一次；4 个标记为 `TextureRect`（径向纹理），每次只改位置/颜色。
- UI 更新错峰：计时/速度/检查点 10 Hz；进度/排名 5 Hz；小地图/横幅 5 Hz。1080p 下 P95 由 43 ms 降到 24 ms。

## 9. 性能（真实 GPU）

采样：Intel HD Graphics 6000 / OpenGL 4.1 / GL Compatibility；vsync off、`Engine.max_fps=0`；隧道段 + 4 弹珠 + 完整 UI；720p 预热 60 帧 / 采样 240 帧；1080p 预热 90 / 采样 240。采样时 loadavg 6.8 / 4.4 / 4.2（最终验收）；早期探针 3.2–4.3。

| 模式 | 分辨率 | avg | FPS | P95 | P99 | dc | tris | nodes |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 窗口 | 1280×720 | 8.99 ms | **111.2** | 11.64 ms | 78.80 ms（单次尖峰） | 119 | 92,294 | 264 |
| 离屏 SubViewport | 1920×1080 | 14.01 ms | **71.4** | 23.48 ms | 27.79 ms | 119 | 92,294 | 265 |

- 60 Hz 物理 + 3D 插值；4 动态球 + 8 kinematic 球 + 44,760 面静态三角网；物理成本未成为瓶颈。
- 优化过程（实测）：
  - UI 每次 `queue_redraw` 重画 220 段小地图 → 1080p P95 43 ms；拆成静态路径 + 4 个 TextureRect 标记后仍 39 ms；
  - 进度条 `_draw` + 小地图/排名/标签同一帧更新 → 改成 ColorRect/TextureRect 并错峰后 P95 **24 ms**；平均 ~70 fps。
  - 未开阴影/SSAO；崖壁/树石 unshaded；MultiMesh；UI 标记不重建 CanvasItem。
- 720p P99 的 78.8 ms 单次尖峰在 loadavg 6.8 的机器上出现；重跑 240 帧变体多次为 27–31 ms P99。性能结论以 P95/平均为准，标注负载。

## 10. 验收与复现

```bash
cd godot-marble-race
godot --headless --path . --editor --quit
godot --headless --path . -s tools/smoke_marble_race.gd       # 68 项 / MARBLE_RACE_SMOKE_OK
godot --headless --path . --quit-after 600
godot --path . --resolution 1280x720 --quit-after 900 -- --autoplay
godot --path . --resolution 1280x720 -s tools/perf_marble_race.gd
godot --path . -s tools/perf_marble_race_1080.gd
godot --path . --fixed-fps 60 -s tools/screenshot_marble_race.gd
bash tools/build_media.sh
./tools/verify.sh
```

最近一次事实：

| 项 | 结果 |
| --- | --- |
| 导入 / headless 600 帧 / GPU 900 帧 autoplay | 0 `SCRIPT ERROR` / 0 `ERROR:` |
| smoke | 68/68，failures=0，`MARBLE_RACE_SMOKE_OK` |
| 截图 | 10 张（9×1920×1080 + 1×1280×720），`MARBLE_RACE_SHOTS_OK` |
| 视频 | MP4 1920×1080 / 10.0 s / 30fps / 3.9 MB；GIF 800×450 / 10.0 s / 7.3 MB |
| 真实结算样例 | 种子 24680：玩家第 2 名 1:27.9；青瓷 1:25.5、夜蓝 1:36.8、琥珀 95% DNF；`finalized=true` |
| 全自驾样例 | 种子 12345：玩家 1:27.7 第 4；AI 1:14.2 / 1:19.1 / 1:21.5；OOB 总计 1（与最终赛道/物理同源） |
| 赛道 | 1,864.52 / 终点 1,774.52；44,760 碰撞面；8 加速带 / 8 滚石 / 2 跳台 / 2 隧道 / 3 CP |
| 性能 | 720p 111.2 FPS / P95 11.64 ms；1080p 71.4 FPS / P95 23.48 ms；119 dc / 92,294 tris |

## 11. 已知风险 / 限制

1. **GL Compatibility 直射光**：本机验证为 0 光照；视觉依赖 unshaded 烘焙。换到 Forward+/Mobile 或支持直射光的 GL 驱动时，unshaded 材质仍保持同一外观；灯光节点保留但不影响。
2. 玩家冲线即结算；10 s 后未完赛 AI 以完成百分比（DNF）显示，不继续模拟。若需全部完赛时间，需要结算后继续快进或外推。
3. AI 与自驾均为脚本策略；玩家胜率取决于线路/加速带/滚石处理，不是强 rubber-band。seed 24680 自驾第 2、seed 12345 自驾第 4 都真实出现。
4. 1080p 平均 71.4 FPS / P95 23.48 ms；720p P99 有单次 78.8 ms 尖峰（忙负载）。低端设备建议 720p；换机需复测。
5. 无音频/手柄/触控/暂停/存档/联机；小地图为示意投影；隧道顶棚无碰撞；崖壁无碰撞（飞出即 OOB）。
6. 视频为 31% 段落的展示剪辑（标题 1.6 s + 赛道展示），不是完整一局；完整一局时长以 smoke/截图/实测为准。

## 12. 原创与许可

- 参考研究属于父任务 T-20261130-008（B 站视频/体验站只到 `/tmp`）；本任务仅延续自有 Three.js 版玩法/品牌，不复制其代码/资产，更不复制参考站点/视频素材。
- 全部代码、几何、材质、UI、粒子、工具与「滚珠冲刺 / Rolling Rush」品牌为本任务原创；`asset_ids=[]`；无第三方运行时依赖；系统字体运行时不入库；Godot Engine MIT；ffmpeg 仅编码。
- 详见 `CREDITS.md`；迭代与踩坑见 `docs/迭代记录.md`。
