# TECH · Blender × Godot 特效实验室

> 任务：`T-20261213-001`（父线程：Blender FX 模型 → Godot 高质量特效管线）
> 引擎：Godot **4.6 stable** · **GL Compatibility** · 1280×720 · 无第三方运行时依赖
> 资产：Blender **3.4.1** headless 生成；本项目全部原创
> 复用：**GT-S01**、**GT-R11**、**GT-R12**、`blender-godot-pipeline-test`、`blender-hb7`（详见 §9）

## 1. 范围与 IP 边界

| 项 | 内容 |
| --- | --- |
| 本任务 | 用 Blender 3.4.1 生成原创 FX 网格（鲤鱼/飘带/刀光/法阵）→ GLB → Godot 4.6 GL Compatibility 特效场景；A/B 对照、参数台、性能与媒体 |
| 只借鉴抽象 | Blender headless 管线、glTF 导出契约、UV/极坐标 VFX、3D 拖尾分层、加色 fallback；**未复制**任何第三方模型/贴图/代码/UI/品牌 |
| 未使用 | 参考游戏/视频、Tripo/AI 生成资产、第三方模型/贴图/字体文件、付费插件、CDN、外部运行时库 |
| 引擎例外 | 无。任务明确 Godot 4.6 + GL Compatibility |
| 平台 | 本机 Intel Mac / Intel HD Graphics 6000 / OpenGL 4.1；换机需复测灯光与性能 |

## 2. 复用与本任务新增

| 类别 | 内容 |
| --- | --- |
| `tech_refs` | **GT-S01**：Blender 3.4.1 → GLB 的 apply transforms / Y-up / `export_nla_strips=False` / `frame_start=0` / 不 apply 形态键；**GT-R11**：UV/极坐标/角度窗口/拖尾/指数衰减的 VFX 组织方式；**GT-R12**：3D 拖尾分层与 A/B 决策（R1/R2/R5） |
| 项目内复用 | `blender-godot-pipeline-test`：apply transforms / Y-up / 导入断言 / 本机 GL 灯光失效结论；`blender-hb7`：Blender 3.4.1 在 Intel Mac 可用；`godot-radar-scan-afterglow`：screenshot/probe/smoke/verify 工具组织；`godot-marble-race`：GL unshaded + 顶点光/假光、中文字体回退与 UI 风格 |
| 直接复用 | Godot Engine 4.6（MIT）；Blender 3.4.1（GPL）；ffmpeg；Pillow（仅做 A/B 拼图）；macOS 系统字体（运行时回退，不随项目分发） |
| 真新做 | 6 个 GLB 的几何/UV/顶点色/骨骼/动画、Blender headless 构建脚本与 GLB 解析报告；所有 shader（水/鲤鱼/飘带/刀光/法阵/拖尾）；程序化鱼/飘带/刀光/法阵；鱼群/剑士/池塘/石灯/UI；A/B 切换、参数台、自动演示、截图/GIF/MP4 与验收工具 |

## 3. 文件职责

| 文件 | 职责 |
| --- | --- |
| `blender/build_fx_assets.py` | 原创程序化建模；UV/顶点色/骨骼/动画；GLB 导出；GLB JSON 解析 + Blender 复导入报告 |
| `scripts/fx_lab.gd` | 主控：环境/相机/输入/自动演示/参数分发/测试 API；建立 Arena/Koi/Hero/Ribbon/Trail/Spawner/UI |
| `scripts/arena.gd` | 水面 shader、圆岛、边缘石、荷叶/莲花、石灯/假光晕、月/星、气泡/花瓣 |
| `scripts/koi_school.gd` | 3 个 GLB × 4 实例（骨骼游泳）+ 3 个 MultiMesh（程序化）+ 发光 Sprite；共享鱼轨道；水波槽 |
| `scripts/hero.gd` | 程序化剑士（袍/头/斗笠/围巾/手臂/剑）；挥剑关键帧；剑尖 Marker；飘带挂点 |
| `scripts/ribbon_fx.gd` | 载入 ribbon.glb 并播放 6 骨动画；程序化飘带；UV/亮度/透明度/溶解参数 |
| `scripts/sword_trail.gd` | 每帧采样剑尖；按相机方向构建 ribbon；0.15–0.6s 拖尾长度 |
| `scripts/fx_spawner.gd` | 刀光/法阵两套网格（GLB + 程序化）；0.55s/2.2s 生命周期；火花/光尘；A/B 切换 |
| `scripts/fx_ui.gd` | 中文参数台、7 slider、6 按钮、源/对比/性能标签、提示条 |
| `scripts/proc_mesh.gd` | 程序化鱼（3 变体）、飘带、刀光、法阵、水面、荷叶、柔和/花瓣贴图 |
| `scripts/demo_fx.gd` | 10s 确定性时间线（相机/刀光/法阵/源切换/参数变化） |
| `shaders/*.gdshader` | 水面、鲤鱼、飘带、刀光、法阵、剑尖拖尾 |
| `tools/*` | GLB 断言、smoke、probe、截图、视频/GIF、A/B 拼图、全量验收 |

