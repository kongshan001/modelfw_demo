# Blender FX 模型 → Godot 高质量特效管线 · 实测记录

> 任务：`T-20261213-001`（3d-asset / VFX 管线测试，game-engineer）
> 引擎/工具：**Godot 4.6 stable · GL Compatibility**、**Blender 3.4.1（Intel Mac）**、ffmpeg 8.0.1
> 项目：[`godot-blender-fx-lab/`](../README.md) · 资产/代码/着色器全部原创，无第三方模型/贴图/插件
> 结论先行：**Blender 做“形状 + UV + 骨骼/动画”是值得的；Godot 侧用 unshaded/加色 shader 把 GLB 变成特效，而不是直接把 PBR 模型丢进场景。** 3 类资产在本机 1280×720 下 68–105 FPS（P95 12.8–18.7 ms，DC 136），远高于 30 FPS 门槛。

---

## 0. 结论先行

1. **可复现管线成立**：Blender 3.4.1 headless Python 生成 6 个 GLB（3 鲤鱼变体、飘带、刀光弧、法阵环），Godot 4.6 GL Compatibility 导入后 61/61 结构断言通过；鱼群/飘带/刀光/法阵/参数台/对照全部可运行。
2. **GLB 只负责“几何 + UV + 顶点色 + 骨骼动画”**：高质量观感来自 Godot 侧的 unshaded 着色器（UV 滚动、渐变、溶解、加色、边缘光）、CPUParticles3D 和屏幕轻反馈；不是把 Blender 的 PBR 材质原样搬进 GL。
3. **本机 GL Compatibility 的灯光节点对标准材质无效**（既有结论 GT-R13/`blender-godot-pipeline-test` 再次成立）。本项目所有可见网格用 **unshaded**，灯光氛围用加色 Sprite/粒子假 Bloom，不依赖 Glow/SSAO/体积雾。
4. **A/B 对比有实际差异**：Blender 鱼 746 tris / 3 骨游泳 / 12 dc；程序化鱼 546 tris / MultiMesh + 顶点摆动 / 3 dc。同一机位、冻结鱼群时钟下截图对照（`docs/shots/13_fish_comparison.png`），程序化模式在同场景 105.3 FPS，Blender 模式 68.2 FPS（P95 12.78 vs 18.74 ms）。
5. **真正的坑集中在导出/导入契约**：动画名会变成 `Animation`、导入后不会自动循环、骨骼的局部轴决定摆尾方向、程序化网格长度轴必须与 GLB 一致、顶点色要写线性值、飘带必须放到角色轮廓外才看得见。详见 §7。

---

## 1. 管线总览

```text
blender/build_fx_assets.py  (headless bpy, Blender 3.4.1)
  ├── koi_kohaku/showa/ogon.glb   746 tris · 3 bones · Swim 1.667 s · COLOR_0 + UV
  ├── fx/ribbon.glb               38 tris · 6 bones · Flutter 2.5 s · UV + COLOR_0
  ├── fx/slash_arc.glb            256 tris · UV 沿弧长
  └── fx/magic_ring.glb           736 tris · 平面 UV
        ↓ Godot 自动导入（scene importer）
  MeshInstance3D + Skeleton3D + AnimationPlayer + material slots
        ↓ 运行时 material_override
  koi_fish / ribbon / slash_arc / magic_ring / sword_trail 着色器
        ↓ 组合
  池塘鱼群 + 剑士飘带 + 剑尖拖尾 + 点击刀光/法阵 + 参数台 + A/B 切换
```

- 源工程：`blender/fx_lab_assets.blend`（可继续编辑）；导出报告：`blender/export_report.json`（tri/AABB/skin/anim/material/复导入）。
- Godot 项目：`godot-blender-fx-lab/`；GLB 在 `assets/`；着色器在 `shaders/`；场景/API 在 `scripts/`；验收工具在 `tools/`。

---

## 2. Blender 侧：建模 / UV / 骨骼 / 动画 / 导出

### 2.1 资产规格（实测）

