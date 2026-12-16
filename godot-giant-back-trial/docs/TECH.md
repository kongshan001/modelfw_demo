# TECH · 《眠岳脊行》最小 3D 美术原型（Godot 4.6 GL Compatibility）

> 任务：T-20261216-004（父线程 T-20261216-003 工作流试验）。复用门禁：`tech_refs = GT-T01（技能路由/任务交付）、GT-R17（Godot GL 十层光照 fallback）`；
> `asset_ids = kaykit-rogue-hooded（CC0）、foliage-tree-chunju / foliage-rock-taiyan / foliage-bush-xiuqiu（项目原创）`。
> 运行：`godot --path godot-giant-back-trial`；验收：`bash godot-giant-back-trial/tools/verify.sh`。

## 1. 版本与路径差异（如实记录）

| 项 | 参考视频 | 本次试验 | 说明 |
| --- | --- | --- | --- |
| 引擎 | Godot **4.8**（Ultra 预设，独立导出包） | **Godot 4.6.stable**（本机唯一） | 未用 4.7-only 的 `AreaLight3D`；未用 4.8+ 的 `Trail3D` |
| 渲染器 | Ultra（Forward+ / Vulkan） | **GL Compatibility**（OpenGL 4.1） | 无 SDFGI / 体积雾 / SSAO；直射光在本机不可用（见 §3） |
| 硬件 | RTX 3060 Ti / 16 GB | Intel HD Graphics 6000 | 视频 1080p 60fps；本次目标 1280×720 ≥30fps（实测 64–73 FPS） |
| 引擎选型对比 | UE 5.9 Lumen vs Godot 4.8 | **跳过**（本机无 UE） | 沿用「Godot 4.6 GL Compatibility」结论，口径意识写进 `docs/perf.json` |
| 模型 | Tripo 5 资产 + 自动绑骨 + 3 动作 | **0 次 Tripo 调用**（余额 25 credits ¥1.75 < 单次 40 credits） | 复用 KayKit Rogue_Hooded（CC0，76 动画）+ 程序化几何 |
| 贴图/叶卡 | 2D 出图 6 套 | PIL/NumPy 程序化 4+2（另加云海），v1→v2 两版 | 无外部 2D 额度/工具；无 AI 出图 |
| 迭代 | 6 轮持续模式 | **2 轮**受控迭代（r01→r02）+ 概念三选一 | 见 `docs/迭代记录.md` |

## 2. 架构与文件

```text
godot-giant-back-trial/
├─ project.godot                 Godot 4.6 / gl_compatibility / 1280×720 / vsync 0
├─ scenes/main.tscn              仅挂 scripts/main.gd（全部内容程序化构建）
├─ scripts/
│  ├─ main.gd                    环境/天空/后处理/HUD/机位/迭代预设/概念 grade/autoplay/状态 API
│  ├─ world.gd                   地形/骨廊/栈道/火塘/瀑布/云海/复用 GLB/叶卡/眠光点/角色材质
│  └─ player.gd                  CharacterBody3D：WASD/Shift + Idle/Walking_A/Running_A + 提灯微光 + 程序化回退
├─ shaders/
│  ├─ lighting.gdshaderinc       自算光照公共段（GT-R17 fallback；titan_shade）
│  ├─ lit_surface.gdshader       通用 unshaded 材质（albedo×顶点色×可选贴图 + rim + AO + fog）
│  ├─ lit_foliage.gdshader       复用植被双面 unshaded 材质
│  ├─ terrain.gdshader           地形：苔藓路↔峡谷岩 按坡度混合 + 贴图/平色可切
│  ├─ leaf_card.gdshader         透明叶卡（ALPHA_SCISSOR_THRESHOLD）+ 风摆
│  ├─ waterfall.gdshader         瀑布 UV 滚动 + 边缘淡出
│  ├─ cloud_sea.gdshader         云海平面（横移 + 远处融雾）
│  ├─ emissive.gdshader          加法自发光（眠光点/火晕/光池/提灯；软球 soft_sphere / 径向 radial_fade）
│  ├─ sky.gdshader               夜空渐变 + 星点 + 月盘（A/B/C grade 用 uniform）
│  └─ post_grade.gdshader        CanvasLayer 屏幕后处理（饱和/对比/冷暖/暗角）
├─ assets/shared/                复用 game-assets：kaykit-rogue-hooded / kaykit-rogue / foliage-{tree-chunju,rock-taiyan,bush-xiuqiu}
├─ assets/textures/              程序化贴图：moss_path / canyon_rock / ancient_bark / waterfall / cloud_sea
│                                + v2：moss_path_v2 / canyon_rock_v2 + 叶卡 leaf_card_red / leaf_card_green
├─ tools/
│  ├─ gen_textures.py            程序化贴图/叶卡/概念板/色板（固定种子）
│  ├─ smoke_giant_back.gd        headless smoke（125 checks）
│  ├─ screenshot_giant_back.gd   真实 GPU 12 张 1280×720 截图矩阵
│  ├─ perf_giant_back.gd         真实 GPU 性能（写 docs/perf.json）
│  ├─ make_report_images.py      25% contact sheet + r01/r02 像素差
│  ├─ build_media.sh             AVI → 12s MP4 + GIF（≤8MB）
│  └─ verify.sh                  一键验收
├─ docs/                         TRIAL_REPORT / TECH / 迭代记录 / 概念brief / 复刻来源与效果对照 / perf.json / shots/
├─ media/giant-back-trial-12s.{mp4,gif}
├─ README.md / CREDITS.md
```

