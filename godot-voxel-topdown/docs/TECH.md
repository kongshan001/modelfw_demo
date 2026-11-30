# TECH · 体素夜营

Godot **4.6 stable** / 3D / **GL Compatibility** / 1280×720 逻辑分辨率。目标：Intel HD 6000 上 720p ≥30fps，1080p 可运行；全程无第三方运行时依赖。

## 1. 运行与设置

- `project.godot`：`renderer/rendering_method="gl_compatibility"`，`window/stretch/mode="canvas_items"`，MSAA 关闭，方向光阴影 1024，`run/max_fps=60`，启动时关闭垂直同步（探针）/可在项目设置恢复。
- 3D 渲染在窗口分辨率原生进行；2D HUD 使用 1280×720 逻辑坐标。
- 主场景 `scenes/main.tscn` 只有根节点 + `scripts/main.gd`；世界 / 机器人 / 相机 / HUD 全部程序化创建。
- 输入不写 `project.godot`，由 `main.gd::_ensure_inputs()` 在运行时注册物理键（WASD / 方向键 / Shift / Space / F / R / F3 / H），与仓库其它 demo 的做法一致，也便于 headless 测试。

## 2. 文件职责

| 文件 | 职责 |
| --- | --- |
| `scripts/voxel_world.gd` | 高度图、地形 / 树 / 石 / 木结构 / 火把 / 篝火 / 粒子 / 光晕 / 接触影 / 碰撞；每帧火光闪烁；交互 API |
| `scripts/voxel_batch.gd` | MultiMesh 批次：收集 `Transform3D + Color`，一次 build 成 1 个 MultiMeshInstance3D |
| `scripts/robot.gd` | CharacterBody3D 程序化机器人；移动 / 跳跃 / 摆腿；蓝光、光晕、贴地蓝光、软影 |
| `scripts/follow_camera.gd` | 正交俯视跟随相机；右键环绕、滚轮缩放；`set_view` / `snap` / `place_now` |
| `scripts/hud.gd` | 中文 HUD：标题 / 目标 / 遥测 / 操作 / 交互提示 / Toast / 调试 / 暗角 |
| `scripts/main.gd` | 环境（WorldEnvironment / 月光 / 补光）、世界接线、交互、调试统计、工具接口 |
| `scripts/demo_capture.gd` | 10 秒演示时间线（Movie Maker 固定 30fps 录制） |

## 3. 体素与渲染批次

- 网格 40×40，格宽 1 m；`_height_for(x,z)` = 两层值噪声 + 海岸衰减 + 中央营地平整 + 南入口走廊；高度 1–4 格，`0` 表示无方块（夜海）。
- 每列两个实例：顶面草方块（1×1×1）+ 下方土/岩体（1×(h-1)×1）；单次 `MultiMesh` 提交。
- 8 个静态批次（`BatchTerrainTops` / `TerrainSides` / `GrassTufts` / `Woodwork` / `Foliage` / `Rocks` / `PathTiles` / `BlueGlow`）+ 1 个 `BatchContactShadows`。
- 实例色通过 `MultiMesh.use_colors=true` + `StandardMaterial3D.vertex_color_use_as_albedo=true` 着色；共享材质减少状态切换。
- 只有火把火焰 / 光晕 / 篝火火焰 / 符文光晕 / 粒子 / 夜海 / 机器人部件是独立节点；**没有逐方块 Node**。烟测限制世界内 `MeshInstance3D` ≤48。
- 发光批次使用 unshaded + emission（能量 2.4），配合 Environment glow（additive、threshold 0.80）。

## 4. 碰撞（重要坑）

- 地形碰撞：从高度图生成顶面 + 暴露侧面三角网，`ConcavePolygonShape3D`（约 2,964 三角形），挂在一个 `StaticBody3D` 上；道具用 63 个 `BoxShape3D`；四周不可见边界墙。
- **三角面绕序**：Godot 的前向与右手叉积相反。最初的 `a,b,c / a,c,d` 顶点序导致从上方看是背面，射线检测不到地面、`is_on_floor()` 为 false、机器人下沉卡住。改为 `a,c,b / a,d,c`（顶面朝 +Y）后射线 / 落地 / 行走全部正常，且不需要 `backface_collision=true`（更省）。
- 机器人：CapsuleShape3D r=0.36 / h=1.66，碰撞层 2 / 掩码 1；地形与道具在层 1；`floor_snap_length=0.35`、`floor_max_angle=52°`。
- 1 格高差通过跳跃跨越（Jump 6.1，重力 22），营地中央完全平整，外圈有缓坡 / 断崖。

## 5. 相机

- `Camera3D.PROJECTION_ORTHOGONAL`，默认 `yaw=25°`、`pitch=66°`、`view_size=19.5`（正交视野高度，世界单位）；pitch 限制 34°–78°，视图 6.5–32。
- 位置：`focus + (sin(yaw)cos(pitch), sin(pitch), cos(yaw)cos(pitch)) * 30`，平滑 `lerp`（`1-e^-6.5Δt`），`look_at(focus)`；focus = 机器人 + (0,1.05,0)。
- 右键拖动改 yaw/pitch；滚轮改 view_size；WASD 以 `yaw` 作屏幕相对方向（`fwd=(-sin yaw,0,-cos yaw)`、`right=(cos yaw,0,-sin yaw)`）。
- 截图 / 工具通过 `main.set_view(yaw,pitch,size)` + `snap()` 直接构图。

## 6. 光照 / 后处理预算