| 资产 | 三角面 | 顶点 | 骨骼 | 动画 | AABB（glTF/Godot） | 材质 | 文件 |
| --- | ---: | ---: | ---: | --- | --- | --- | ---: |
| koi_kohaku.glb | 746 | 392 | 3 | `Animation` 1.6667 s / 9 通道 | 0.41 × 0.315 × 0.947 m，头朝 **−Z** | `KoiKohakuSkin` + `COLOR_0` | 44,444 B |
| koi_showa.glb | 746 | 392 | 3 | 同上 | 同上 | `KoiShowaSkin` | 50,816 B |
| koi_ogon.glb | 746 | 392 | 3 | 同上 | 同上 | `KoiOgonSkin` | 57,188 B |
| ribbon.glb | 38 | 40 | 6 | `Animation` 2.5 s / 18 通道 | 宽 0.49 × **长 1.58 m（−Y）** × 深 ≈0 | `RibbonStreamer` + UV/COLOR_0 | 24,516 B |
| slash_arc.glb | 256 | 195 | — | — | 2.107 × 0.882 × 0.114 m | `SlashArc` + UV/COLOR_0 | 12,184 B |
| magic_ring.glb | 736 | 840 | — | — | 3.0 × 0.0 × 3.0 m（平铺 XZ） | `MagicRing` + UV/COLOR_0 | 51,732 B |

- 鲤鱼身体：26 环 × 14 段放样 + 头尾封口 + 尾鳍扇形 + 胸鳍 + 背鳍；低模、平滑法线、顶点色图案（红白/昭和/黄金）。
- 飘带：20 行带状网格，宽 0.24 m → 尖部收窄；UV `u` 沿长度、`v` 横向；顶点色从青绿 → 蓝 → 紫。
- 刀光：65 列 × 3 行弧形带，宽度按 `sin(πt)^0.72` 收尖，沿弧长 UV，轻微前凸（z 向）。
- 法阵：外/中/内环 + 8 辐条 + 32 符文刻度 + 8 菱形 + 4 段内侧弧，平面 UV。
- 所有资产原点：鱼在身体中心，飘带在顶端，刀光/法阵在中心；对象变换单位矩阵。

### 2.2 坐标与朝向契约

- Blender Z-up、+Y“前方” → glTF Y-up 转换后：**鱼头 −Z、鱼尾 +Z**；在 Godot 中 `look_at(pos + velocity)` 正好让 −Z 朝前。
- 飘带沿 Blender −Z 下垂 → Godot **−Y**，与角色/剑的挂点自然向下。
- 法阵在 Blender XY 平面 → Godot **XZ 平面**（平铺地面）；刀光在 Blender XZ → Godot **XY 平面**（面向相机）。
- 统一米制：鱼 0.947 m、飘带 1.58 m、刀光 2.107 m、法阵 3 m。

### 2.3 骨骼与蒙皮

- 鲤鱼：`Root → Mid → Tail` 3 骨；`Root` 覆盖前半身，`Mid` 中段，`Tail` 尾柄/尾鳍；按 y 做高斯权重归一化，尾鳍 100% `Tail`。
- 骨骼 `align_roll(+Z)`，因此**绕局部 Z 旋转 = 世界横向摆尾**（实测 30° 时尾端点 x +0.4 m）。动画 `Swim`：Root ±0.055 rad、Mid ±0.105 rad（相位 −0.65）、Tail ±0.21 rad（相位 −1.30），40 帧 @24fps，首尾帧相同。
- 飘带：6 骨链，每段 0.26 m；按长度把顶点线性混合到相邻两骨；`Flutter` 60 帧，绕局部 Z/X 做 0.055–0.215 rad 的相位波动。
- 关键点：**导入后动画默认不循环**。Godot 侧对每个 `Animation` 设置 `loop_mode = Animation.LOOP_LINEAR`，否则鱼在 1–2 秒后陆续停住（本项目实测 12 条只有 7 条还在播）。

### 2.4 顶点色与 UV

- 顶点色用 `mesh.color_attributes.new(type="FLOAT_COLOR", domain="POINT")`，名字 `Col`；写入的是 **linear** 值（脚本 `srgb()` 转 linear），glTF 导出为 `COLOR_0`，Godot 着色器里的 `COLOR` 直接是线性色。
- 验证：GLB JSON `primitives[0].attributes` 含 `COLOR_0 / TEXCOORD_0 / NORMAL / POSITION / JOINTS_0 / WEIGHTS_0`；Godot `surface_get_arrays` 的 `ARRAY_COLOR`、`ARRAY_TEX_UV` 非空。
- 材质：Blender Principled + Vertex Color 节点；着色器在 Godot 里用 `material_override` 覆盖，所以 Blender 材质只用于保留语义/名字与可选的工作区预览。
- 未使用贴图；所有渐变/符文/溶解都在 shader 里程序化生成，避免调色板 sRGB/mipmap 坑（该坑见 `blender-godot-pipeline-test`）。

