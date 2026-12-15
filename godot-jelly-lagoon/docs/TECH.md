# TECH · 果冻泻湖岛 · Atoll Jelly（Godot 复刻）

> 任务：**T-20261215-005** · 2026-12-15 · 角色：game-engineer
> 引擎：**Godot 4.6 stable**（`4.6.stable.official.89cea1439`）· **GL Compatibility**（OpenGL 4.1 / Intel HD Graphics 6000）· 1280×720 · 无第三方运行时依赖
> 参考：B 站 **BV1DvC9zcETc**《震惊瘫坐？DeepseekV4.1Flash 1214生成的果冻泻湖岛》（UP 豆沙Paste，76.6 s）；只做规格/视觉语言研究。
> 相关文档：[参考拆解](参考拆解.md) · [复刻来源与效果对照](复刻来源与效果对照.md) · [迭代记录](迭代记录.md) · [CREDITS](../CREDITS.md) · [README](../README.md)

## 1. 为什么用 Godot 4.6 GL Compatibility

1. **团队默认引擎**：仓库复刻/游戏 Demo 默认 Godot 4.6 + GL Compatibility；本任务明确要求「按团队默认引擎用 Godot 复刻 3D 场景」。
2. **原作是 WebGPU 单 HTML**：原作（提示词描述）是「单个自包含 HTML + 原生 WebGPU + WGSL + 纯 JS」，交付形态不可直接复用（本任务也没有拿到原作 HTML）；用 Godot 重写同一套场景规格与视觉语言，便于后续扩展为可交互关卡/桌面演示。
3. **目标机约束**：Intel HD 6000 / GL Compatibility 1280×720 ≥30 fps；项目内全部 unshaded 自算光照 + 合并网格 + MultiMesh，实测 70–81 FPS（见 §8）。
4. **无外部依赖**：所有几何/材质/贴图（高度图）/字体回退全部运行时程序化；不联网、不引 CDN、不使用 `game-assets/` 的外部模型。

## 2. 复用 / 新做（tech_refs / asset_ids / active skills）

| 类别 | 内容 |
| --- | --- |
| `tech_refs` | **GT-R03**（风格化水面：深度色阶/泡沫/高光/透明浅水思路 → 本文 §6.2 重写为果冻水面）；**GT-R17**（GL Compatibility 直射光/SSAO 失效 → unshaded 自算光照、sky shader、接触影/顶点 AO 思路、ACES/glow/屏幕后处理 fallback）；**GT-R02**（池底 Voronoi 焦散思路 → 简化为解析式焦散光网）；**GT-T01**（README 媒体 / 验收 / 交付流程） |
| 直接复用 | Godot 4.6 Engine（MIT）；macOS 系统 CJK 字体（运行时回退，不入库）；ffmpeg（仅编码媒体）；PIL（仅统计 A/B 差异与参考帧取色，离线分析，不进构建）。 |
| `asset_ids` | **无**。未使用 `game-assets/` 的 GLB/字体/贴图。 |
| 真新做 | 解析高度场 `terrain_field.gd`；地形网格 + 192² 高度/水深贴图；方块切面 `strata.gdshader`（4 层糖果分层 + 起伏边界 + 质感）；果冻水面 `water.gdshader`（顶点弹性模态 + 点击涟漪 + 深度色阶 + 透明 + 切边亮带）；切面水层 `water_side.gdshader`；`lit_lowpoly.gdshader` / `creature.gdshader` / `sky.gdshader` / `shadow_blob.gdshader` / `post_grade.gdshader`；程序化椰树/珊瑚/伞椅/栈桥/5+1 别墅/水上飞机/鱼群/鳐；34 s 飞机日程；中文 HUD；7 机位 + 自动巡演；`smoke`（179 checks）/ `screenshot`（14 张）/ `perf` / `build_media.sh` / `verify.sh` |
| 未使用 | 参考视频的帧/素材/UI 字型/logo；任何原作 JS/WGSL（未获取）；外部 CDN；addons。 |
| active skills | `godot-shaders`（shader 语法/uniform/headless 编译检查）、`godot-3d-essentials`（Camera3D/Environment/材质/灯光节点）、`performance-optimization`（预算→测量→合并网格/MultiMesh/帧时间采样与报告口径）。 |