## 3. 渲染管线（GT-R17 fallback，本机必需）

**问题（已验证先例 GT-R17）**：本机 Intel HD 6000 + GL Compatibility 下 `DirectionalLight3D` / `OmniLight3D` 对 `StandardMaterial3D` 与自写 `light()` 不产生可测直射照明，`Environment.ssao_enabled` 无效；`Environment.glow`、`shader_type sky`、ACES、CanvasLayer `hint_screen_texture` 可用。

**做法**：
1. **世界材质全部 unshaded**，在 fragment 用 `lighting.gdshaderinc::titan_shade(base, n, world_pos, ao, rim_mul, cam_pos)` 自算：
   `ambient(hemisphere) + top + sun·max(N·L) + fill·max(N·L) + ground bounce + rim(Fresnel) + AO(顶点/颜色 alpha) + 距离雾`。
   `CAMERA_POSITION_WORLD` 是 fragment 内建，必须由调用方传入函数（4.6 用户函数内不可直接引用）。
2. **天空**：`sky.gdshader`（渐变 + 格点圆点星 + 月盘）；`Environment.BG_SKY`、ambient disabled。
3. **色调映射/辉光**：`TONE_MAPPER_ACES` + `Environment.glow`（HDR 阈值 1.0；休眠点/火焰/瀑布亮度 >1 触发）。
4. **后处理**：CanvasLayer(1) 全屏 ColorRect + `post_grade.gdshader`（`hint_screen_texture`）；UI 在 CanvasLayer(2)。
5. **雾**：所有自算材质内做 `1-exp(-d²·dist²)` 距离雾；**无体积雾**（GL 不支持）→ 以半透明云海平面 + 距离雾近似。
6. **规范引擎灯仍保留**：火塘 `OmniLight3D`、角色提灯 `OmniLight3D` 作为换机/换驱动复测入口，本机视觉不依赖（smoke 仍检查其存在）。
7. **AO**：地形在顶点 `COLOR.a` 烘焙（坡度 + 墙脚），`titan_shade` 内 `mix(1, ao, 0.85)`。

### 3.1 光照参数（B 方案默认 ∕ 迭代差异）

