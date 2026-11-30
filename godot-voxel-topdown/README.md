# 体素夜营 · Voxel Night Camp

Godot 4.6 / GL Compatibility 的原创体素俯视夜景 demo：方块地形与林间营地、暖橙火把、蓝色发光机器人、正交俯视相机；WASD 探索，F 点亮火把。

只复刻公开视频里「体素俯视 + 夜营灯光」的视觉与交互语言；代码、地形、机器人、木结构、配色与中文 UI 均为本任务原创，**没有**使用视频作者下载包、AI 资产或品牌。参考说明见 [CREDITS.md](CREDITS.md)。

## 效果展示

![营地全景](docs/screenshots/01_camp_overview.png)

*营地全景：MultiMesh 方块地形 + 石环 + 篝火 + 木质门廊 / 瞭望塔；机器人蓝色辉光与门火把。*

![机器人蓝色发光](docs/screenshots/02_robot_blue_glow.png)

*原创体素机器人「萤」：青色面罩 / 胸灯 / 天线，OmniLight + 加法光晕 + 贴地蓝光。*

![夜景全景](docs/screenshots/04_night_wide.png)

*夜巡全景：6 支火把全部点亮后的暖橙光池与蓝色机器人对比，正交俯视 72°。*

![10 秒演示 GIF](docs/voxel_topdown_10s.gif)

[完整 10 秒 MP4](docs/voxel_topdown_10s.mp4)（1280×720 / 30fps）

更多截图：`docs/screenshots/` 下另有火把交互、门廊行走、篝火特写、调试遥测与门廊正面。

## 快速运行

```bash
godot --path godot-voxel-topdown
# 指定窗口
godot --path godot-voxel-topdown --resolution 1280x720
```

- 逻辑分辨率 1280×720（`canvas_items` 拉伸）；3D 可在 1920×1080 窗口原生渲染。
- 无第三方运行时依赖；无外部贴图/模型/字体文件，中文 UI 使用 Godot 系统字体回退。
- 启动在营地入口，穿过木门进入营地；默认点亮门侧 2 支火把。

## 操作

| 操作 | 效果 |
| --- | --- |
| `WASD` / 方向键 | 以当前相机朝向移动 |
| `Shift` | 冲刺 |
| `Space` | 跳跃（可跳上 1 格台阶） |
| 右键拖动 | 环绕相机（等轴 / 俯视） |
| 滚轮 | 正交视野缩放（6.5–32） |
| `F` | 点亮 / 熄灭最近 2.8 m 内的火把 |
| `R` | 回到营地入口 |
| `H` | 隐藏 / 显示界面 |
| `F3` | 调试遥测（FPS / draw calls / 实例 / 相机） |

## 场景

- **地形**：40×40 体素网格，1 m 方块；值噪声高度 1–4 格，外缘断崖入夜海，中央营地平整；草地 / 土坡 / 岩壁。
- **营地**：篝火（石圈 + 柴堆 + 火苗 + 余烬粒子 + 暖光）、木质门廊（蓝色符文）、瞭望塔（爬梯 / 平台 / 收分屋顶）、围栏、长凳、倒木、树桩、枯树。
- **植被**：16 棵方块树（分层树冠 + 苔色顶层）、18 处岩石、260 簇草、发光蘑菇。
- **夜氛围**：菲涅耳式加法光晕（火把 / 篝火 / 机器人 / 符文）、深度雾、萤火虫粒子、贴地软影、HUD 暗角。
- **机器人**：程序化约 20 个方块部件，行走摆腿 / 跳跃收腿，青色面罩 / 胸灯 / 肩灯 / 小腿灯；点光 + 光晕 + 地面蓝光。

## 体素与性能

所有静态方块按材质合并进 **MultiMesh**（8 个渲染批次 + 1 个接触影批次），只有可交互火把、灯光、光晕、粒子使用节点；**没有逐方块 Node**。

| 指标 | 值 |
| --- | --- |
| 体素实例（含草 / 木 / 石 / 路径 / 发光） | ~2.4k |
| MultiMesh 批次 | 9 |
| 可交互火把 / 默认点亮 | 6 / 2 |
| 道具碰撞盒 | 63 |
| 灯光 | 1 个带阴影的月光 + 1 个补光 + 8 个 Omni |
| 720p draw calls（全火把 + 宽视野） | 209 |

### 实测（Intel HD Graphics 6000 / OpenGL 4.1 / GL Compatibility）

| 场景 | 分辨率 | FPS | 帧时间 | draw calls |
| --- | --- | --- | --- | --- |
| 窗口探针 240 帧 | 1280×720 | **76.6** | 13.06 ms | 209 |
| 离屏探针 180 帧 | 1920×1080 | **35.6** | 28.09 ms | 209 |
| 窗口探针（系统把 1920×1080 限制为 1440×762） | 1440×762 | 69.5 | 14.39 ms | 209 |

探针均开启全部 6 支火把并使用宽视野（最坏情况），关闭垂直同步、`max_fps=0`。1080p 在 Intel HD 6000 上仅略高于 30fps；低端设备建议 1280×720。详见 [docs/TECH.md](docs/TECH.md)。

## 交互规则

- 火把是唯一交互对象：靠近 2.8 m（水平距离）内出现 `[F]` 提示；点亮 / 熄灭立即生效，HUD 计数与目标同步。
- 6 支全部点亮后目标变为「目标达成 · 营地已全部点亮 ✓」。
- 碰撞：地形为顶面 / 侧面三角网；树 / 石 / 木结构为盒子碰撞；营地外圈有围栏，需走门廊或塔侧缺口进出；边界墙防止离开地图。

## 验证

```bash
cd godot-voxel-topdown
godot --headless --path . -s tools/smoke_voxel_topdown.gd     # VOXEL_TOPDOWN_SMOKE_OK（64 项）
godot --path . --resolution 1280x720 -s tools/probe_voxel_topdown.gd
godot --path . -s tools/probe_voxel_topdown_1080.gd
godot --path . -s tools/screenshot_voxel_topdown.gd           # 8 张 1920×1080
bash tools/verify.sh                                          # 全量验收
```

10 秒演示（Movie Maker 固定 30fps → MP4 / GIF）：

```bash
bash tools/build_media.sh
```

## 文件结构

```text
godot-voxel-topdown/
├── project.godot
├── scenes/          main.tscn · demo.tscn（10s 演示时间线）
├── scripts/         main / voxel_world / voxel_batch / robot / follow_camera / hud / demo_capture
├── shaders/         vignette · soft_shadow · ground_light
├── tools/           smoke · probe(720p/1080p) · screenshot · build_media · verify
└── docs/            TECH.md · 迭代记录.md · screenshots/ · voxel_topdown_10s.mp4/.gif
```

## 已知限制

- 1080p 在 Intel HD 6000 上 35.6fps（探针），余量很小；720p 76.6fps。
- GL Compatibility 不支持 SSAO / SDFGI / 体积雾；使用深度雾 + 加法光晕 + 贴地软影近似。
- 月光方向阴影为 1024 单级正交贴图，在低端 GL 驱动上较柔；接触影补充物体落地感。
- 1 格高差需要跳跃；无自动寻路。
- 无音频、无存档；这是视觉 / 探索 demo。

## 许可与原创

项目代码与资产为本任务原创（MIT 风格的仓库内使用）；参考视频仅用于理解视觉 / 交互语言，未复制任何工程、素材或品牌。详见 [CREDITS.md](CREDITS.md)。