## 4. 世界与相机

- 水面圆盘半径 10.4 m，岛半径 2.45 m、顶面 y=0.36；鱼轨道半径 3.3–6.3、y=0.025–0.115（背脊露出不透明水面）。
- 鱼群共享轨道参数（半径/速度/方向/相位/摆动/深度）；Blender 鱼与程序化鱼完全相同，以便 A/B；截图可 `set_fish_frozen(true)` 冻结时钟。
- 4 个相机预设：
  - 池塘全景 `(6.9, 4.9, 8.9) → (0, 0.6, 0)` fov 46
  - 鱼群低机位 `(8.0, 1.25, 1.8) → (0.6, 0.02, 0.6)` fov 43（两盏石灯之间，避免前景遮挡）
  - 剑士与飘带 `(3.25, 2.35, 4.25) → (0, 1.02, 0)` fov 40
  - 法阵俯视 `(0.9, 6.5, 1.1) → (0, 0.26, 0)` fov 46
- 相机平滑 `1−e^(−5Δt)`；轻微手持漂移；刀光触发 trauma 0.36 / FOV +3° / 全屏加色闪；法阵 0.16。
- 角色面向相机方向 `look_at((6.9,0.36,8.9))`；剑尖拖尾用相机方向展开宽度，避免侧视时消失。

## 5. 参数台

| key | 范围/默认 | 作用 |
| --- | --- | --- |
| `hue` 冷暖色调 | 0–1 / 0.0 | 全局 tint：冷 `#CCEBFF` → 暖 `#FFDBB3`；用于鱼/飘带/刀光/法阵/拖尾/水 |
| `brightness` | 0.4–2.0 / 1.0 | 所有 FX + 水面亮度 |
| `trail` | 0.15–0.6 / 0.30 | 剑尖拖尾保留秒数 |
| `uv` | 0–3 / 1.0 | 飘带/刀光/法阵/拖尾的 UV 流动速度 |
| `particles` | 0–160 / 70 | 气泡 amount = n，花瓣 = 0.6n；0 时停止发射 |
| `opacity` | 0.15–1.0 / 0.92 | 飘带/刀光/法阵/拖尾透明度 |
| `dissolve` | 0–1 / 0.0 | 所有 FX shader 的噪声溶解阈值 |

- 参数通过 `set_param(key, value)` 统一下发；UI 用 `set_value_no_signal` 回写避免递归。
- 刀光/法阵的透明度 = 全局 opacity × 生命周期 alpha；参数变更时对当前激活 FX 也生效。

## 6. 能量/时间线

- 刀光：0.55 s；`scale 0.78→1.20`、`roll −0.62→0.46`、前 0.10s 淡入、0.32–0.55s 淡出；每次触发重置（连续点击会从头开始）。
- 法阵：2.2 s；0.28s 长到 1.07×，1.45–2.2s 淡出；`rotation.y += 0.55·dt`；材质 shader 内另有 0.25×uv 的极坐标自转。
- 剑尖拖尾：样本间隔 ≥0.012 m，保留 `trail` 秒；每帧用 `SurfaceTool` 重建，UV.x=0 最新 → 1 最旧。
- 自动演示默认开：刀光每 2.8s、法阵每 5.6s；`A` 切换。视频时间线见 `demo_fx.gd`。

## 7. 性能与验收

### 7.1 性能（`docs/perf.json`，权威）

| 项 | Blender 模式 | 程序化模式 |
| --- | ---: | ---: |
| 平均 FPS | **68.2** | **105.3** |
| mean | 14.67 ms | 9.50 ms |
| P95 | **18.74 ms** | **12.78 ms** |
| P99 | 20.82 ms | 17.60 ms |
| 最低（最慢帧） | 42.5 FPS | 49.9 FPS |
| DC | 136（两模式相同，含 UI/粒子） | 136 |

