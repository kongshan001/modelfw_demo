# TECH · Astra VFX Lab（星蚀 VFX Lab）

> 任务：`T-20261215-001` · 来源视频：B 站 `BV17kyPzKETN`（`用GPT6.3Astra在Godot里做特效`，UP 写点bug）
> 引擎：Godot **4.6 stable** · **GL Compatibility** · 1280×720 逻辑 · 无第三方运行时依赖
> 资产：**全部原创程序化**（GLSL shader + 程序化网格 + MultiMesh 粒子 + 代码 UI）；`asset_ids = []`
> 复用：**GT-R11**、**GT-R17**、`godot-blender-fx-lab`、`godot-magic-vfx`、`godot-radar-scan-afterglow` 的工具/组织经验（详见 §2）

## 1. 范围与 IP 边界

| 项 | 内容 |
| --- | --- |
| 本任务 | 把参考视频里演示的 17 个 Godot 特效条目（16 类 + 金砂 ABC 三版）复刻为可交互 VFX Lab：列表触发、自动演示、循环预览、全屏演示、8 参数实时调节、17 条独立池化 rig |
| 只借鉴抽象 | 参考视频的「特效构成/时序/配色/分层」与「俯视 RPG 镜头 + 深色棋盘格」的视觉语言；**未复制**视频画面/音频/模型/贴图/UI 版式/文案/B 站标识 |
| 未使用 | 参考视频帧（仅本地 `/tmp/astra_vfx_ref/`）、外部模型/贴图/字体文件、付费插件、CDN、第三方运行时库 |
| 引擎例外 | 无（任务指定 Godot 4.6 + GL Compatibility） |
| 平台 | Intel Mac / Intel HD Graphics 6000 / OpenGL 4.1 Compatibility；换机需复测 |

## 2. 复用与本任务新增

| 类别 | 内容 |
| --- | --- |
| `tech_refs` | **GT-R11**（雷达扫描/余辉）：极坐标/角度窗口式过程化贴地纹、加色 VFX 的 GL fallback、smoke/probe/screenshot 工具组织；**GT-R17**（GL 十层光照 fallback）：GL Compatibility 下不用真实灯光/后处理、以 unshaded + 叠加表达强弱 |
| 项目参考（仅方法，未复制代码/素材） | `godot-magic-vfx/docs/TECH.md`：GL Compatibility 无 Glow/Bloom → 多层 additive 假泛光；**运行时创建/重启 GPUParticles3D 会在 Intel GL 上卡顿** → 本项目完全不用 GPUParticles3D；`godot-blender-fx-lab/docs/TECH.md`：启动时池化 rig、1280×720 截图/probe（vsync off、warm frames、P95）、`--write-movie` + ffmpeg MP4/GIF 管线；`godot-radar-scan-afterglow/tools/*`：SceneTree runner / `*_OK checks=N failures=0` 冒烟口径 |
| active skills（gamedev-router 选 3） | `godot-shaders`、`godot-gdscript`、`godot-gdscript-headless-testing` |
| 真新做（原创） | 14 个 `.gdshader`（地面网格、9 种地面法阵、光柱 5 模式、光球/sprite 5 模式、熔岩球、漩涡池、弧月火刃、流星、金砂/火焰漏斗、气泡盾、9 形状×6 运动粒子、角色表面+熔火混合、烟、暗角）；程序化网格/材质工厂；17 个效果 rig；原创低模法师/战士；中文 UI 与 8 参数台；GPU 粒子 MultiMesh 方案；确定性时间线（u_time 驱动）；smoke/probe/screenshot/compile/demo 工具与文档 |

## 3. 文件职责