## 3. 规格数字与坐标布局

世界坐标：方块中心在原点，x,z ∈ [-2.6, 2.6]（边长 **5.2**），底面 y=0，海平面 **1.3**，泻湖底 **1.0**（深 **0.30**）。

| 项 | 数值 / 位置 |
| --- | --- |
| 蓝洞 | 中心 (1.90, 1.90)，半径 0.70，额外下沉 0.48 → 中心水深约 0.76；边界在方块角内 |
| 沙岛 | 中心 (-1.48, -1.48)，基底半径 1.25，峰高 +0.62 → 岛顶约 1.62（水面以上 ~0.3） |
| 8 座珊瑚礁 | 中心/半径/隆起高：(-1.75,0.55,0.40,0.13)、(-0.35,1.40,0.42,0.14)、(0.55,1.98,0.34,0.11)、(-0.15,-1.85,0.40,0.13)、(0.95,-1.25,0.40,0.14)、(1.95,-0.55,0.38,0.12)、(2.20,0.20,0.32,0.11)、(-2.05,1.65,0.36,0.12) |
| 栈桥 | A=(-0.62,-0.62) → B=(1.30,0.84)（长 2.41，斜穿泻湖）；甲板 y=1.375；40 块木板 |
| 5 间小别墅 | 沿栈桥 t=0.16/0.34/0.52/0.70/0.86，侧向 +1/-1 交替，离栈桥中线 0.46 |
| 末端大别墅 | B + dir·0.42 ≈ (1.62,1.08)，甲板 0.72×0.66（小别墅 0.50×0.44），双灯笼 + 甲板小泳池 |
| 8 棵椰树 | 岛心相对坐标：(0,0)、(-0.56,0.04)、(-0.42,-0.42)、(0,-0.58)、(0.42,-0.42)、(0.56,-0.10)、(-0.14,0.56)、(-0.50,0.40) |
| 沙滩道具 | 茅草伞 ×3、躺椅 ×4、沙滩巾 ×2、贝壳 ×8、草簇 ×12（只放在水线以上） |
| 珊瑚计数 | 脑珊瑚 16、枝状珊瑚 16、海扇 12、礁石 16（全部限制在水面 y<1.30 以下） |
| 4 层糖果切面 | 白沙层 y 0.66–1.00；贝壳层 0.56–0.66；焦糖层 0.30–0.56；巧克力层 0.00–0.30（边界带 sin 起伏 + 层质感） |
| 水下生物 | 3 群鱼 46 条（16/16/14，黄/橙/青，绕礁盘半径 0.56–0.62）+ 2 条鳐（蓝洞 0.30 / 右后 0.34）+ 7 海星 |
| 水上飞机 | 34.0 s 周期：停泊 0–3 s、飞行 3–31 s（滑行起飞 u<0.22 / 绕场巡航 / 降落进场 u>0.78）、31–34 s 已降落；15 点闭合 Catmull-Rom，巡航高度海面以上 2.2–2.3 |

## 4. 场景架构（模块）