- 默认（r02，`ITERATION_DEFS[2]["state"]`）：`sun_dir (0.28,0.52,-0.62)`、`sun_color #99BDFF`、`sun_energy 0.58`、`fill_dir (-0.50,0.35,0.45)`、`fill_color #FF994D`、`fill_energy 0.38`、`ambient_energy 0.50`、`ambient_sky (0.26,0.40,0.64)`、`ambient_ground (0.10,0.13,0.20)`、`top_energy 0.15`、`rim_strength 0.65`、`rim_power 3.0`、`fog_density 0.016`、`fog_color (0.10,0.17,0.30)`、ACES exposure 1.05、glow 0.85。
- r01 与 r02 差异见 `docs/迭代记录.md`（雾 0.023→0.016、sun 0.42→0.58、ambient 0.54→0.50、moss_gain 1.60→1.30、rock_gain 1.75→1.45、地形 UV 0.17→0.24、骨廊 emission 0→0.085、rim 0.75→1.0、叶卡 44/34→64/56、星点 110→150、v1→v2 贴图等）。

## 4. 场景构成（全部可数，smoke 校验）

| 元素 | 实现 | 数量/参数 |
| --- | --- | --- |
| 地形 `Terrain` | 高度函数 `height_at(x,z)`：中央走廊平缓、两侧峡谷壁/眠岳皮肤褶皱、`z<-10.4` 断崖下切给瀑布 | 84×76 格 = **12,768 tris**，顶点色烘焙 AO；`ConcavePolygonShape3D`（`backface_collision=true`）挂在 `TerrainBody` |
| 骨廊 `RibCorridor` | 程序化管状 ArrayMesh：3 道二次贝塞尔肋骨拱 + 5 根侧肋；`_add_tube` 7/6 边；顶点色骨白 + AO | **8 根**；`rib_mat` rim 1.0 + emission 0.085（r02） |
| 栈道 `Walkway` | BoxMesh→ArrayMesh（木板 + 木桩），材质 `wood_mat`（ancient_bark 贴图 gain 2.6） | **22 板 + 14 桩** |
| 火塘 `Campfire` | 7 石圈 + 4 柴 + 外/内焰（加法球）+ 光晕球（soft_sphere）+ 地面光池（radial_fade）+ OmniLight3D | 可见组 5 件；`world.update()` 火焰跳动/光晕呼吸 |
| 瀑布 `Waterfall` | `QuadMesh 5.6×9.4`，waterfall 贴图 `UV.y += TIME*0.62`，边缘淡出；底部加法水雾球 | 1 面 + 1 雾 |
| 云海 `CloudSea` | `PlaneMesh 220×220` @ y=-5.9，cloud_sea 贴图横移 + 低饱和 + 融雾 | 1 面 |
| 复用树/岩/灌木 | `game-assets` GLB 实例化 → 逐 surface 用 `lit_foliage` 重材质（源 `StandardMaterial3D.albedo_color` × 夜景冷调） | **树 10 / 岩 12 / 灌木 6** |
| 透明叶卡 | 十字面片 ArrayMesh + `leaf_card` shader（`ALPHA_SCISSOR_THRESHOLD 0.42`，双面，风摆）→ MultiMesh | **红 64 / 青 56** 实例（r02） |
| 眠光点 | 小球 MultiMesh + `emissive` 加法（青/琥珀按世界坐标哈希混色，pulse 0.35） | **150** 实例（r02） |
| 主角 小守灯 | `kaykit-rogue-hooded/Rogue_Hooded.glb`（CC0）缩放 0.78，隐藏武器节点；AnimationPlayer `Idle` / `Walking_A` / `Running_A`；身侧灯芯+光晕+OmniLight3D；缺图回退 `_procedural_fallback()` | CharacterBody3D + capsule（r0.32/h1.25），走 2.9 / 跑 5.2 m/s，崖边 z ≥ -9.55 护栏 |
| HUD | CanvasLayer(2)：标题面板（SystemFont 中文）、操作提示、机位/迭代标签（`H 隐藏 / C 切机位 / 1·2·3 迭代`） | 全部中文；H 可隐藏 |

## 5. 材质/贴图资产（原创程序化）

