# TECH — 四季山谷 · 昼夜与春夏秋冬（Godot 4.6 / GL Compatibility）

> 任务：**T-20261214-003**（Game Engineer）· 2026-12-14/15
> 引擎：**Godot 4.6 stable** · **GL Compatibility** · 1280×720 · 无第三方运行时依赖
> 相关：[README](../README.md) · [迭代记录](迭代记录.md) · [复刻来源与效果对照](复刻来源与效果对照.md) · [perf.json](perf.json) · [CREDITS](../CREDITS.md)

## 1. 交付摘要

可交互 3D 场景 vertical slice：原创山谷（溪流/池塘 + 木桥 + 2 座石灯 + 18 树 / 10 灌木 / 24 岩石 / 7 远山 / 1700 草 / 80 花）；第三人称角色（WASD/Shift/鼠标环绕/缩放/J 斩击/K 起舞）；连续昼夜 180 s/轮 + 手动时段（黎明/正午/黄昏/夜晚）；四季平滑过渡（春/夏/秋/冬）；晴/雨/雪/风天气（雨丝+涟漪+夏季闪电、雪花+积雪+结冰、风摆+落叶/花瓣）；中文面板；11 步 14.0 s 自动巡演。

公开回退角色为 **CC0 KayKit Rogue**（`assets/shared/kaykit-rogue/Rogue.glb`，经 `game-assets` 导入）。用户指定的私有鬼灭 P2 角色**恢复失败**（Tripo 云端文件 2026-12-09 过期已删，/tmp 已清空；未花 credits 重新生成），私有接入路径已实现并通过单测，但仓库/公开媒体中**无任何该 IP 内容**（见 §12）。

## 2. 复用 / 新做（tech_refs / asset_ids）

| 类别 | 内容 |
| --- | --- |
| `tech_refs` | **GT-R17**（Godot GL 十层光照 fallback：unshaded 自算光照、顶点 AO + 接触贴片、投影条带、天空 shader、ACES/glow、`hint_screen_texture` 调色）；**GT-T01**（任务→README 媒体→验收门禁）；参考 **GT-R08**（昼夜色温/影长思路） |
| `asset_ids` | **kaykit-rogue**（CC0-1.0，`python3 game-assets/tools/import_asset.py import --id kaykit-rogue --target godot-four-seasons`；2 files，sha256 校验通过） |
| 复用结构 | `godot-lighting-layers`（T-20261205-001）的 SurfaceTool 合并低模、投影条带（8 段贴地）、接触 AO、10 层参数体系与 shader 骨架；**在本项目重写并扩展**（未改原项目文件） |
| 真新做 | 场景布局与高度/河道/池塘函数；季节/天气/闪电/积雪/结冰/落叶/花瓣/雨涟漪；`season_sim.gd` 纯逻辑；`character_rig.gd` 三级角色装载 + AABB 归一化 + 自算光照角色 shader；中文 UI；自动巡演；smoke（374 项）/ perf / 截图 / 媒体工具；全部文档 |
| 未使用 | 无外部贴图/模型（除 KayKit Rogue）/音频/字体文件/CDN/addons；未使用任何参考游戏素材 |

## 3. 架构与文件