### 2.5 GLB 导出设置（实际执行）

```python
bpy.ops.export_scene.gltf(
    filepath=path, export_format="GLB", use_selection=True,
    export_apply=True,                 # 静态网格；带骨架的网格用 False
    export_yup=True,                   # 必须保持
    export_texcoords=True, export_normals=True, export_colors=True,
    export_materials="EXPORT", export_image_format="AUTO",
    export_animations=animated,
    export_nla_strips=False,           # 合并 active action
    export_frame_range=animated,
    export_force_sampling=True,
    export_optimize_animation_size=False,
    export_anim_single_armature=True,
    export_skins=True,
    export_extras=True,
    export_cameras=False, export_lights=False,
)
```

- `scene.frame_start = 0`，鱼 0–40、飘带 0–60（24fps）；导出后时长 1.6667 s / 2.5 s。
- 静态刀光/法阵 `export_apply=True`；鱼/飘带带 Armature modifier，`export_apply=False`。
- 导出前 `transform_apply(location/rotation/scale)`，GLB 节点 TRS 为单位矩阵。
- 骨骼+网格一起选择导出；每变体独立 armature/action，避免多个骨架共用一个动画。

### 2.6 Blender 侧验收

- `blender/export_report.json`：每个 GLB 的 tri、字节、AABB、材质、skin joints、动画通道/时长，以及**重新导入 Blender** 的结果（1 mesh / 1 armature / 3 或 6 bones / actions / tri）。
- 一次 headless 运行生成 6 个 GLB + 报告（本机秒级）；无第三方依赖。

---

## 3. Godot 侧：导入、动画与 A/B

### 3.1 导入结构

- 每个 GLB 导入为 `Node3D` 根 + `AnimationPlayer` + `Skeleton3D`（鱼/飘带）+ `MeshInstance3D`。
- 材质名保留为 `KoiKohakuSkin` 等；导入器不抽取贴图（无内嵌图片）。
- 鱼实例：3 个 GLB × 各 4 个实例 = 12 条；每条 `AnimationPlayer.play("Animation")`、`seek(随机相位)`、`speed_scale 0.85–1.15`，并设为线性循环。
- 飘带：1 个 GLB 实例挂在剑柄护手下的 `RibbonAnchor`，自身 6 骨 Flutter 与外层相机/剑的变换叠加。
- 程序化对照：同一套鱼参数（半径/速度/相位/深度）复用到 Blender 鱼和 3 个 `MultiMesh`（每种颜色一个，各 4 实例）；程序化鱼在顶点着色器里按 `UV.y` 摆尾，因此 12 条鱼只有 3 dc。

### 3.2 导入断言（`tools/verify_import.gd`，61/61）

- 鱼：3 个文件各 746 tris、3 骨、1.6667 s 动画、材质名、AABB 0.41×0.315×0.947、头 −Z（头部半区 |x| 0.041 > 尾部 0.008）、`COLOR_0`/`TEXCOORD_0` 存在。
- 飘带：38 tris、6 骨、2.5 s、AABB 长 1.58 m、原点在顶端（min.y = −1.58）。
- 刀光：256 tris、宽 2.107、Z 厚度 0.114（薄弧）。
- 法阵：736 tris、3×3 m、Y 厚度 0.000（平铺）。

### 3.3 源切换

- `set_source(0)`：12 个带骨骼的 Blender 鱼 + Blender 飘带 + Blender 刀光/法阵网格。
- `set_source(1)`：3 个 MultiMesh 程序化鱼 + 顶点波动飘带 + 程序化刀光/法阵。
- 全局键 `B`、UI 按钮、截图/冒烟 API 都可切；切换只改可见性/材质来源，不改鱼路线的相位。

---

## 4. 着色器 / 粒子 / GL Compatibility fallback