`tools/gen_textures.py`（固定种子，可重跑）生成：
- 无缝（FFT 频域滤波天然周期）：`moss_path`、`canyon_rock`、`ancient_bark`、`waterfall`、`cloud_sea`，512²；v2：`moss_path_v2`、`canyon_rock_v2`，512²。
- 透明叶卡：`leaf_card_red`、`leaf_card_green`，256² RGBA（叶形多边形 + 枝条 + 叶脉；深底预览 `docs/shots/preview_leaf_card_*.jpg`）。
- 自绘概念板 `docs/shots/concept_board_B.png`（1280×720）+ 色板 `palette_B.png`。
- 2×2 平铺预览 `docs/shots/tex_*_2x2.png` 用于检查接缝。

**使用位置**：moss/rock → `terrain.gdshader`（坡度 `smoothstep(0.10,0.40,1-N.y)` 混合，r01 用 v1 / r02 用 v2）；ancient_bark → 栈道 + 柴堆；waterfall → 瀑布；cloud_sea → 云海；leaf_card_* → MultiMesh 叶卡；sleep-light → emissive。

## 6. 迭代 / 概念 grade / 图层开关 API（`main.gd` / `world.gd`）

- `apply_iteration(0|1|2)`：切贴图版本、叶卡可见数、星点数、雾、光照、后处理（数值表在 `main.gd::_build_states()`）。
- `apply_grade("A"|"B"|"C")`：在 blockout 上换天空/光照/雾/后处理（概念三选一）。
- `set_layer(key,on)`：`textures` / `fog` / `leaf_cards` / `stars` / `fire` / `cloud` / `waterfall`（world）；`post`（main：`grade_rect.visible`）。
- `set_camera(name, snap)`：`follow` / `fire` / `ribs` / `wide` / `ledge`。
- `get_state()`：给 smoke/工具读取计数、GPU、方法、图层、机位、玩家位置等。
- `start_autoplay()`：12s 脚本化跑图（`-- --autoplay`）；时间线：0–1.7s 火塘近景 → 2.2–6.3s 步行 → 6.3–7.15s 奔跑 → 7.15–9.4s 崖边停 → 9.4–12s 断崖回望。

## 7. 验证与性能（实测）

| 项 | 命令 | 结果 |
| --- | --- | --- |
| 导入 | `godot --headless --path godot-giant-back-trial --editor --quit` | exit 0，0 ERROR |
| headless 600 帧 | `godot --headless --path godot-giant-back-trial --quit-after 600` | exit 0，`SCRIPT ERROR / SHADER ERROR / ^ERROR` 0 |
| smoke | `godot --headless --path godot-giant-back-trial -s tools/smoke_giant_back.gd` | **`GIANT_BACK_SMOKE_OK checks=125 failures=0`** |
| 截图 | `godot --path godot-giant-back-trial --resolution 1280x720 --fixed-fps 60 -s tools/screenshot_giant_back.gd` | `GIANT_BACK_SHOTS_OK count=12`（12×1280×720 + contact sheet） |
| 性能 | `godot --path godot-giant-back-trial --resolution 1280x720 -s tools/perf_giant_back.gd` | `PERF_GIANT_BACK_OK`（见下表） |
| 12s 视频 | `godot --path godot-giant-back-trial --resolution 1280x720 --fixed-fps 30 --write-movie /tmp/giant_back.avi --quit-after 360 -- --autoplay` → `bash tools/build_media.sh /tmp/giant_back.avi` | MP4 12.0s / 15.8MB；GIF 12.0s / 5.7MB（≤8MB） |

### 性能（`docs/perf.json`；Intel HD 6000 / GL Compatibility / 1280×720 SubViewport / vsync off / 预热 60 + 采样 300 帧 / loadavg 2.14）