```text
godot-four-seasons/
├── project.godot            # Godot 4.6, gl_compatibility, 1280×720, 60 fps, vsync off
├── scenes/main.tscn         # 单根 Node3D + scripts/main.gd（全部运行时构建）
├── scripts/
│   ├── season_sim.gd        # 纯逻辑 RefCounted：时间/时段过渡/季节权重/天气权重/昼夜曲线/闪电/visuals
│   ├── world.gd             # 程序化场景 + 粒子 + 投影条带 + 接触 AO + apply_visuals（慢/快 uniform 缓存）
│   ├── character_rig.gd     # 私有 GLB → KayKit CC0 → 程序化 三级装载；AABB 归一化；动画映射；角色自算光照
│   └── main.gd              # 环境/引擎灯/相机/输入/移动/UI/巡演/debug 钩子/get_state
├── shaders/ (11)
│   ├── lit_lowpoly.gdshader # 世界 unshaded 自算光照 + 季节染色(UV2.x) + 积雪(n.y,UV2.y) + AO(COLOR.a) + 雾 + 闪电
│   ├── leaves.gdshader      # 四季色板 + 春花 + 冬季 discard 落叶 + 风摆 + 积雪
│   ├── grass.gdshader       # MultiMesh 实例色 → 季节目标色 + 风摆 + 积雪
│   ├── water.gdshader       # 正弦波 + 菲涅尔 + 高光 + 岸浅色 + 雨点涟漪 + 冬季结冰
│   ├── sky.gdshader         # 昼夜渐变 + 太阳盘 + 月亮盘 + 星空 + 闪电 flash
│   ├── character_lit.gdshader # 角色贴图 + 自算主光/补光/天光/轮廓/闪电/雾（不依赖 GL 引擎灯）
│   ├── shadow_strip.gdshader, decal.gdshader, lantern_glass.gdshader, halo.gdshader, post_grade.gdshader
├── assets/shared/kaykit-rogue/  # CC0 回退角色（import_asset.py 导入）
├── tools/ smoke_four_seasons.gd / perf_four_seasons.gd / screenshot_four_seasons.gd / build_media.sh
├── shots/ (12 PNG 1280×720) · media/ (MP4 13.5 s, GIF 6.4 s) · docs/ (TECH/迭代记录/对照/perf.json)
```

- **逻辑/视图分离**：`season_sim.gd` 不依赖 Node；主场景、截图工具与 smoke 共用同一 `compute_visuals()`；无随机，可确定性复现。
- **慢/快 uniform 缓存**：世界与角色材质把光照/季节/天气色按 `(hour, season_weights, weather_weights)` 签名缓存，仅变化时重发；每帧只更新时间相位与闪电。暂停态 CPU set_shader_parameter 从 ~350 次/帧降到 ~5 次/帧。
- **固定种子**：`world.gd` `SEED = 20261214`；几何/草/花分布确定。

## 4. GL Compatibility 实测结论与 fallback

本机：**Intel HD Graphics 6000 / OpenGL 4.1 INTEL-18.8.16 / gl_compatibility**。沿用 GT-R17：

- `DirectionalLight3D / OmniLight3D` 对世界 unshaded 材质无效；对 KayKit 的 `StandardMaterial3D` 实测**开阴影时角色被自阴影成纯黑剪影**（探针：shadow on 中心像素 `(0,0,0)`；shadow off 仅微弱）；`Environment` ambient 设为 `COLOR` 时角色才正常上色 → 判定不可依赖。
- **解决**：所有角色 GLB 的材质在加载时覆盖为 `character_lit.gdshader`（unshaded，读原 albedo 贴图/颜色，自算主光/补光/天光/轮廓/闪电/雾），与世界同参数，并关闭 `cast_shadow`；不再受引擎灯/阴影影响。程序化回退角色本身为 unshaded 材质。
- 世界材质全部 unshaded 自算；`Environment.ambient_light_source = DISABLED`；ACES 色调映射 + glow + `post_grade.gdshader`（CanvasLayer 1，`hint_screen_texture`）。
- 规范 `DirectionalLight3D`（Sun + CoolFill）与 2 个 `OmniLight3D` 仍按 GT-R17 保留参数并随主光更新（换机复测入口），本机视觉不依赖。
- **影子**：无真实遮挡。59 个投影物（18 树 / 10 灌木 / 24 岩石 / 2 石灯 / 5 桥体）各 8 段贴地条带（`shadow_strip.gdshader`，按 `height_at` 贴合地形/水面 0.055）；随主光方向滑移，方向变化 >0.06 且冷却 ≥0.5 s 才重建；角色影单独 quad 每帧更新（桥上贴桥面 0.72），阴雨/雪/月光按强度衰减。
- **AO**：地形顶点烘焙 AO（58 个遮蔽体，`COLOR.a` 0.28–1.0）+ 58 个接触暗斑 MultiMesh（`decal.gdshader`）。

## 5. 昼夜系统（`season_sim.gd`）

- 连续循环：`DAY_SECONDS = 180`（24 h / 180 s = 0.1333 h/s）；`hour ∈ [0,24)`，`auto_cycle` 默认开。
- 手动时段：`set_tod_preset(key)` 暂停自动昼夜并按最短弧 1.2 s smoothstep 过渡到 `dawn 6.2 / noon 12.0 / dusk 17.8 / night 22.5`；`P` 重新开启自动循环。
- 关键帧小时：`[0, 6.2, 12.0, 17.8, 20.4, 24.0]`（20.4–24 平台=全夜，保证 22.5 为完整夜晚）。所有颜色/标量在相邻关键帧间 smoothstep 插值。