| 模块 | 文件 | 职责 |
| --- | --- | --- |
| 主控 | `scripts/main.gd` | 世界/环境/后处理/HUD/相机装配；开关·参数·时间状态；`_process` 驱动调色板过渡、diorama.advance、rig.update、HUD 4 Hz 统计；`--autoplay` 12.4 s 时间线；`get_state()` 供工具断言 |
| 世界构建 | `scripts/diorama.gd` | 材质创建、地形/切面/水/水侧/道具/阴影/生物/飞机生成；`apply_palette`（约 40 个 uniform）与 `advance`（time/开关/参数/焦点/飞机/鱼） |
| 高度场 | `scripts/terrain_field.gd` | 5.2/1.3/0.3/蓝洞/岛/8 礁/栈桥/4 层常量与解析函数 `height_at / depth_at / normal_at / boardwalk_distance` |
| 几何累加器 | `scripts/mesh_builder.gd` | `add_box / add_cylinder / add_ellipsoid / add_brain_coral / add_pyramid / add_fan / add_starfish / add_quad_up` 等，显式法线 + 顶点色，最后 `commit()` 成一个 ArrayMesh |
| 水上飞机 | `scripts/seaplane.gd` | 程序化机体 + 螺旋桨；路径采样、朝向/滚转、阶段、`schedule_info()` |
| 生物 | `scripts/creatures.gd` | 3 个 MultiMesh 鱼群 + 2 条鳐；环形轨道、实例变换、顶点色 |
| 相机 | `scripts/camera_rig.gd` | 7 机位、轨道/缩放/平移、自动巡演（0.16 rad/s）、跟随飞机、指数平滑 |
| HUD | `scripts/hud.gd` | 标题 / 方块笔记（4 层色卡 + 计数）/ 水上飞机日程（阶段 + 进度条 + 4 行时刻）/ 控制面板（5 开关、7 机位、3 时间、4 滑条、重置）/ 分层图例 / 统计 / toast |
| 调色板 | `scripts/palettes.gd` | 白天/黄昏/夜晚 3 套（约 40 字段）与 blend |
| 纹理 | `scripts/tex_factory.gd` | 192×192 高度图（R=h/2，G=depth，B=land） |
| 颜色 | `scripts/pal.gd` | 0xRRGGBB → sRGB → linear（注意 Godot `Color(int)` 按 RGBA 解释 alpha 会错） |

## 5. 渲染路径与 GL Compatibility fallback

本机（Godot 4.6 / OpenGL 4.1 INTEL-18.8.16 / Intel HD Graphics 6000 / GL Compatibility）与 GT-R17 记录一致：`DirectionalLight3D` 直射光与 SSAO 不可用。本项目：

- **所有世界材质为 unshaded spatial shader**，在片元内自算：半球环境光（`ambient_sky/ground * ambient_energy`）+ wrap 漫反射太阳（`max(dot(N,L)*k+b, 0)`）+ 顶点色 albedo + 边缘 rim（`lit_lowpoly`）+ 距离无关的调色板 uniform。太阳方向/颜色/能量、环境色由 `main.gd` 的 3 套调色板平滑驱动。
- **仍创建规范 `DirectionalLight3D` ×2（sun/fill）+ `WorldEnvironment`**，并随调色板同步颜色/方向/能量（`Basis.looking_at`），作为换机/换驱动复测入口；视觉不依赖它们。
- **阴影**：无真实 shadow map；用 33 个 `shadow_blob.gdshader` 径向软椭圆贴片（MultiMesh，1 dc，`render_priority=-1` 保证在透明水面前绘制）贴在沙底/沙岛（椰树/伞椅/别墅/礁/栈桥）。
- **天空**：`shader_type sky` 棚拍青绿渐变（top/mid/bottom + 中心亮带）+ 太阳盘/月盘 + 夜晚 hash 星点（`star_amount`）。
- **色调映射/辉光**：`Environment` ACES（exposure 1.0）+ glow（threshold 0.92，intensity 0.52→夜晚 0.82，additive）——夜晚窗户/灯笼通过 `lit_lowpoly` 的 `emissive` uniform 发光。
- **后处理**：CanvasLayer(layer=1) 全屏 `ColorRect` + `post_grade.gdshader`（`hint_screen_texture`）：饱和 1.12 / 对比 1.05 / 冷暗部暖高光 / 暗角 0.50 / dither；UI 在 layer=2 不受影响。
- **材质默认值**：`render_mode unshaded, cull_disabled`（几何法线显式给出，薄片如海扇两面同法线）；透明材质 `blend_mix, depth_draw_never`。

## 6. 材质与 shader 参数

### 6.1 lit_lowpoly（道具/飞机/发光件）