| 文件 | 职责 |
| --- | --- |
| `scripts/main.gd` | 主控：相机/地面/角色/叠加层、参数模型、自动演示/循环预览计时、震屏/闪屏、输入、对外 API（`select_effect / trigger_current / stop_current / set_param / set_fullscreen / capture_pose / snapshot_state`） |
| `scripts/fx_catalog.gd` | 17 条数据表（id/名称/家族/描述/时长/是否显示地面/accent/峰值进度/基础震屏）+ 8 参数定义与 clamp |
| `scripts/fx_rig.gd` | `FxRig`（`class_name`）：池化 rig 基类；`mats/color_binds/size_nodes/pf_sizes/data/on_update`；`trigger/stop/advance/_apply`；公共 uniform 下发 + HSV 色调偏移 |
| `scripts/fx_stage.gd` | 阶段容器：启动时构建 17 个 rig（`_build_*`）与各自的 `_upd_*` 错峰回调 |
| `scripts/fx_mesh_lib.gd` | 程序化网格/材质工厂：`billboard / flat / cylinder / sphere / torus / particle_field` + 全部 shader `preload` |
| `scripts/character.gd` | `AstraCharacter`：原创低模法师/战士（基本体拼装）、待机呼吸、`set_fire/set_flash` 熔火/闪白状态 |
| `scripts/fx_ui.gd` | 中文 UI（CanvasLayer）：左列 17 条列表 + 描述/元信息/按键提示；右列 8 滑杆 + 8 按钮 + 状态/性能行；顶部 pill；`SystemFont` 回退（PingFang 等，不打包字体） |
| `scripts/demo_showreel.gd` + `scenes/demo.tscn` | 13 s 确定性 showreel（17 × 23 帧 @30fps，Movie Maker 用） |
| `shaders/*.gdshader` | 见 §5 |
| `tools/smoke_astra_vfx.gd` | headless 冒烟：298 checks |
| `tools/probe_astra_vfx.gd` | 真实 GPU 性能探针：逐特效 + autoplay，写 `docs/perf.json` |
| `tools/screenshot_astra_vfx.gd` | 真实 GPU 21 张 1280×720 截图（采集模式 = `capture_pose` 固定时间步） |
| `tools/compile_shaders.gd` | 强制编译全部 `.gdshader`（headless 仍跑 Godot shader 编译器） |
| `tools/build_media.sh` / `tools/verify.sh` | Movie Maker → MP4/GIF；一键验收 |
| `docs/` | 参考拆解 / 复刻来源与效果对照 / TECH / 迭代记录 / perf.json / shots / MP4 / GIF / `video/*.avi`（本地，gitignore） |

## 4. 世界、相机与角色

- 相机：`Camera3D` fov 42，位置 `(0, 10.4, 8.8)` → 看向 `(0, 0.42, -0.2)`（约 50° 俯角）；无灯光（全 unshaded）；清屏色 `#080a0e`；1 层暗角 shader（`vignette.gdshader`）+ 1 层闪屏 ColorRect。
- 地面：`PlaneMesh 90×90` + `grid_floor.gdshader`：程序化棋盘格（1.5 m 格）+ 细格线 + 中心光池 + 距离渐隐到背景色；`u_bright=1.35` 用于五盾段（灰格更亮），其余 `1.0`。`catalog.floor=false` 的对照类特效会隐藏地面（黑底，贴近视频）。
- 角色：`AstraCharacter.create("mage"|"warrior")` 全基本体拼装（法师 ~17 件：袍/头/尖帽/围巾/手臂/法杖/水晶；战士 ~20 件：头盔/胸甲/肩甲/腿/靴/剑）。`char_surface.gdshader`：unshaded 假顶光（NORMAL.y）+ 边缘光 + `u_fire` 熔火 FBM 混合 + `u_flash` 闪白。`熔火燃身 / 裂地火浪` 用战士并隐藏法师；其余用法师；`五盾` 用主题法师 + rig 内 4 个 clone 横排。
- 地面法阵 y 偏移分层：0.035–0.05（避免共面 z-fight，additive + `depth_draw_never`）。

## 5. Shader 清单与要点（14 个，全原创）

