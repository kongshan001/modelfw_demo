# 滚珠冲刺 · Rolling Rush（Godot 版）

原创弹珠下坡竞速小游戏，Godot **4.6 / GL Compatibility** 原生实现。4 颗弹珠沿一条 **1.86 km** 的蛇形峡谷赛道冲下：压加速带、躲摆滚石、顶住随机侧风，穿过 3 个检查点，先到终点者胜。

只延续本线程 T-20261130-008（Three.js 版）的**抽象玩法与自有品牌**；没有复用 Three.js 版代码/资产，更没有使用参考站点或视频的素材。项目内所有赛道、弹珠、环境、UI、粒子和工具均为本任务原创/程序化生成。

## 效果展示

![侧风与峡谷追逐：4 颗粒弹珠、护栏、加速带与实时排名](docs/shots/07_sidewind_1920.png)

![第二段隧道内部：拱顶、金色灯带与摆滚石](docs/shots/08_tunnel_1920.png)

![真实一局结算：第 2 名 / 1:27.9 / 3 个分段 / 4 名选手](docs/shots/09_results_1920.png)

![10 秒演示 GIF](docs/shots/marble_race_10s.gif)

10 秒完整 MP4（1920×1080 / 30fps / 3.9 MB）：[`docs/shots/marble_race_10s.mp4`](docs/shots/marble_race_10s.mp4)

> 截图与视频全部来自真实 GPU（Intel HD Graphics 6000 / OpenGL 4.1 / GL Compatibility），不是 mockup。另有标题、倒计时、起步、加速带、滚石、高空视角与 1280×720 布局图，共 10 张，见 [`docs/shots/`](docs/shots/)。

## 运行

```bash
godot --path godot-marble-race
# 或指定窗口
godot --path godot-marble-race --resolution 1280x720
```

- Godot **4.6 stable**；`project.godot` 使用 **GL Compatibility**，无第三方运行时依赖、无外部贴图/模型/字体文件。
- 逻辑基准分辨率 1280×720；3D 在窗口分辨率原生渲染，UI 用 1280×720 设计稿等比缩放。
- 中文 UI 使用 Godot 系统字体回退（PingFang SC / Hiragino / Noto CJK / 雅黑）。
- 直接开赛：`godot --path godot-marble-race -- --autoplay`（跳过标题与倒计时）。

## 操作

| 操作 | 键位 | 说明 |
| --- | --- | --- |
| 转向 | `A` `D` / `←` `→` | 左右修正线路；弯道有倾斜，护栏会兜住大部分失误 |
| 加速 / 俯冲 | `W` / `↑` | 按住获得额外切向推力（重力仍是主要动力） |
| 刹车 | `S` / `↓` | 减速修正线路 |
| 跳跃 | `空格` | 沿赛道法线起跳，可越过滚石 |
| 切换视角 | `C` | 追尾 / 高空跟随 |
| 回到检查点 | `R` | 比赛中回最近检查点；结算页再按重开 |
| 开始 / 重开 | `Enter` / 点击按钮 | 标题页与结算页 |

> 按 T-008 的参考映射：下坡动力来自重力与加速带；`W` 俯冲加速、`S` 刹车、`空格` 跳跃。

## 玩法与变数

- **一局约 1 分 22 秒–1 分 28 秒**（自驾实测；玩家线路/加速带使用会改变成绩）。AI 完赛约 1:14–1:37。
- **8 条加速带**：金色 chevron 贴片，压中后 +6.2 冲量并持续 1.35 s 推力，金色粒子尾迹；每颗弹珠冷却 1.6 s。
- **8 颗摆滚石**：`AnimatableBody3D` 球体障碍横向摆动，带地面警示环；撞上会弹开/失速，可跳过。AI 用预测车道提前避让。
- **随机侧风**：首轮 12–16 s，之后每 16–22 s，持续 3.2 s，横向力 7.4；HUD 显示 `侧风 →/←`，全场弹珠都受影响。
- **AI 间歇冲刺**：首轮 8–12 s，之后每 9–15 s，随机 AI 获得 1.6 s 额外推力；HUD 显示「X 加速了！」。
- **检查点 / 出界**：3 个检查点 + 终点；飞出护栏、跌落或穿出赛道会重置到最近检查点（计时不暂停）。R 手动回检查点。
- **结算**：真实名次、总用时、3 个分段、4 名选手成绩；玩家冲线后 10 s 内未完赛的 AI 以完成百分比结算（DNF）。结算页支持「再来一局」和「返回起点」。
- 所有随机事件使用固定种子（工具可复现）；默认每局随机，`set_seed()`/演示固定为指定种子。