- 顶点：`v_color=COLOR`、世界坐标/法线。
- 片元：`col = base*amb*ambient_energy + base*sun_color*sun_energy*wrap_l*0.82 + base*0.07`；水下 `water_glow=0.30` 时按 `(sea_y-y)/0.42` 混入青绿环境色；`emissive` 时加 `base*emissive`（夜晚 1.25）；rim `pow(1-N·V, 3)*rim_strength*0.55`。
- 两个实例：`lit`（emissive=0，道具/飞机）与 `glow`（窗户/灯笼，#FFD98A / #FFE2A0；emissive 随调色板：白天 0.10 / 黄昏 0.45 / 夜晚 1.25，夜晚配 Environment glow 发光）。

### 6.2 water.gdshader（果冻水面，84×84 网格 = 7,225 verts）

| 项 | 公式/参数 |
| --- | --- |
| 小波浪 | 3 组方向 sin：amp 0.014/0.009/0.0045，k 5.46/7.66/11.4，相速 2.1/2.6/3.4 × `wave_speed`；`wave_amp = 波浪开关 × wave_height 滑条` |
| 果冻晃动 | 3 个低频弹性模态：0.016·sin(2.05x+t·1.45)·sin(1.85z−t·1.15) + 0.010·sin(2.70(x+z)−t·1.90+0.6) + 0.008·sin(1.35x+t·1.10)·cos(1.60z+t·0.80)；`jelly_amp = 开关 × jelly_wobble`；边界 0.22 内 `smoothstep` 淡出，保证切边与侧面水层对齐 |
| 点击涟漪 | `poke_pos/poke_time`：年龄 <4 s 时半径 r=1.55·age 的高斯环 × sin(11.5(d−r)) × exp(−0.85·age)，幅度 0.032 |
| 法线 | 顶点内有限差分（e=0.03）成解析法线；片元加 2 层细节法线（±0.013/0.011） |
| 深度色阶 | 高度图采样 depth=sea_y−floor_h：shallow #7af4e0 → mid #0bbec4（0.02–0.22）→ deep #0558d8（0.22–0.66）；蓝洞处深度 0.76 → 深蓝 |
| 透明 | `alpha = mix(0.70, 0.93, smoothstep(0.05,0.55,depth)) × opacity_mult(默认 0.88)`；泡沫/高光/切边取 max；出水面（floor_h > sea_y−0.008）`discard` |
| 高光 | 宽 sheen pow(ndh,60)·0.035 + 紧高光 pow(ndh,260)·0.42 + 世界网格碎闪（cell 76，阈值 0.955，0.9·glint）× gloss |
| 泡沫/切边 | 浅水岸线（depth<0.08）噪声蕾丝泡沫；方块边界 0.90–1.0 亮带（0.26+0.26 sin）→ 果冻切块亮青边 |
| 调色板 | 浅/中/深水色、泡沫色、天空反射、水太阳色、焦散色按时间模式插值 |

### 6.3 water_side.gdshader（切面水层）

- 沿 4 条方块边采样 64 段，从地形边缘到海平面建条带（4 边合并 1 网格），UV.y=0 底 / 1 顶。
- 颜色 bottom #066a9e → top #3ee0d8；噪声条纹；顶部 rim `smoothstep(0.84,1,UV.y)` 亮青；alpha `mix(0.62,0.86,g)` × opacity 0.92（最高 0.96）。

### 6.4 strata.gdshader（切面糖果分层）

- 世界 y + `wavy(x+z, y)`（±0.03 sin 叠加）确定层；边界 **0.66 / 0.56 / 0.30**。
- 白沙层：沙粒噪声 + 稀疏亮屑；贝壳层：15×15 网格圆点（珍珠白）+ 细横纹；焦糖层：双频旋纹（32/76 rad）+ 亮暗焦糖；巧克力层：可可噪声 + 碎粒 + 层纹。
- 层边界线 `1−smoothstep(0.006,0.022,db)` 混 `edge_hi`（`focus` 时 0.35→0.80）；自算光照同 `lit`；底部 0.80 压暗；top 底/侧面合并为一个 ArrayMesh（1 dc）。

### 6.5 terrain.gdshader（沙底/沙岛）