| 量 | 夜(0/20.4/24) | 黎明 6.2 | 正午 12 | 黄昏 17.8 |
| --- | --- | --- | --- | --- |
| 天顶 / 地平线 | `#0d1836` / `#22355c` | `#40548a` / `#f2a468` | `#3f7fd0` / `#bfe0ee` | `#4a3f72` / `#ff9a5a` |
| 主光色 `key_color` | `#9db8e8`（月光） | `#ffb070` | `#fff4dd` | `#ff9c58` |
| 主光能量 | 0.75 | 0.95 | 1.45 | 0.95 |
| 天光 sky/ground/energy | `#4f6aa0`/`#28324a`/0.46 | `#909fc6`/`#6b5a55`/0.44 | `#a9c8e0`/`#7a7468`/0.54 | `#9a8fc0`/`#6a4f4a`/0.40 |
| top / fill energy | 0.14 / 0.26 | 0.22 / 0.34 | 0.32 / 0.30 | 0.22 / 0.34 |
| 雾色 / 密度基准 | `#18243e` / 0.018 | `#d9a98e` / 0.022 | `#c3d6da` / 0.010 | `#d99a86` / 0.020 |
| 曝光 / 辉光 | 1.05 / 0.95 | 0.98 / 0.70 | 0.88 / 0.45 | 0.96 / 0.85 |
| 星 / 月辉 / 灯 / 萤火 | 1.0 | 0.12 / 0.10 / 0.55 / 0.25 | 0 / 0 / 0 / 0 | 0.20 / 0.15 / 0.75 / 0.55 |

- 轨迹：`sun_dir = (cos a, sin a, 0.32)`，`a=(hour-6)/24·2π`；`moon_dir = -sun_dir`。主光方向 `key_direction()`：白天取太阳并抬升最低高度 0.22，太阳低于 -0.15 时切到月亮（最低 0.35）。补光 `fill_dir = (-key.x, 0.55, -key.z)`。
- 夜间：天空 shader 星空（方向网格哈希 + 2π 闪烁）、月亮盘 `pow(dot,700)` + 光晕；石灯（2 座）灯芯 HDR 自发光 `0.12+2.7·lamp`、光晕球 `0.95·lamp`、OmniLight3D `6·lamp`；萤火虫 30 粒子（加法软点）。
- 阴云/雨雪对星、月、主光、影有衰减：`star/moon *= (1-cloud*0.85)`，`key_energy *= (1-cloud*0.45)`，`shadow *= (1-cloud*0.8)`。

## 6. 四季

- 权重向量 4 维，过渡 1.4 s（smoothstep）；任意时刻打断不跳变（从当前权重出发）。所有季节颜色由权重线性加权后送 shader。
- 色板（sRGB，`season_sim.gd` 常量）：

| 季节 | leaf_a / leaf_b / 花 | 叶保留 | 花量 | 地表乘色 | 草目标色 | 水浅/深 | 雾+ |
| --- | --- | ---: | ---: | --- | --- | --- | ---: |
| 春 | `#6fa63e` / `#a3c85c` / `#e58aa8` (blossom 0.14) | 1.0 | 1.00 | (1.02,1.10,0.86) | `#7fb04a` | `#5fb7a8` / `#1f6b7a` | 0.002 |
| 夏 | `#2a6334` / `#468a40` / `#e2b25a` (0.04) | 1.0 | 0.55 | (0.84,1.02,0.74) | `#3f7f37` | `#3f9a9a` / `#145268` | 0.0 |
| 秋 | `#b04a26` / `#cf8f34` / `#b83422` (0.05) | 1.0 | 0.18 | (1.24,0.96,0.58) | `#a98a3e` | `#5f8f9e` / `#1d4d66` | 0.007 |
| 冬 | `#8a806e` / `#a89e88` / `#cfc8b8` (0.0) | 0.06 | 0.0 | (0.92,0.94,0.98) | `#b6ae98` | `#8fb6c8` / `#3a6078` | 0.004 |