## 原创赛道与场景

- 手写 41 个控制点的 Catmull-Rom 蛇形下坡曲线，弧长重采样 **1,866 个样本 / 全长 1,864.52**；终点 `finish_s = 1,774.52`。
- 断面：半宽 **5.2**、碗深 **0.95**、护栏高 **1.45**；弯道自动倾斜（最大 0.16 rad）。
- **2 个跳台**（s≈239 / 1038）、**2 段拱顶隧道**（s≈596–636 / 1223–1261，金色灯带）、**3 个检查点**（443.63 / 887.26 / 1330.89）、起终点门架与跨路横幅。
- 视觉与碰撞共用同一三角网：`ConcavePolygonShape3D` + `backface_collision=true`，约 **44,760** 个碰撞三角面；向下射线/球体接触在 4 个采样点验证。
- 原创暮光峡谷：程序化崖壁（6 层色带 + 高频起伏）、崖顶针叶林 440 棵、岩石 531 块、远山；全部 **MultiMesh + 共享材质**。
- 弹珠为 `RigidBody3D` + `SphereShape3D`（半径 0.55、连续碰撞检测），材质是原创空间 shader（unshaded 假光 + 高光 + 边缘光 + 旋涡）；贴地软影、尘土、火花、加速尾迹均为程序化粒子。

## 性能（真实 GPU）

采样口径：Intel HD Graphics 6000 / OpenGL 4.1 / **GL Compatibility**；关闭垂直同步、`Engine.max_fps=0`；在隧道段（4 弹珠 + 完整 HUD）预热后采样 240 帧。本次验收时系统 loadavg 6.8 / 4.4 / 4.2；早期探针在 3.2–4.3（忙碌机器，数字会随负载波动）。

| 分辨率 | 平均帧时间 | FPS | P95 | P99 | draw calls | 三角形 | 节点 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **1920×1080**（SubViewport 离屏） | 14.01 ms | **71.4** | **23.48 ms** | 27.79 ms | 119 | 92,294 | 265 |
| **1280×720**（真实窗口） | 8.99 ms | **111.2** | **11.64 ms** | 78.80 ms（单次尖峰） | 119 | 92,294 | 264 |

- CPU 物理 60 Hz + Godot 3D 物理插值；4 个 RigidBody3D + 8 个 kinematic 滚石。
- 96% 帧在 1080p 下低于 25 ms；720p P99 的单次 78.8 ms 尖峰在忙负载下出现，P95 与平均均远高于 30 fps 要求。
- 优化重点：所有场景材质 unshaded 烘焙顶点光（见下）；树木/岩石/远山 MultiMesh；UI 标记改 `TextureRect`、进度条改 `ColorRect`、小地图路径只画一次；UI 更新错峰到 10 Hz/5 Hz。1080p P95 因此从 **43 ms 降到 23.5 ms**。

## 验证

```bash
cd godot-marble-race
godot --headless --path . --editor --quit          # 导入，0 解析错误
godot --headless --path . -s tools/smoke_marble_race.gd   # 68 项，末行 MARBLE_RACE_SMOKE_OK
godot --headless --path . --quit-after 600         # 无窗口 600 帧，扫描 ERROR
godot --path . --resolution 1280x720 --quit-after 900 -- --autoplay  # 真实 GPU 开赛，扫描 ERROR
godot --path . --resolution 1280x720 -s tools/perf_marble_race.gd
godot --path . -s tools/perf_marble_race_1080.gd
godot --path . --fixed-fps 60 -s tools/screenshot_marble_race.gd  # 10 张截图
bash tools/build_media.sh                          # 10s MP4 + GIF（30fps 帧采集）
./tools/verify.sh                                  # 一键：上述核心检查 + 媒体存在性
```