- 干沙 #f6e9cc + 沙粒 + 湿沙带（|y−sea|<0.075）+ 水线暗带；岛心草斑 `(1−smoothstep(0.30,0.76,di))·smoothstep(0.10,0.42,fbm)` 混 #86c257。
- 水下：`absorb = smoothstep(0,0.42,depth)` 混 `ucol*vec3(0.18,0.55,0.60)`（吸收变青）+ 蓝洞深色 #1f7192 + 解析焦散光网（3 组 sin 干涉脊线，强度 0.055，随深度遮罩）+ 沙纹。
- 礁盘色由 `uniform vec4 reefs[8]` 在世界坐标内加权（#dcb696）。

### 6.6 creature / shadow_blob / sky / post_grade

- `creature`：顶点着色器：鱼尾 `smoothstep(-0.015,-0.085,v.x)` 绕 z 摆 ±0.040·sin(7.5t+ph)；鳐翼 `|v.z|/0.30` 绕 y 扇 ±0.075·sin(3.8t+ph−1.7·span)；`ph = 模型平移 x*3.1 + z*2.3` 让 MultiMesh 实例相位错开。片元同 `lit` + 水下青绿。
- `shadow_blob`：`(1−smoothstep(0.22,1,length((UV−0.5)*2)))·strength(0.52)`，深青黑，MultiMesh 33 实例。
- `sky`：top/mid/bottom 渐变 + 中心亮带 + sun/star。
- `post_grade`：见 §5。

## 7. 交互 / UI / 自动演示

- **输入**（`main._unhandled_input` + `camera_rig.handle_input`）：左键拖拽 yaw/pitch（0.28°/px、0.22°/px，pitch 3–85°）；滚轮 ×0.9/1.1（dist 1.8–16）；右键平移；左键释放且位移 <6 px、时长 <0.4 s → 相机射线与 y=1.3 平面求交，命中方块内且水深 >0.04 → `diorama.set_poke`（自动打开果冻晃动 + toast）。
- **开关**：`jelly` / `waves` / `plane` / `cut_view` / `auto_tour`；`cut_view` 联动 `strata_panel` 显示、切到 `cut` 机位、`strata.focus` 0→1（4/s）与返回上一机位。
- **参数**：`jelly_wobble` 0–2（默认 1.0）、`wave_height` 0–2（1.0）、`jelly_opacity` 0.4–1.0（0.88）、`gloss` 0–2（1.0）。
- **时间**：3 套调色板（白天/黄昏/夜晚），非瞬时切换 0.9 s 平滑（smoothstep 插值 40 字段），`L` 循环、UI 三按钮。
- **HUD 布局**（1280×720）：左上标题；右上日程面板（x 958, y 14, 宽 306）；右侧控制面板（y 200）；左下方块笔记（y 548, 宽 430）；切面图例（x 16, y 150, 宽 320）；底部提示；toast。SystemFont CJK 回退。
- **自动演示**（`-- --autoplay`）：12.4 s 时间线：0–2.2 全景 → 2.2–4.0 切面（开 cut_view）→ 4.0–5.6 沙岛 → 5.6–7.2 别墅 → 7.2–8.8 珊瑚 → 8.8–10.2 果冻 → 10.2–11.1 飞机 → 11.1–12.4 全景；开始时飞机日程置 9.5 s（巡航段），结束时打印 `JELLY_LAGOON_AUTOPLAY_DONE frames=N elapsed=12.42` 并退出。

## 8. 性能（真实 GPU）

口径：Godot 4.6 / GL Compatibility / Intel HD Graphics 6000 / OpenGL 4.1 / SubViewport 1280×720 / vsync off / `Engine.max_fps=0` / 预热 75 帧 + 采样 300 帧 / `docs/perf.json`；loadavg `{ 5.61 7.27 8.06 }`（共享主机）。

| 用例 | 平均 FPS | avg ms | P95 ms | P99 ms | max ms | dc | tris |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 白天全景（UI 开） | 83.0 | 12.06 | 19.98 | 32.69 | 34.54 | 114 | 55,222 |
| 白天全景（UI 关） | 76.6 | 13.06 | 19.97 | 41.00 | 42.28 | 14 | 50,904 |
| 果冻特写（UI 关） | 67.2 | 14.88 | 20.54 | 29.54 | 58.19 | 14 | 51,608 |
| 夜晚全景（UI 关） | 76.1 | 13.14 | 19.09 | 24.99 | 30.88 | 16 | 51,708 |