| 效果 | 实现 | 关键参数 | 兼容性说明 |
| --- | --- | --- | --- |
| 水面 | unshaded spatial；顶点双频波 + 解析法线；交叉焦散 + 鱼群涟漪 8 槽 + 假 Fresnel + 稀疏闪点 | 波高 0.006–0.030；焦散 0.30；闪点 0.34；涟漪 0.18 | 不透水面，避免 GL 透明排序；无深度纹理/反射 |
| 鲤鱼 | unshaded；`COLOR` + 假主光/边缘光/高光；程序化模式点击点摆动 | 环境 0.46 + 0.54·N·L；rim 0.75；spec 0.22 | 不依赖灯光节点 |
| 飘带 | `blend_add`、`cull_disabled`、`depth_draw_never`；UV 渐变 + 流动条纹 + 边缘衰减 + 溶解 | opacity 0.92；uv 1.0；dissolve 0 | 加色叠加假 Bloom |
| 刀光 | 加色；锥形透明度 + 热芯 + 移动条纹 + 噪声溶解 | 0.55 s 生命周期；roll −0.62→0.46；scale 0.78→1.20 | 无 Glow/后处理 |
| 法阵 | 加色；极坐标环/刻度/旋转符文/径向脉冲/溶解 | 2.2 s；scale 0.35→1.07；spin | 平面网格 + 顶点色 |
| 剑尖拖尾 | 每帧采样剑尖，按相机方向展开 ribbon；UV.x 0→1 渐变 | 0.30 s；宽 0.12 m；最小步长 0.012 | 运行时 ArrayMesh，24 段内 |
| 粒子 | CPUParticles3D：气泡 70、花瓣 42、刀光火花 28（one-shot）、法阵光尘 48（ring） | 数量滑块 0–160 | 不用 GPUParticles trails（GL 不支持） |
| 屏幕反馈 | 相机 trauma 抖动 + FOV kick + 全屏加色闪 + 渐变暗角 | shake 0.36；FOV +3°；flash 0.28 | CanvasLayer，无后处理 |
| 灯光氛围 | 4 个石灯 + 加色 Sprite 光晕；月/星为加色 Sprite/MultiMesh | 灯 halo α 0.62；星 84 个 | 不用真实 OmniLight/Glow |

> **GL Compatibility 取舍**：本机 `DirectionalLight3D/OmniLight3D` 对标准材质不产生像素差异（既有 GT-R13 与本仓库 `blender-godot-pipeline-test` 记录），Compatibility 也没有可依赖的 Bloom/SSAO/体积雾。因此所有观感建立在 unshaded + 加色贴片 + 粒子 + 屏幕反馈上；换到 Forward Mobile 可以再加真实灯光/Glow，但当前交付不冒充。

---

## 5. Blender 网格 vs 纯程序化：质量 / 工时 / 可控性

| 维度 | Blender 网格 | 纯程序化 | 本项目结论 |
| --- | --- | --- | --- |
| 形状质量 | 尾鳍/胸鳍/背鳍可做有机收尖；法阵 32 符文/菱形/内弧 | 尾鳍/鳍是简化三角形；法阵 24 刻度、较少细节 | 主角/近景/剪影用 Blender；远景/群集用程序化 |
| 动画 | 3/6 骨蒙皮 + 动画曲线（鱼摆尾、飘带波动） | 顶点着色器按 UV/时间摆动；无需骨架 | 鱼群 12 条用 Blender 骨骼仍只有 68 FPS；程序化 105 FPS |
| Draw calls | 12 条鱼 = 12 dc；飘带/刀光/法阵各 1–2 dc | 12 条鱼 = 3 dc（3 个 MultiMesh） | 程序化更适合移动端/大规模 |
| 工时 | 建模脚本 ~500 行（含 UV/权重/动画/变体/导出） | 程序化网格 ~300 行 + 复用同一 shader | Blender 首次成本高，但改形/改 UV 更直观 |
| 可控性 | 拓扑/UV/骨骼固定，运行时不能改拓扑；改型要回 Blender 重导 | 数量/尺寸/参数实时可调；颜色/波形/溶解全在参数台 | 需要“可调实验室”时程序化更快；需要“角色级资产”时 Blender 更稳 |
| 本机性能 | 68.2 FPS / P95 18.74 ms（同场景，含 UI） | 105.3 FPS / P95 12.78 ms | 两者都过 30 FPS；程序化余量更大 |
| 适用 | 主角鲤鱼、技能刀光、法阵、飘带 | 背景鱼群、GPU 实例、LOD/远程/移动端 | 推荐混合：hero 用 Blender，批量用 MultiMesh |