- 树叶 shader：`variant > 1 - leaf_retention` 才绘制 → 冬季只留 6%（枯枝），过渡期平滑掉叶；`variant > 1 - blossom` 用花色（春 14% 粉花）；朝上法线混入雪色（`snow_cover*0.85`）。
- 地表/岩石/木桥/石灯（lit shader）：`UV2.x` 草地权重乘 `ground_tint`；`smoothstep(0.25,0.80,n.y)*UV2.y*snow_cover` 积雪。地形按高度/坡度/噪声分水下、湿沙、土、三种草色并写 UV2 与烘焙 AO。
- 花：80 MultiMesh blob，`visible_instance_count = round(80 × flower_amount)`（春 80 / 夏 44 / 秋 ~14 / 冬 0）。
- 冬：`snow_cover = max(winter*0.55, snowfall)`，`ice = winter`；水面 shader 冰面混色 + 裂纹高光 + 波浪衰减 97%。

## 7. 天气

| 天气 | 权重 | 效果 |
| --- | --- | --- |
| 晴 clear | `w[0]` | 无降水粒子；雾基准；主光全额 |
| 雨 rain | `w[1]` | 雨丝 CPUParticles 640（竖向 billboard quad 0.03×0.68，速度 10–14，1.05 s 生命）；水面两层网格扩散涟漪（`rain` uniform）；雾 +0.010；云量 0.75；主光 ×(1-0.34)；夏+雨触发闪电 |
| 雪 snow | `w[2]` | 雪粒子 300（软圆片，慢落+漂移，6 s）；积雪 `snow_cover` 直接=1；雾 +0.014；云量 0.65；星/月 ×0.15–0.4 |
| 风 wind | `w[3]` | 草/树叶 shader 风摆幅度 ×(0.55+2.1·wind)；花瓣/落叶量增加；雾 +0.003；水面波幅 ×(0.75+0.6·wind) |

- 天气权重 1.0 s smoothstep 过渡；`clear/rain/snow/wind` 可独立任意季节切换；雨/雪时暂停花瓣/落叶粒子。
- **夏季雷暴闪电**（可选需求）：`lightning_at(t)` 确定性三连脉冲（周期 5.2 s，t∈[0.8,1.6]）：曝光 ×(1+0.22·flash)、glow +0.8·flash、主/补光能量 ×(1+0.8/0.6·flash)、天空 shader `flash*0.70`、世界 shader 加 `(0.70,0.80,1.0)*flash*0.14`。`flash = lightning_at(anim_clock) × season[夏] × weather[雨]`。

## 8. 角色装载（`character_rig.gd`）

三级优先级：
1. **外部私有模型**（仅 repo 外）：`--private-model=<path>` → 环境变量 `FOUR_SEASONS_PRIVATE_MODEL` → `~/Documents/private-assets/demon-slayer/*.glb`（优先名含 rigged/character/retarget/model）。外部文件用 `GLTFDocument.append_from_file` + `generate_scene` 运行时加载（含动画）。默认 yaw 修正 **-90°**（Tripo P2 正面朝 +X；本项目角色前向 +Z），可用 `--character-yaw=<deg>` 覆盖。动画按名称关键词匹配 `idle/walk/run/slash/dance`（对应 `idle_Armature/walk_Armature/run_Armature/slash_Armature/dance_01_Armature` 等）。
2. **CC0 回退**：`res://assets/shared/kaykit-rogue/Rogue.glb`（yaw 修正 0）。动画映射：`Idle / Walking_A / Running_A / 1H_Melee_Attack_Slice_Diagonal / Cheer`；idle/walk/run 设 `LOOP_LINEAR`。
3. **程序化回退**：代码生成的原创低模旅人（身体/头/草帽/围巾/双臂/双腿，1.72 m；程序化摆动 + slash/dance 姿态）；GLB 缺失/加载失败时仍可运行。

统一归一化（`normalize_plan` 纯函数）：遍历 MeshInstance3D 的 mesh AABB × 相对变换求并集 → `scale = 1.72 / aabb.size.y`；`offset = (-center.x, -aabb.position.y, -center.z)`；`model_scaled.scale = scale`，`model_instance.position = offset` → 身高 1.72 m、脚底 y=0、xz 居中；`model_pivot.rotation_degrees.y = yaw_fix`。
当前公开回退实测：`scale = 0.78646`，`height = 1.72`，`foot_y = 0`，`yaw_fix_deg = 0`，1 个 shader 材质（12 个 MeshInstance 共享同一贴图材质）。