最近一次结果（真实输出）：

| 检查 | 结果 |
| --- | --- |
| 导入 / headless 600 帧 / GPU 900 帧 `--autoplay` | 0 `SCRIPT ERROR` / 0 `ERROR:`（日志仅引擎版本与 OpenGL 行） |
| smoke | **68 / 68 PASS，failures=0，`MARBLE_RACE_SMOKE_OK`** |
| 赛道 / 碰撞 | 全长 1,864.52，终点 1,774.52；3 CP 升序；8 加速带 / 8 滚石 / 2 跳台 / 2 隧道；`StaticBody3D + ConcavePolygonShape3D`；4 处射线命中 |
| 物理 | 4 颗弹珠；5 s 前进 61.1 m；跳跃离地 h=0.89；转向横向速度 ±；60 Hz tick；插值开启 |
| AI / 变数 | 4 个不同名次；滚石横摆 Δu=0.488；AI 冲刺计时器；侧风触发并在 3.2 s 后归零；C 视角切换 |
| 检查点 / 终点 | 3 CP + 3 个分段；冲线进入结算；玩家名次 1–4 有效；结算 UI 显示 |
| 出界 / 重开 | 出界计数 +1 并回到起点；R 回到最近检查点；重开后倒计时/时间/分段/完赛标记清零 |
| 截图 | 10 张：9×1920×1080（标题/倒计时/起步/加速带/滚石/高空/侧风/隧道/结算）+ 1×1280×720 |
| 视频 | MP4 1920×1080 / 10.0 s / 30 fps / 3.9 MB；GIF 800×450 / 10.0 s / 7.3 MB |
| 性能 | 720p 111.2 FPS / P95 11.64 ms；1080p 71.4 FPS / P95 23.48 ms；119 draw calls / 92,294 tris |

## 目录

```text
godot-marble-race/
├─ project.godot               # Godot 4.6 / GL Compatibility / 60 Hz 物理 / 物理插值
├─ scenes/
│  ├─ race.tscn                # 主场景（根节点 + race_scene.gd）
│  └─ demo.tscn                # 10 秒演示时间线（标题 → 31% 段赛道 → 隧道 → 高空 → 加速带）
├─ scripts/
│  ├─ race_scene.gd            # 状态机 / 事件 / 排名 / 相机 / UI 接线 / 验收接口
│  ├─ track.gd                 # 中心线 / 半管断面 / 碰撞 / 跳台 / 隧道 / 加速带 / 检查点门架
│  ├─ world.gd                 # 天空 / 雾 / 崖壁 / 树石 / 远山（unshaded 烘焙顶点光）
│  ├─ marble_racer.gd          # RigidBody3D 弹珠 / 物理 / 检查点 / 出界 / 粒子
│  ├─ ai_driver.gd             # AI 前视选道 / 加速带 / 滚石预测 / 避让
│  ├─ boulder.gd               # AnimatableBody3D 摆滚石
│  ├─ race_ui.gd               # 中文 HUD / 标题 / 结算
│  ├─ progress_widget.gd       # 进度条（ColorRect/TextureRect，无每帧重绘）
│  ├─ minimap_widget.gd        # 小地图（静态路径 + 4 个标记精灵）
│  ├─ race_fx.gd               # 火花 / 尘土 / 加速 / 彩带 / 空气微尘
│  ├─ tex_kit.gd               # 运行时径向纹理
│  └─ demo_race.gd             # 10 秒演示时间线
├─ shaders/
│  └─ marble.gdshader          # 原创弹珠 unshaded 假光/旋涡/高光
├─ tools/
│  ├─ smoke_marble_race.gd     # 68 项 smoke
│  ├─ perf_marble_race.gd      # 720p 真实窗口性能
│  ├─ perf_marble_race_1080.gd # 1080p 离屏性能
│  ├─ screenshot_marble_race.gd# 10 张真实 GPU 截图
│  ├─ capture_marble_race.gd   # 30fps 帧采集
│  ├─ build_media.sh           # ffmpeg → MP4/GIF
│  └─ verify.sh                # 一键验收
├─ docs/
│  ├─ shots/                   # 截图 / MP4 / GIF
│  └─ 迭代记录.md
├─ TECH.md / CREDITS.md / README.md
```