- 证据：`docs/shots/13_fish_comparison.png`（同机位、冻结鱼群时钟、12 尾）、`docs/shots/14_slash_comparison.png`（同一姿态的 Blender/程序化刀光+飘带）。
- 鱼 A/B 的可比性做法：两种模式共用同一份鱼轨道参数（半径/速度/相位/深度），截图前 `set_fish_frozen(true)` 冻结时间，避免随机相位导致“看起来不一样”。

---

## 6. 性能与验收证据

| 项 | 结果 | 来源 |
| --- | --- | --- |
| 渲染器 | Intel HD Graphics 6000 · OpenGL 4.1 · GL Compatibility | `docs/perf.json` |
| 分辨率 / vsync | 1280×720 / off | 同上 |
| Blender 模式 | **68.2 FPS**；mean 14.67 ms；P95 **18.74 ms**；P99 20.82 ms；min 42.5 FPS | 同上（180 帧，loadavg 4.65） |
| 程序化模式 | **105.3 FPS**；mean 9.50 ms；P95 **12.78 ms**；P99 17.60 ms；min 49.9 FPS | 同上 |
| Draw calls | 136（含 UI/粒子/灯光假光晕） | 同上 |
| 首次 probe（负载稍低） | Blender 76.2 FPS / P95 15.83 ms；程序化 116.4 / 11.17 ms；DC 136；loadavg 3.66 | 本轮实测 |
| GLB 断言 | **61/61**，失败 0 | `tools/verify_import.gd` |
| Smoke | **35/35**，失败 0，末行 `FX_LAB_SMOKE_OK` | `tools/smoke_fx_lab.gd` |
| Headless 600 帧 | 0 SCRIPT ERROR / ERROR | `tools/verify.sh` |
| 真实 GPU 600 帧 | 0 SCRIPT ERROR / ERROR | 同上 |
| 截图 | 12 张 1280×720 + 2 张标注 A/B（共 14） | `docs/shots/` |
| 视频 | 10.0 s / 1280×720 / 30 fps / 300 帧；MP4 4.7 MB；GIF 7.7 MB | `docs/fx_lab_10s.mp4` / `.gif` |

> 性能口径：真实 GPU 窗口、vsync off、`Engine.max_fps=0`、30 帧预热、180 帧采样；采样时每 20 帧触发刀光、每 60 帧触发法阵，让特效/拖尾重建进入测量。截图写入磁盘会拉低瞬时 FPS，性能数字只取 probe。

---

## 7. 坑 / 限制（按实际踩坑顺序）

1. **动画名不是动作名**：Blender 动作 `Swim`/`Flutter` 导出后统一变成 `Animation`；Godot 里按 `get_animation_list()[0]` 播放，不要硬编码 `Swim`。
2. **导入默认不循环**：不设 `Animation.LOOP_LINEAR` 时，鱼会在 1.667 s 后逐条停住（实测 12 条只 7 条在播）；smoke 已覆盖。
3. **骨骼局部轴**：鱼骨沿 −Y，`align_roll(+Z)` 后绕局部 Z 旋转才是横向摆尾；不 align_roll 会变成上下摆/滚转。
4. **程序化网格的轴向必须与 GLB 一致**：第一版程序化飘带把长度放在 Z（平铺），在游戏里几乎看不见；改成 −Y 后才与 Blender 飘带可比。
5. **飘带在角色轮廓内会被完全遮住**：最初挂在背后/剑柄内侧，12 张截图里看不到；最终挂到剑柄护手并把飘带旋转 1.35 rad，使其沿剑外侧下垂，才稳定可见。
6. **鱼在水下 + 不透水面 = 不可见**：水 shader 不透明，鱼最初 y=−0.16…−0.4 全部被水面遮住；改为 y≈0.025–0.115（背脊露出水面），同时保留涟漪位置。
7. **法阵菱形坐标写错**：`radius + size` 当成局部偏移，AABB 变成 ±2.633 m；修正为 `size` 后恢复 3×3 m。AABB 断言能直接抓住这类错误。
8. **顶点色必须写线性值**：`FLOAT_COLOR` 里写 sRGB 会在 Godot 里偏亮/偏灰；脚本用 sRGB→linear 后再写入，最终颜色与设计一致。
9. **GL Compatibility 灯光/Glow 不可用**：不要用灯光节点做验收；用 unshaded + 加色贴片。若目标平台是 Forward Mobile，可另做灯光/Glow 版本。
10. **UI 中文字体**：使用 `SystemFont`（PingFang/苹方等）回退，不随项目分发字体；缺字体环境会回退到默认字体。
11. **`--write-movie` 会输出带 PCM 音轨的 AVI**：MP4 转码时加 `-an`；GIF 先 880 px/160 色得到 12 MB，超 8 MB 门槛，最终 800 px/10 fps/128 色 = 7.7 MB。
12. **本机磁盘空间告警**：录制时剩余 5.08 GiB，MovieWriter 打 WARNING；不写入构建，但说明本机空间紧张，长录制前需清理。
13. **GLB 内嵌贴图**：本项目无贴图；若后续加贴图，注意 Godot 会抽成外部 PNG（`embedded_image_handling=1`）与调色板 mipmap 串色（见 GT-S01/提灯管线）。
14. **截图机位**：鱼群相机最初正对 7.1 m 半径的石灯，前景被发光盒挡死；换到两灯之间（半径 8.0、角度 ~13°）后可用。