- 移动：WASD/方向键相对相机方向，走 3.0 m/s、跑 5.6 m/s（Shift）；`is_walkable()` 阻止入水（`height_at < 0.06`）并允许桥面（`|z+4|≤0.95, |x|≤3.5`, y=0.72）；X/Z 轴滑步；`lerp_angle` 12/s 转向；y 跟随 `surface_y` 12/s。动作（slash/dance）期间锁定移动；`AnimationPlayer.animation_finished` / 计时兜底返回 locomotion。
- 相机：环绕 `yaw=-0.55, pitch=0.38, dist=6.6, fov=48`；`target = char + (0,1.15,0)` 7/s 跟随；鼠标左/右键拖动环绕（yaw ±，pitch 0.10–1.15），滚轮缩放 3–12 m；相机 y 不低于地形+0.55。
- 角色光照：`character_lit.gdshader` 统一参数（与 §5 同源），亮度系数 校准为 `ambient×0.78 + top×0.66 + sun×0.56×(0.15+0.85·N·L) + fill×0.50×半兰伯特 + rim 0.45`。

## 9. UI / 巡演

- 左侧 334×386 状态面板（约 13.9% 屏）+ 右上 232×104 统计面板（约 2.6% 屏）+ 底部 Toast：标题、当前 季节/时段+时钟/天气、4 时段按钮、4 季节按钮、4 天气按钮、自动昼夜(P)、自动巡演(O)、操作提示；右上 FPS/ms、dc/tris、`GL fallback · 自算光照/投影条带`、巡演进度。共 14 按钮；`H` 隐藏全部 UI。
- 自动巡演 `TOUR_STEPS` 11 步、合计 **14.0 s**（`transition_scale=0.45` 加快过渡，相机 0.10 rad/s 缓转，部分步骤角色移动/斩击/起舞）：

| # | 季节 | 时段 | 天气 | 时长 | 角色 |
| ---: | --- | --- | --- | ---: | --- |
| 1 | 春 | 正午 | 晴 | 1.35 | 前进 |
| 2 | 春 | 黎明 | 晴 | 1.15 | slash |
| 3 | 夏 | 正午 | 雨（雷电） | 1.55 | 跑 |
| 4 | 夏 | 黄昏 | 晴 | 1.10 | — |
| 5 | 秋 | 黄昏 | 风 | 1.45 | 前进 |
| 6 | 秋 | 正午 | 晴 | 0.95 | — |
| 7 | 冬 | 正午 | 雪 | 1.55 | dance |
| 8 | 冬 | 夜晚 | 雪 | 1.40 | — |
| 9 | 秋 | 夜晚 | 晴 | 1.05 | — |
| 10 | 春 | 黄昏 | 晴 | 1.05 | — |
| 11 | 春 | 昼夜流转 6.2→21.5 h | 晴 | 1.40 | — |

`--autoplay` 启动巡演并结束后 `quit(0)`，打印 `FOUR_SEASONS_AUTOPLAY_DONE frames=… steps=11 errors=0`。

## 10. 性能（真实 GPU，`docs/perf.json`）

口径：Intel HD Graphics 6000 / OpenGL 4.1 / gl_compatibility / **SubViewport 1280×720** / vsync off / `Engine.max_fps=0` / 预热 75 + 采样 300 帧 / UI 可见 / 固定状态（自动昼夜暂停，角色在出生点） / loadavg `10.07 8.07 7.69`。

| 状态 | 平均 FPS | 平均 | P50 | P95 | P99 | 最大 | dc | tris |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 春·正午·晴 | **80.8** | 12.37 ms | 12.31 | 14.91 | 18.62 | 27.69 | 74 | 35,531 |
| 夏·正午·雨 | **75.0** | 13.33 ms | 13.13 | 16.85 | 20.71 | 31.51 | 74 | 35,587 |
| 秋·黄昏·风 | **62.6** | 15.98 ms | 15.80 | 22.18 | 31.21 | 38.37 | 76 | 34,155 |
| 冬·夜晚·雪 | **59.7** | 16.74 ms | 16.20 | 23.84 | 31.59 | 42.73 | 75 | 34,197 |