- 环境：Intel HD Graphics 6000 / OpenGL 4.1 / GL Compatibility / 1280×720 / vsync off / `Engine.max_fps=0` / 30 预热 + 180 采样 / loadavg 4.65。
- 另一次 probe（loadavg 3.66）：Blender 76.2 FPS / P95 15.83ms；程序化 116.4 / 11.17ms。
- 采样期间每 20 帧触发刀光、每 60 帧触发法阵；覆盖拖尾重建、粒子、相机 shake、UI。
- 截图/视频写盘会拉低瞬时 FPS；性能只认 probe。

### 7.2 验收命令

```bash
godot --headless --path . --editor --quit
godot --headless --path . -s tools/verify_import.gd   # 61/61
godot --headless --path . -s tools/smoke_fx_lab.gd    # 35/35
godot --headless --path . --quit-after 600            # 0 ERROR
godot --path . --resolution 1280x720 --quit-after 600 # 0 ERROR
godot --path . --resolution 1280x720 -s tools/probe_fx_lab.gd
godot --path . --resolution 1280x720 -s tools/capture_shots.gd
bash tools/verify.sh                                  # FX_LAB_VERIFY_OK
```

### 7.3 Smoke 覆盖

- 12 Blender 鱼实例 + 12 程序化鱼 + 3 MultiMesh + 8 涟漪槽 + 7 slider + 相机。
- 12/12 Blender 鱼 AnimationPlayer 正在播放；飘带 AnimationPlayer 正在播放。
- 源切换（koi/ribbon/spawner/可见性）；刀光计数/激活/过期；法阵激活/过期；拖尾采样 >2。
- 溶解 clamp；拖尾长度下发；UV/透明度下发到 shader；粒子 0 停止/恢复；相机 4 预设 + wrap；重置后 UI slider 同步。

## 8. 已知问题 / 环境注记

1. **GL Compatibility 灯光失效**：本机 Directional/Omni 对标准材质无像素差异；所有可见物体 unshaded。若换 Forward Mobile/Forward+ 可另测真实灯光与 Glow。
2. **没有真实 Bloom/SSAO/体积雾**：用加色 Sprite/粒子假光晕；不要把加色亮斑当 HDR Bloom。
3. **动画名为 `Animation`、默认不循环**：已按 `get_animation_list()[0]` + `LOOP_LINEAR` 处理。
4. **鱼在水面之上**：为在不透明水面下可见，鱼 y=0.025–0.115；不是真实“水下折射”。
5. **飘带可见性依赖挂点**：挂在剑柄护手并旋转 1.35 rad；若改骨骼/动作需要重新确认它在角色轮廓外。
6. **UI 字体**：SystemFont（PingFang 等）运行时回退；缺字体环境会变默认字体。
7. **Movie Maker**：录制时本机剩余 5.08 GiB，触发低磁盘 WARNING；输出 AVI 带 PCM 静音轨，MP4 转码使用 `-an`。
8. **GIF 体积**：880px/160 色为 12MB，最终 800px/10fps/128 色 7.7MB；GIF 帧时间 100ms。
9. **未独立 QA/美术复评**：本任务为 game-engineer 自测；外放前需另派 QA/AD。

## 9. 复用/技术来源

- `game-tech/GT-S01`：Blender 3.4.1 glTF 导出参数、`export_nla_strips=False`、`frame_start=0`、形态键/apply 注意。
- `game-tech/GT-R11`：UV/极坐标组织、拖尾与时间衰减的 VFX 分层（未复制雷达代码）。
- `game-tech/GT-R12`：3D 拖尾落层决策；本项目为 3D-first 场景，采用运行时相机朝向 ribbon（R2 思路）而不是 3渲2 RT。
- `blender-godot-pipeline-test/docs/asset-pipeline/blender-godot-zero-cost.md`：apply transforms/Y-up/导入断言/本机 GL 灯光失效。
- `blender-hb7`：Blender 3.4.1 EEVEE Legacy 在 Intel 可用、4.2 EEVEE Next 崩溃。
- 新增可沉淀点（建议后续抽到 `game-tech`）：**Blender→Godot 特效资产的 8 条导出/导入契约**（动画名/循环/局部轴/顶点色线性/坐标轴/朝向/飘带挂点/程序化轴向一致），以及 746 tris 3 骨鱼 vs 546 tris MultiMesh 的 12 vs 3 dc 对照数据。