- 预算：30 fps 硬线 33.3 ms；全部用例 P95 ≤ 20.54 ms（余量 ~38%），平均 67–83 FPS。同机两次采样（loadavg 6.29→5.61）结果 70.7–83.0 FPS / P95 17.58–20.54 ms，波动来自共享主机负载。
- 结构：世界本体 14–16 dc（terrain、block sides、water、water sides、props、props_glow、3 鱼群 MultiMesh、2 鳐、飞机 body+prop、阴影 MultiMesh）；UI 开 +100 dc（Godot Control 节点）。
- 顶点：terrain 11,025；water 7,225；props 17,534 + 鱼/鳐/飞机。无每帧重建网格；每帧只更新 46 个 MultiMesh 实例变换 + 2 鳐 + 飞机 + uniform。
- 主要成本是 1280×720 全屏片元（地形焦散 + 水面透明混合）——已通过降低焦散/细节法线频率与 amplitude 控制；如后续要更多余量可降水面网格或把焦散改为贴图。

## 9. 验收证据

- headless：`godot --headless --path godot-jelly-lagoon --quit-after 600` → 0 ERROR。
- editor 导入：`godot --headless --path godot-jelly-lagoon --editor --quit` → 0 ERROR。
- smoke：`checks=179 failures=0` → `JELLY_LAGOON_SMOKE_OK`（规格数字、布局约束、材质 uniform、开关/参数→uniform、时间过渡、相机/输入、HUD、飞机日程 4 阶段、生物、自动演示）。
- 截图：14 张 1280×720（`shots/`），`JELLY_LAGOON_SHOTS_OK count=14`。
- 真实 GPU autoplay：0 ERROR，`frames=461 elapsed=12.42`（非离线）；Movie Maker 373 帧 / 12.0 s → MP4 8.8 MB + GIF 6.4 MB（680 px/10 fps/128 色）。
- 果冻晃动 A/B：隔 12 帧像素差 mean 5.11 / p95 18.0 / Δ>4 占 8.78%。
- 性能：`PERF_JELLY_LAGOON_OK`（§8）。

## 10. 已知限制 / 坑

1. **Godot `Color(int)` 是 RGBA**：`Color(0xF5E6C6)` 会把 alpha 当 0x00；必须手拆 `0xRRGGBB`（`pal.gd`）。
2. **GL Compatibility 直射光/SSAO 不可用**：全部 vis 依赖 unshaded 自算光照 + 接触影；`DirectionalLight3D` 只是规范入口。
3. **透明水面排序**：水面 `blend_mix, depth_draw_never`；接触影 `render_priority=-1` 先画；水侧与水面都在透明队列（距离排序，视角变化时可能有轻微先后，但两者没有重叠区域）。
4. **水色在 linear 空间混合**：初版水泛白是因为白沙底线性亮度高 + 焦散过强 + 高光 ribbon；解决：地形水下吸收 `*vec3(0.18,0.55,0.60)` + 水面 alpha 0.70–0.93 + 焦散 0.055 + 降高光。参考帧实测浅水均值 RGB(41,168,158)、背景 (8,95,97) 做过校色参照（见迭代记录）。
5. **MultiMesh.get_instance_transform() 在 headless 返回 identity**（GT-R17 坑 #5）：smoke 不直接断言实例变换，改为断言实例数/数据数组 + 鳐节点变换。
6. **headless 帧 delta 很小**：时间过渡/自动巡演的 smoke 用显式 `_process(0.2)` 步进保证确定性。
7. **`:=` 类型推断**：`for x in [1.0,-1.0]` 是 Variant，`var zc := 0.115 * x` 会 Parse Error；已显式标注类型。首次 editor 导入注册 `class_name`。
8. **参考视频**：全片仅 640×360（匿名 360p）+ 720p 前 ~10 MB 可解码；时间码/色值为抽帧估计。
9. **未做**：水母/海鸥/竖屏画面；真实折射/SSR；独立 QA / 美术复评（worker 自测）。