- 全部 ≥30 FPS 且 P95 ≤33.3 ms（`PERF_FOUR_SEASONS_OK`）。共享机负载高时曾出现 OS 抢占尖峰（P95 >100 ms，p50 仍 ~17 ms），重测后通过；原始失败输出记录在迭代记录 §6。
- 优化：①慢/快 uniform 缓存（§3）；②角色材质改用 unshaded shader 并关 cast_shadow，draw call 122→74、tris 61k→35.5k（引擎阴影 pass 不再绘制 12 个角色网格）；③粒子量从 780/380/96/110/34 降到 640/300/72/84/30。
- 已知噪声：SubViewport 与共享主机；截图工具里的 FPS 是 `--fixed-fps` 写盘时读数，不是性能结论。

## 11. 验收（实际执行）

| # | 项 | 结果 |
| ---: | --- | --- |
| A1 | 原创 3D 场景（山谷/池塘/溪流/木桥/石灯/树/岩/花草/远山）+ 第三人称/环绕相机 + WASD/Shift/鼠标/J/K | 完成；见 `shots/`、截图 11 为斩击姿态 |
| A2 | 角色三级装载 + AABB 1.72m/脚底 0/yaw 校正/5 动作 | 公开回退 KayKit：1.72 m、foot 0、5 clip 全部映射；私有路径单测通过；程序化回退可运行 |
| A3 | 昼夜连续循环 + 手动 4 时段 + 日月/天空/环境/雾/曝光/星空/月亮/灯火/萤火/影子 | 完成；6 关键帧；180 s/轮；投影条带 59 项 + 角色影 |
| A4 | 四季平滑过渡 + 树/地表/水面/雾变化 | 完成；权重 1.4 s；冬季枯枝 discard、积雪、结冰 |
| A5 | 天气 晴/雨/雪/风 + 雨丝/涟漪/雪花/积雪/风摆/落叶/花瓣/夏季闪电 | 完成；闪电确定性脉冲 |
| A6 | 中文 UI（当前时段/季节/天气，按钮/快捷键）+ 自动巡演 | 完成；14 按钮；11 步 14.0 s |
| A7 | 首次导入 0 ERROR；headless 600 帧 0 ERROR；smoke ≥60 且末行 OK | 导入 0 ERROR；600 帧 0 ERROR/WARNING；**374 checks / 0 failures** `FOUR_SEASONS_SMOKE_OK` |
| A8 | 真实 GPU autoplay 全程 0 ERROR | `FOUR_SEASONS_AUTOPLAY_DONE frames=650 steps=11 errors=0`（实时）/ Movie Maker `frames=424`（14.4 s） |
| A9 | 1280×720 公开截图 ≥8 + 10–15 s MP4 + GIF + perf.json | **12 张**公开截图；MP4 13.5 s / 7.9 MB；GIF 6.36 s / 5.5 MB；4 状态 perf 通过 |
| A10 | 私有角色版 ≥6 张（仅飞书不入库） | **阻塞**：模型不可恢复（§12），无私有截图；未伪造，未以公开角色冒充 |
| A11 | 文档：README 效果展示 / TECH / 迭代记录 / CREDITS / 来源对照 | 完成；README 链接均存在 |

命令（退出码 0）：

```bash
godot --headless --path godot-four-seasons --editor --quit
godot --headless --path godot-four-seasons --quit-after 600
godot --headless --path godot-four-seasons -s tools/smoke_four_seasons.gd
godot --path godot-four-seasons --resolution 1280x720 -s tools/perf_four_seasons.gd
godot --path godot-four-seasons --resolution 1280x720 --fixed-fps 60 -s tools/screenshot_four_seasons.gd
godot --path godot-four-seasons --resolution 1280x720 -- --autoplay
godot --path godot-four-seasons --resolution 1280x720 --fixed-fps 30 --write-movie /tmp/fs_tour.avi --quit-after 1500 -- --autoplay
bash godot-four-seasons/tools/build_media.sh /tmp/fs_tour.avi
```