| 文件 | 类型/渲染模式 | 用法与要点 |
| --- | --- | --- |
| `grid_floor.gdshader` | spatial · unshaded · mix | 世界坐标棋盘格 + 格线 + 近中心亮池 + 距离渐隐 |
| `ground_rune.gdshader` | spatial · additive | 贴地 quad（UV 0..1 极坐标），`u_style` 0–8：0 蜂窝环、1 柔环、2 雷裂纹、3 红尖刺环、4 冲击环（随时间扩散）、5 金色辐轮盘、6 焦土斑、7 冰符文环、8 余烬爆环；`u_t` 控制出现/淡出，`u_seed` 打散 |
| `pillar.gdshader` | spatial · additive · CylinderMesh | `u_mode`：0 蜂窝光壁（hex grid + 条纹 + 底亮顶淡）、1 激光（facing^3 亮芯 + 流动带）、2 绯红柱（条纹 + 半透明柱体）、3 白热芯、4 噪声光柱；`u_local_t` 错峰；`v_h` 由顶点局部 y / `u_height` 得出 |
| `orb_glow.gdshader` | spatial · additive · billboard quad | `u_mode`：0 柔光、1 漩涡球（螺旋 + 暗眼）、2 环涡（亮环 + 旋带 + 透空核心）、3 星芒（4+4 尖刺）、4 柔晕；billboard 用 `MODELVIEW_MATRIX = VIEW * mat4(INV_VIEW[0..2], pos)` + 缩放矩阵 |
| `lava_dome.gdshader` | spatial · unshaded · opaque · SphereMesh | 物体空间 2D FBM（避免 UV 接缝/极点捏合）；mode 0 熔岩（暗壳→橙→亮脉 + 边缘光）、mode 1 暗核（暗壳 + 亮裂纹） |
| `swirl.gdshader` | spatial · additive · 贴地 quad | mode 0 水涡（螺旋 + 气泡网格 + 白环）、1 酸池（同心旋纹 + 暗洞）、2 紫池；`u_t` 生长/淡出 |
| `crescent.gdshader` | spatial · additive · billboard quad | 月牙带（r0=0.44，环心 (0,0.42)）+ 噪声焰舌（spike 调制）+ 白热内带 + 柔晕；`u_rot` 旋转形状；**所有 smoothstep 上升边**（见 §8 坑 3） |
| `meteor.gdshader` | spatial · additive · billboard quad | 头部亮核 + 尾部噪声条（长度受 `u_trail`）+ 可选锯齿电弧（`u_lightning`）；宽高用节点非均匀缩放（0.8×2.8） |
| `vortex.gdshader` | spatial · additive · billboard quad | mode 0 金砂漏斗（多条旋带 + 噪声 + 底亮核）、1 火焰舌（失真 + 闪烁）、2 淡雾漏斗；`u_local_t` 错峰 |
| `shield.gdshader` | spatial · additive · SphereMesh/TorusMesh | 菲涅尔缘（facing 的 2.6 次方）+ 旋带 + 旋纹 + 星点 + 可选电弧；透明中心（只在边缘/条带显色）；也用于雷蚀的 3 个 Torus |
| `particles.gdshader` | spatial · additive · **MultiMesh** | 1 个 QuadMesh + `use_custom_data` + `use_colors`，**1 draw call 一场**；`INSTANCE_CUSTOM` = (角度, 半径, 速度, 相位)；`u_shape` 0–8（点/星/条/羽/雪花/^/箭/晶片/碎石），`u_motion` 0–5（径向爆/上喷/降雨/旋升/抛射/浮尘），`u_oneshot` 切 `u_t` 一次性或 `u_time` 循环；`POSITION` 直接写裁剪空间 billboard；`u_amount` 按 INSTANCE_ID 阈值裁剪实例（分配 2× 默认数量） |
| `char_surface.gdshader` | spatial · unshaded · opaque | 假顶光 + 边缘 + `u_fire`（物体空间 FBM 熔岩）+ `u_flash` |
| `smoke.gdshader` | spatial · unshaded · **blend_mix** · billboard | 暗烟团（FBM alpha）；`u_fire` 把低密度边缘染成橙红（焚震） |
| `vignette.gdshader` | canvas_item | 屏幕暗角（UI 之下、3D 之上，layer 1） |

## 6. 池化 rig 与统一参数

- **启动时一次性构建**全部 17 个 rig（`visible=false`），触发只做 `elapsed=0; active=true; visible=true; _apply()`；不运行时创建/销毁节点，避免 GL 管线重建卡顿。
- `FxRig._apply()` 每帧/每次 `advance` 统一下发：`u_t`（0..1 进度）、`u_time`（elapsed 秒，**不用 shader 内置 `TIME`**，所以截图/录像/冒烟完全确定性）、`u_intensity`、`u_amount`（= amount×0.5，因粒子分配 2× 预算）、`u_trail`、`u_speed`；`color_binds` 负责按 `hue` 做 HSV 偏移（`hue=0.5` 原色，±0.5 转 180°）；`size_nodes` 与 `pf_sizes` 分别缩放节点与粒子场基础尺寸（粒子基础 `u_size` 不再被全局覆盖）。
- 每条 rig 的 `on_update(prog,size,trail,amount)` 负责：错峰（`u_local_t = clamp((p - i*step)/span, 0, 1)`）、节点位移/缩放（陨落、弹出、烟团外扩、环柱旋转）、把 `u_t` 覆写到 `ground_rune/orb_glow/smoke` 等材质上（因为它们的 `u_t` 是出现/淡出包络）。
- 参数 clamp 表（`fx_catalog.gd`）：`intensity 0.3–2.0(1.0)`、`speed 0.3–2.0(1.0)`、`life 0.5–2.0(1.0)`、`amount 0.2–2.0(1.0)`、`size 0.5–2.0(1.0)`、`hue 0–1(0.5)`、`trail 0–1(0.5)`、`shake 0–1(0.5)`。
- `speed` 同时加快 `elapsed` 与 shader 内 `u_time` 流动；`life` 缩放 `base_dur`；两者在 `advance()` 中实时生效。
- 自动演示：默认开，单条播完停 0.55 s 切下一条（17 条循环）；循环预览：播完 0.45 s 重放当前；`Esc` 停止并关自动；`F` 全屏 = 隐藏全部 UI；`capture_pose(idx, progress)` 供截图/录像按固定 1/60 步长摆到任意进度。
- 震屏：`_trauma`（触发加 `catalog.shake×0.75`，1.9/s 衰减）→ 相机按 `trauma²×0.42×(1.9×shake 参数)` 做双正弦平移；闪屏：`_flash` 2.8/s 衰减到叠加 ColorRect alpha×0.5（`burn_quake/red_pillars/fire_domes` 0.45，其余 0.10）。