| 项 | 参数 |
| --- | --- |
| 月光 DirectionalLight3D | 色 (0.74,0.80,0.93)，能量 0.98，正交阴影 1024，bias 0.05，normal bias 1.5 |
| 补光 DirectionalLight3D | 冷蓝 0.20，无阴影 |
| 环境光 | 颜色 (0.26,0.27,0.27)，能量 0.92；BG_COLOR #070c13 |
| 火把 Omni ×6 | 暖橙，能量 2.85，range 9.0，无阴影（逐帧 ±0.2 闪烁） |
| 篝火 Omni | 能量 4.0，range 14.0，无阴影 |
| 机器人 Omni | 青蓝，能量 1.85，range 6.0，无阴影 |
| 雾 | 指数雾，density 0.010，色 (0.10,0.13,0.17)，aerial 0.2 |
| Glow | additive，intensity 0.92，bloom 0.18，HDR threshold 0.80 |
| Tonemap | Filmic，曝光 1.12，white 1.35；对比 1.06 / 饱和 1.08 |
| 光晕 | 运行时 `GradientTexture2D` 径向渐变 + billboard + additive quad（无外部贴图） |
| 接触影 | `soft_shadow.gdshader` 的 MultiMesh 平面（树 / 石 / 门 / 塔 / 火把 / 杂物） |
| 粒子 | 萤火虫 42 个、篝火余烬 18 个，`CPUParticles3D`（GL 兼容，无 GPU 粒子 shader） |

GL Compatibility 无 SSAO / SDFGI / 体积雾 / 屏幕空间反射；夜景依赖「低环境光 + 强局部暖光 + 加法光晕 + 深度雾 + 贴地影」组合。所有光照与雾参数都在 `main.gd::_build_environment()` 集中可调。

## 7. 交互与 HUD

- 火把交互半径按 **水平距离** 判定（火焰与灯笼在 2–3.5 m 高，垂直距离不参与）；`F` 切换，亮 / 灭同步火焰、点光、光晕、HUD 计数。
- HUD 全程序化（PanelContainer / Label / ColorRect），中文依赖 Godot 系统字体回退；暗角在独立于 `HudRoot` 的 CanvasLayer 子节点上，`H` 隐藏 UI 时仍保留氛围。
- 截图时 `hud.set_capture_scale(1.5)` 把 1280×720 设计稿整体放大到 1920×1080，避免 UI 偏小。
- 调试面板 `F3`：FPS、进程峰值、draw calls、视口、体素实例 / 批次、树 / 石 / 碰撞、火把 / 灯光、机器人位置 / 速度、相机。

## 8. 性能实测

机器：**Intel(R) HD Graphics 6000 / OpenGL 4.1 INTEL-18.8.16 / macOS**；GL Compatibility；关闭垂直同步、`max_fps=0`；6 支火把全亮 + 宽视野（最坏情况）。

| 探针 | 分辨率 | 帧数 | FPS | 帧时间 | draw calls | 实例 | 批次 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `probe_voxel_topdown.gd`（窗口） | 1280×720 | 240 | **76.6** | 13.06 ms | 209 | 2447 | 9 |
| `probe_voxel_topdown.gd`（窗口；系统限制） | 1440×762 | 240 | 69.5 | 14.39 ms | 209 | 2447 | 9 |
| `probe_voxel_topdown_1080.gd`（离屏） | 1920×1080 | 180 | **35.6** | 28.09 ms | 209 | 2447 | 9 |

- 窗口请求 1920×1080 时 macOS 会把窗口限制为 1440×762；1080p 使用 1920×1080 SubViewport 离屏验证。
- 截图中 HUD 的 FPS 包含 PNG 回读 / SubViewport 截图开销（18–51 波动），不作为性能依据；以探针为准。
- 绘制调用预算：9 个 MultiMesh + 机器人约 20 个部件 + 火焰 / 光晕 / 粒子 / 夜海 + HUD；月光阴影 pass 会把实体再画一遍，仍是主要固定成本。

## 9. 验收工具

```bash
godot --headless --path . --editor --quit                    # 导入
godot --headless --path . -s tools/smoke_voxel_topdown.gd    # 64 项，VOXEL_TOPDOWN_SMOKE_OK
godot --headless --path . --quit-after 600                   # 0 ERROR
godot --path . --resolution 1280x720 --quit-after 600         # GPU 0 ERROR
godot --path . --resolution 1280x720 -s tools/probe_voxel_topdown.gd
godot --path . -s tools/probe_voxel_topdown_1080.gd
godot --path . -s tools/screenshot_voxel_topdown.gd           # 8×1920×1080
bash tools/verify.sh
```

演示视频：`tools/build_media.sh` 用 Movie Maker `--write-movie ... --fixed-fps 30 --quit-after 305` 输出 1280×720 PNG 序列，ffmpeg 编码 H.264 MP4 与 640 宽 10fps GIF。Movie Maker 模式墙钟帧率很低（2–5），因此演示时间线隐藏遥测面板，避免把离线录制速度误读为游戏性能。

## 10. 已知问题 / 后续

1. 1080p 35.6fps 余量小；若需更高余量，可关闭月光阴影或降 glow 到 720p 级别。
2. 低端 GL 驱动上方向光阴影可能偏软 / 不明显；接触影已作兜底。
3. 体素台阶不可自动跨越，需要跳跃；没有自动寻路 / 攀爬。
4. 营地围栏限制直接穿行，只能走门廊或塔侧缺口；属于设计而非 bug。
5. 无音频、无存档、无移动端触控；范围外。