smoke 覆盖（374 项）：时间推进/回卷/时段名/时钟、时段过渡与中断、16 项昼夜曲线断言（日月方向、色温、星/月/灯/萤火、曝光、雾、visuals 45+ 字段）、季节权重过渡/打断/色板/花量/积雪/结冰、天气权重/雾/云/组合/闪电确定性、角色装载/身高/脚底/yaw/5 动作/循环模式/自算 shader/normalize_plan/动作锁定、走路/跑步位移与朝向、水域阻挡、木桥通行、相机环绕/俯仰/缩放钳制、世界节点/粒子/投影条带/AO/石灯、场景内平滑天气过渡、UI 文本/按钮/高亮/toggle、巡演配置覆盖、GL fallback 元数据、12 个 shader 编译（`get_shader_uniform_list`）、程序化回退。

## 12. 私有模型恢复尝试与 IP 边界

1. 先确认 `/tmp/tripo-demon-slayer/` 不存在、`~/Documents/private-assets/demon-slayer/` 无文件、mdfind 无 tanjiro/retarget 残留。
2. 读 `~/.tripo/history.jsonl`：rig `4ea49267-6ad2-47b5-8b05-d1c397d32f0b`、retarget `314ee067-18ce-4062-bb8a-85a889d79d2b`、P2 `acd1b6ba…` + convert `116f8545…`、H3.1 `64d78c69…` 均为 success。
3. 用本机 npx 缓存的 `tripo-cli@0.11.6`（`node …/tripo-cli/dist/cli.js task get <id> --download --profile cn -o ~/Documents/private-assets/demon-slayer`，代理 `127.0.0.1:7897`）尝试重新下载 rig 与 retarget：
   - 返回 `status: success`，但 `files_expired: true`（`files_expire_at: 2026-12-09T00:00:00Z`，`message: "Files are kept for 7 days and have been deleted. Run a new task to get new files."`），`files: []`。
   - **未花 credits 重新生成**（遵守任务约束）；记录了阻塞。
4. 回退：公开 CC0 KayKit Rogue 完成全部功能与公开媒体；私有接入逻辑（`character_rig.gd` 优先级 1）仍保留并 smoke 验证（空目录安全返回、路径在 repo 外、normalize_plan 单测）。
5. IP 边界：`godot-four-seasons/`、`shots/`、`media/`、docs、commit_paths 中**没有任何鬼灭模型/参考图/截图/视频**；`~/Documents/private-assets/demon-slayer/` 为空（未下载到任何文件）。若日后用户提供模型到该外部目录，运行截图工具会自动检测 source=private 并把输出改写到该外部目录的 `shots/`，不进入 `res://shots/`。

## 13. 已知限制 / 风险

1. **私有角色未展示**：Tripo 文件过期 + /tmp 清空；私有模型实际外观/动画名/yaw(-90°) 尚未用真模型验证（按 `docs/tripo-high-quality-workflow.md` 记录 P2 朝 +X 与任务描述的动作名实现，可 `--character-yaw=` 调）。
2. **影子是投影条带**，无真实遮挡；树影不会投到角色/水上；随主光变化 0.5 s 节流重建会有一次 mesh 重建开销（自动昼夜时每 ~0.5 s 一次，实时运行未见卡顿）。
3. **AO 是顶点烘焙 + 接触贴片**，非屏幕空间。
4. **闪电**只作用于 shader 与曝光/灯光，无天空闪电几何/音效；夏季雷暴为可选加分项，已实现并有 smoke/截图证据。
5. **冬季积雪**在任意季节切「雪」天气也会满积雪（沙盒语义）；雨在冬季仍表现为雨（未做雨夹雪）。
6. **角色自算光照**不含逐骨阴影/法线贴图；私有模型若贴图带透明（alpha cutout）会被当作不透明绘制（`depth_draw_opaque`），需真模型验证。
7. 音效/手柄/触屏/存档未做；SystemFont 依赖系统 CJK 字体（无 CJK 字体会方框）。
8. 共享机负载（loadavg 4–15）会造成性能尖峰；`docs/perf.json` 记录的是通过的一次完整采样及其 loadavg。
9. 未做独立 QA / 美术复评 / 5 人盲测。
10. `character_rig.gd` 的 `DEFAULT_PRIVATE_DIR_ABS` 常量仅作说明，实际路径用 `HOME` 拼接。

## 14. 许可

见 [CREDITS.md](../CREDITS.md)。代码/几何/材质/UI/文案原创；Godot MIT；KayKit Rogue CC0-1.0；ffmpeg 仅编码；私有 IP 资产未入库/未分发。