## 7. 参数台与 UI

- 1280×720 两栏：左 326 px（标题、17 条列表 25 px/行、当前名称/描述/家族/时长/地面、3 行按键提示）；右 256 px（8 滑杆 45 px/行 + 8 按钮 + 状态/FPS/DC/粒子场）；顶部 pill「03 / 17 · 虚蚀·六门贯光」；全部 `Button.focus_mode=NONE` 避免空格双触发。
- 滑块 `value_changed` → `main.set_param(key, value)`（clamp 后同步回滑块 `set_value_no_signal`）；按钮/热键全部走同一组 `main` 方法。
- 截图文案：`capture_mode=true` 时性能行显示 `STILL · DC n · 粒子场 m`；录像时 `REC · …`（不伪造 FPS）。
- 字体：`SystemFont`（PingFang SC / Hiragino Sans GB / Heiti SC / Microsoft YaHei / Noto Sans CJK SC…）+ `allow_system_fallback`；不打包字体文件。

## 8. GL Compatibility 限制与踩坑（可复用）

1. **加色过曝**：初始各 shader 的 `ALBEDO*1.5–1.9` + 叠层 → 全屏发白；统一降到 1.15–1.45 并把主色调深（金 `(1,.72,.24)`、红 `(1,.10,.08)`、紫 `(.58,.28,1)`），形状才读得出来。
2. **不要运行时建 GPUParticles3D**：沿用 `godot-magic-vfx` 的结论（Intel GL 上运行时创建/重启会 0.3–2 s 停顿）；本项目粒子一律 **MultiMesh + 自写 vertex/fragment**，启动时填好 custom data/color，1 场 1 draw call，仅改 uniform。
3. **smoothstep 边界顺序**：`smoothstep(e0,e1,x)` 要求 `e0<e1`。`crescent` 里 `hot` 的第二项写成 `smoothstep(r0+tongue*0.55, r0+0.15, r)`，当 `tongue<0.27` 时两边顺序翻转 → 半张 quad 变成「大块灰色矩形」。修复：全部改上升边显式式（`1.0 - smoothstep(lo, hi, x)`，动态边用 `max()`）。
4. **`pow(x, y)` 负底数未定义**：`exp(-pow(ang/1.1, 2.0))` 在 ang<0 时可能产生 NaN/异常 → 用 `x*x`。
5. **全局参数覆盖 per-field uniform**：`FxRig._apply` 一开始对所有材质写 `u_size=size`，把各粒子场自己的 `u_size` 覆盖成 1.0（粒子变成 1 m 大白块）。修复：`pf_sizes` 登记基础尺寸，乘全局 `size` 后再写。
6. **GDScript 4.6**：`var x := stage.current_rig()` 等对 Variant 的 `:=` 会 Parse Error（要显式类型）；不支持列表推导；`Dictionary` 没有 `setdefault`。
7. **无 Bloom/Glow/SSAO**：全靠 additive 叠层 + `orb_glow` 星芒/光晕表达。
8. **录屏**：`--write-movie --fixed-fps 30 scenes/demo.tscn` 输出 38 MiB AVI（`docs/video/`，`.gitignore`）；MP4/GIF 由 ffmpeg 转码。Movie Maker 不跑 `_process` 的自动逻辑（demo 脚本置 `capture_mode=true` 手动 `advance(1/30)`）。