---

## 8. 复现

```bash
cd godot-blender-fx-lab

# 1) 原创资产（Blender 3.4.1，headless）
/Applications/Blender.app/Contents/MacOS/Blender -b -P blender/build_fx_assets.py

# 2) 导入 + GLB 断言
godot --headless --path . --editor --quit
godot --headless --path . -s tools/verify_import.gd
#   期望 FX_LAB_VERIFY_OK checks=61 failures=0

# 3) 功能冒烟
godot --headless --path . -s tools/smoke_fx_lab.gd
#   期望 FX_LAB_SMOKE_OK checks=35 failures=0

# 4) 启动回归
godot --headless --path . --quit-after 600
godot --path . --resolution 1280x720 --quit-after 600

# 5) 性能
godot --path . --resolution 1280x720 -s tools/probe_fx_lab.gd
#   期望 FX_LAB_PROBE_OK；数字写入 docs/perf.json

# 6) 截图 + 10s 视频/GIF + A/B 图
godot --path . --resolution 1280x720 -s tools/capture_shots.gd
bash tools/build_media.sh

# 7) 全量验收
bash tools/verify.sh
#   期望 FX_LAB_VERIFY_OK
```

---

## 9. 已知限制 / 下一步

- 本机 GL 无真实直射光/Glow/SSAO；若目标机是 Forward+ / Mobile，可补真实灯光与 Bloom，其余 shader 参数可复用。
- 飘带/刀光/法阵的“高质量”目前是风格化加色光效，不是写实体积光/屏幕空间折射。
- 鱼群 12 条 + GLB 骨骼在 30 FPS 门槛内；若同屏 50+ 条，建议直接走 MultiMesh/程序化路径。
- 尚未做独立 QA/美术复评（本任务角色为 game-engineer）；本报告的截图/性能为自测证据，外放前应另派 QA/AD。
- 法阵/刀光的 A/B 形状差异较小，主要差异在拓扑/UV/段数与运行时可塑性；如果需要更强对比，可让程序化版本使用更低段数/更简单符文。

---

## 10. 复用 / 许可

- `tech_refs`：**GT-S01**（Blender 3.4.1 → GLB 导出参数与坑）、**GT-R11**（UV/极坐标/拖尾/时间衰减的 VFX 组织方式）、**GT-R12**（3D 拖尾分层与 A/B 决策）；另参考 `blender-godot-pipeline-test`（apply transforms/Y-up/导入断言/GL 灯光）与 `blender-hb7`（3.4.1 EEVEE 在 Intel 的可用性）。
- 复用方式：管线与验证思路；未复制上述项目代码/资产。
- 所有网格、顶点色、UV、骨骼、动画、着色器、UI、截图、视频：本项目原创，任务 `T-20261213-001`。
- Blender 3.4.1（GPL）、Godot 4.6（MIT）、ffmpeg（LGPL/GPL 按构建）、Pillow（MIT）仅作工具；系统字体只在本机运行时回退，不随项目分发。
- 未使用参考游戏/视频/第三方模型/贴图；无 Tripo/AI 生成资产；无付费插件。