| 用例 | avg FPS | avg ms | P95 ms | P99 ms | max ms | dc | tris | objects |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| r02_follow（默认游玩视图 + HUD） | **67.0** | 14.92 | 17.57 | 20.79 | 30.14 | 212 | 126,175 | 474 |
| r02_fire（火塘近景） | **64.3** | 15.54 | 18.57 | 26.19 | 75.38 | 177 | 112,183 | 445 |
| r02_ribs（眠岳骨廊） | **70.5** | 14.19 | 18.73 | 21.03 | 27.37 | 97 | 71,001 | 365 |
| r02_ledge（断崖回望） | **72.6** | 13.78 | 17.93 | 26.08 | 81.92 | 58 | 41,865 | 326 |
| r01_follow（迭代前参考，不计通过线） | 59.1 | 16.91 | 19.63 | 27.35 | 36.63 | 212 | 124,087 | 474 |

通过线：avg ≥30 FPS 且 P95 ≤33.3ms（4/4 通过；目标 30fps+ 大幅超出，但**不承诺 60fps**——P99 20.8–26.2ms，偶发 max 75–82ms 抖帧）。

## 8. 已知限制 / 坑

1. **GL 直射光不可用**：所有世界材质必须走自算光照，新增材质若忘挂 `lighting.gdshaderinc` 在本机会显得“无光/平”。规范 `OmniLight3D` 已保留但仍不可见光。
2. **无体积雾/SSAO/SDFGI**：雾是 shader 内距离雾；云海是半透明平面（观感仍偏“水面”）。
3. **地形 winding**：Godot 正面朝上的 winding 为 `cross(b-a,c-a) = -Y`（本项目踩坑：先写反 → 背面剔除 + 三角碰撞单向漏人）。现已修正 winding 并设 `ConcavePolygonShape3D.backface_collision = true`。
4. **SurfaceTool + `add_index`**：先 `add_vertex` 全部顶点后 `add_index` 可行；颜色/UV 用 `set_color/set_uv` 随顶点写入。
5. **`CAMERA_POSITION_WORLD` 不能在用户函数里直接用**（4.6 dummy/GL 编译报 Unknown identifier），必须作为参数传入。
6. **`get_shader_parameter` 只返回 set 过的值**（不是 shader 默认值）；smoke 里读取前需显式 set（`scroll_speed` 已在 `world.gd` 显式设置）。
7. **`emissive` 加法球边缘**：需 `soft_sphere`（按 N·V 淡出）否则看到球壳边界；平面用 `radial_fade`。
8. **`import_asset.py import --id <font>`** 会 `KeyError: 'files'`（字体 manifest 条目无 `files` 字段）——属于**既有工具问题**，本次未改；HUD 改用 `SystemFont`（PingFang SC / Hiragino / YaHei 回退），不引入字体文件。
9. 复用 KayKit Rogue_Hooded 在 `docs/shots` 里看起来偏“Q 版”；放 0.78 倍 + 越肩机位可读；不是原创角色建模（属复用资产）。
10. 主角朝向/移动在世界轴上进行（相机固定朝 -Z 跟随），不是完整相机相对控制；崖边仅有 z ≥ -9.55 的临时护栏（无物理墙）。
11. `docs/shots/` 与 `media/` 已加 `.gdignore` 避免 Godot 把截图/媒体当资源导入。

## 9. 复用 / 新做

| 类别 | 内容 | 来源 |
| --- | --- | --- |
| 复用（tech） | GT-R17：unshaded 自算光照 + sky shader + ACES/glow + screen-texture 后处理 + shader 距离雾；GT-T01：路由/验收/README 媒体门禁 | `game-tech/SOLUTIONS/rendering/R17-...md`、`tools/T01-...md` |
| 复用（资产，0 元） | `kaykit-rogue-hooded`（主角，CC0）、`kaykit-rogue`（保留缺图回退/同骨架）、`foliage-tree-chunju` / `foliage-rock-taiyan` / `foliage-bush-xiuqiu`（项目原创） | `game-assets/MANIFEST.json` |
| 新做 | 原创概念《眠岳脊行》+ 概念板/色板；地形高度函数与网格；骨廊/栈道/火塘/瀑布/云海/叶卡/眠光点程序化几何；10 个 shader；程序化贴图 4+2+云海（v1/v2）；主角提灯微光/程序化回退；WASD 角色/相机/HUD/autoplay/迭代系统；全部工具与文档 | 本任务 |