## 9. 性能与验收

### 9.1 实测（`docs/perf.json` 为权威；Intel HD Graphics 6000 / 1280×720 / vsync off / Engine.max_fps=0）

| 项 | 数值（`docs/perf.json`，loadavg 9.03） | 前一次 probe（loadavg 8.1） |
| --- | --- | --- |
| 逐特效平均 FPS | **73.4 – 164.9**（最低 star_quake 73.4） | 100.9 – 176.2 |
| 最差 P95 | **29.13 ms**（fire_domes） | 18.52 ms（void_beams） |
| 逐特效 draw calls | 133 – 201（含 UI；五盾 201 最高） | 135 – 201 |
| 整体 autoplay（240 帧循环 17 条） | **118.4 fps**，P95 **12.14 ms**，DC 158 | 103.0 fps / P95 17.14 ms |
| 单帧最差 | star_quake min 23.6 fps、fire_domes 21.6 fps（切换/首帧瞬时尖峰） | void_beams 18.4、five_shields 19.8 |
| 预热/采样 | 每条 15 warm + 75 measured 帧；overall 20 warm + 240 帧 | 同左 |

> 两次 probe 均在其它 worker 并行（loadavg 7–9）时测得，数值随系统负载波动；两次都满足「均值 ≥30 fps 且 P95 ≤33.35 ms」。

### 9.2 验收命令

```bash
godot --headless --path godot-astra-vfx --editor --quit            # 首次导入，0 ERROR
godot --headless --path godot-astra-vfx -s tools/compile_shaders.gd # 14/14 shader 编译
godot --headless --path godot-astra-vfx -s tools/smoke_astra_vfx.gd # ASTRA_VFX_SMOKE_OK checks=298 failures=0
godot --headless --path godot-astra-vfx --quit-after 600            # 0 ERROR
godot --path godot-astra-vfx --resolution 1280x720 --quit-after 600 # 真实 GPU autoplay，0 ERROR
godot --path godot-astra-vfx --resolution 1280x720 -s tools/probe_astra_vfx.gd      # ASTRA_VFX_PROBE_OK
godot --path godot-astra-vfx --resolution 1280x720 -s tools/screenshot_astra_vfx.gd # 21 张 1280×720
bash godot-astra-vfx/tools/build_media.sh                           # 13s MP4 + GIF
bash godot-astra-vfx/tools/verify.sh                                # ASTRA_VFX_VERIFY_OK
```

### 9.3 Smoke 覆盖（298 checks）

17 rig 的 id/材质/回调接线；每条特效：select → active → 仅 1 rig active → 地面开关 → 角色切换 → 进度 ≈0.45 → 到期自动失效并隐藏；8 参数 min/max clamp + 滑块同步 + 重置；未知 key 忽略；intensity/hue 材质传播；size 缩放节点与粒子场；amount 阈值；speed 2× 进度约 2×；life 2× 时长；stop；全屏显隐；prev/next 环绕；auto demo 自动切下一条；loop preview 重放同一特效；熔火 u_fire>0.5；焚震 u_flash>0.1 与 trauma 衰减；五盾 4 clone + floor 亮度。

## 10. 已知风险 / 未完成

- **自测交付**：本任务为 game-engineer 自测（smoke/probe/截图目检）；未做独立 QA 与美术复评。
- **保真度是近似**：见 `复刻来源与效果对照.md` 逐条差异；最大差距在人物造型（原创低模 vs 视频授权模型）、弧焰/金砂/星核的细节复杂度、无 Bloom。
- **高参数组合**：`intensity≥1.5 且 size≥1.5` 时加色叠层会偏白过曝（已在截图 18 展示，属预期演示而非故障）。
- **单帧尖峰**：切换/首帧 min fps 18–20（P95 与均值远高于 30 线）；若 QA 要求 1% low 也 ≥30 需再优化首帧（预编译/预热）。
- **字体依赖系统**：非 macOS 无 CJK 系统字体时中文可能 tofu（不打包字体）。
- **音频**：参考视频音频未分析未复刻。
- **未演示变体**：视频菜单列出但没演示的 `三相·绯红脉冲/霜垂冰封/ABC 版` 等未实现。
- **Movie Maker 磁盘**：录制时本机剩余 3.38 GiB，Godot 给出低磁盘 WARNING（未失败）；AVI 不入库。