## 实现要点

- **物理**：`RigidBody3D` 球体 + 连续碰撞检测；切向俯冲力 4.2、W 额外 3.3、刹车 8.5、转向 11.0（空中 34%）、跳跃 7.2、加速带 +6.2 冲量 +13.5 推力 1.35 s、滚动空气阻力 0.006·v²、限速 44。
- **赛道查询**：每 tick 在中心线样本的局部坐标 `(s, u, h)` 上做最近点搜索（上一帧索引 ±28 提示），检查点/终点/出界/相机/AI 共用。
- **AI**：前视 11+0.48·v，主动瞄准 4–34 m 内加速带；用滚石当前 u 与 ETA 预测换道；对前车横向让位；3 个技能档 1.02/0.99/0.96。
- **逻辑/视图分离**：物理与检查点在 `MarbleRacer`，状态机/事件/排名在 `race_scene.gd`；headless smoke 与实机共用同一套规则。
- **固定种子**：`set_seed()`；演示/截图/性能工具均固定种子；默认每局递增随机。
- **GL Compatibility 直射光坑**：本机 Intel HD 6000 的 GL Compatibility 下 `DirectionalLight3D` / `OmniLight3D` 对网格不生效（godot-garden 已记录同问题）。本作用 **unshaded + 烘焙顶点光** 保证视觉一致；灯光节点与天空光保留给支持直射光的驱动，弹珠用自定义空间 shader 做假光/高光。

## 已知限制

- 玩家冲线即结束；10 s 内未完赛的 AI 以完成百分比（DNF）结算，不继续模拟到全部冲线。
- AI 不是完美车手：会吃加速带，也会被侧风/滚石影响；自驾成绩 1:22–1:28 是脚本成绩，不等于人类最优。
- GL Compatibility 下没有实时阴影/SSAO/SDFGI/体积雾；山体/隧道为低模 + 烘焙光 + 雾 + glow。
- 隧道顶棚为视觉拱顶（无碰撞，弹珠正常跳跃高度碰不到）；崖壁无碰撞，飞过护栏会触发 OOB 重置。
- 720p P99 在忙负载下出现单次 78.8 ms 尖峰；1080p P99 27.79 ms。性能数字需按 loadavg 复测。
- 无音频、手柄、触控、暂停、存档或联机；小地图是 XZ 示意投影，不是等比俯视地图。

## 原创与许可

- 玩法抽象参考：B 站 `BV1AcyYzoEnu`（技术探客）与 <https://marbledescent.co.uk>，由父任务 T-20261130-008 在 `/tmp` 完成研究；本任务只延续自有 Three.js 版的机制与品牌，**未复制**任何参考站/视频/Three.js 项目的代码、模型、贴图、字体、UI 或品牌。
- 全部代码、赛道、几何、材质、UI、粒子与品牌「滚珠冲刺 / Rolling Rush」为本任务原创/程序化生成；未使用 KayKit/Fox 等外部模型，`asset_ids=[]`。
- Godot Engine 4.6（MIT）；系统字体仅运行时调用，不分发字体文件；ffmpeg 只用于媒体编码。详见 [`CREDITS.md`](CREDITS.md)。
- 技术细节、复用与性能口径见 [`TECH.md`](TECH.md)；本轮改动/踩坑见 [`docs/迭代记录.md`](docs/迭代记录.md)。

任务：`T-20261130-011`（T-20261130-008 的 Godot 4.6 follow-up）。
