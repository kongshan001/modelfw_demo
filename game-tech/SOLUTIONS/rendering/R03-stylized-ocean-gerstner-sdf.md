# GT-R03 · 风格化海洋：6 层 Gerstner + 岸距 SDF + 湿沙/泡沫

- 领域：rendering · 3D 水面 / 岸线
- 引擎/版本：Godot 4.6 stable · GL Compatibility · 1280×720 / 1920×1080
- 来源任务：T-20261126-010（基础，done）→ T-20261126-021（岸线专项，done）→ T-20261126-011（QA，done）→ T-20261126-012（独立美术复评，done）
- 状态：**已实现；QA/AD 双 REJECT（6.2/10）**——局部整改有效，但整体视觉未过外放门槛
- 适用：低模风格化海岛/海岸；需要一眼可读的浅水沙底、湿沙、泡沫带、昼夜调色；Intel 集显 30fps+。
- 不适用：需要真实平面反射/SSR、流体模拟、写实海水；需要逐像素精确岸线（SDF 假设星形海岸）。

## 1. 问题

低模海洋常见问题：水面是一块均匀蓝色平板；岸线硬切；浅水不透沙；泡沫是一条均匀白线；远景海面边缘露出网格；昼夜只换一个全屏 tint。需要一套“颜色/几何/岸线/泡沫/光照”一致的风格化方案，同时控制 Intel HD 6000 的成本。

## 2. 方案 / 公式 / 参数

### 2.1 海面几何与 6 层波

- 单张环形渐变 LOD 网格：半径 **420 m**，140 环 × 160 段，`r = 0.5 + (R-0.5)·(i/N)^2.2`；约 22.5k 顶点 / 45k 三角形；近岛密、远海疏。
- 6 层波（方向 xz / 振幅 / 波长）：

| # | 方向 xz | 振幅 | 波长 | 作用 |
| --- | --- | ---: | ---: | --- |
| 1 | (1.0, 0.28) | 0.30 | 22 m | 主涌浪 |
| 2 | (0.62, 0.85) | 0.18 | 12 m | 交叉涌 |
| 3 | (-0.35, 1.0) | 0.105 | 7 m | 中频细节 |
| 4 | (0.92, -0.40) | 0.055 | 4 m | 碎浪 |
| 5 | (-0.75, -0.65) | 0.034 | 2.6 m | 细纹 |
| 6 | (0.15, -1.0) | 0.022 | 1.7 m | 高光扰动 |

- `wave_height` 默认 **0.72**（总振幅约 0.5 m）；相速度 `c = sqrt(9.8/k)·0.42·wave_speed`；相位 `f = k(D·p - c·t) + i·1.7`。
- 水平位移 `xz += D·A·0.34·cos(f)`，垂直 `y += A·sin(f)`；近岸阻尼 `smoothstep(0, 2.2, depth)` 防穿沙。
- 解析法线 `n = normalize(vec3(-Σ A·k·Dx·cos f, 1, -Σ A·k·Dz·cos f))`；fragment 再叠两层细节法线（uv ×0.9 / ×2.7，幅度 0.055）。
- 俯视波面明暗：`col *= 0.9 + 0.16·pow(dot(n,sun)/2+0.5, 1.4) + v_crest·0.045`，让俯视也能看到浪的推进。
- CPU 浮力采样 `ocean.get_wave_height_at(x,z)` 使用同一组 6 波；船/筏/鱼与水面一致。

### 2.2 水深与岸距场

- 水深贴图 **512×512 / 180×180 m**；`R = sqrt(depth/12)`（浅水精度更高），线性过滤；深度来自同一高度场（先铺海床，再对礁石局部隆起盖章）。
- 白天色阶（shader uniform）：0–0.9 m `#a8cbb8` 水膜（alpha 0.14–0.2，透真实沙底）；0.4–2.8 m `#3fc4c5 → #1a97b3`；2.8–5.2 m `#1a74a8`；5.2–9 m `#12669d`；泡沫 `#fbffff`；焦散 `#eafff6`。
- 岸距场（T-021）：**1024² / 180×180 m**（0.176 m/px），与水深共用高度场：
  - R：有符号岸距 ±8 m 线性编码（0.5=水线）；
  - G：岸线道具接触/泡沫环掩码；
  - B：沿岸泡沫宽度系数 0.55–1.45；
  - A：沿岸拍岸相位 0–1。
- 水线半径 2048 个角度，对 `base_height` 做 26 次二分，再用极坐标法向修正：`sd = (r0 - r)·(1 + (r0'/r0)²)^-0.5`；海岛范围假设星形。烘焙约 1.5–4 s。
- 水面与地形共用同一张 SDF，泡沫/湿沙/水线暗带不会错位；CPU 侧保留 `field.shore_distance_at(x,z)` 供 smoke/调试。

### 2.3 湿沙、透明浅水、泡沫

- 湿沙总宽约 **3.6–6.0 m**（随 B/A 通道与雨势变化），噪声 ±0.45 m、拍岸 ±0.22 m；干沙 `#ece5d3` → 潮湿 `#d3cbbc` → 湿沙 `#b4ab98` → 水线暗带 `#8e948e`（暗带宽 0.30–0.80 m）。
- 水面 `blend_mix + depth_draw_never`；`alpha = 0.14 + 0.86·smoothstep(0.06,3.9,depth)`，水线附近 `max(alpha,0.18)`；深海 alpha=1。
- 主泡沫带中心 `c0 = 0.32 + 0.45·wfac + run` m，半宽 `h0 = 0.26 + 0.28·wfac + 0.16·lace` m；`swash = 0.20·sin(0.85t+2πφ)+0.08·sin(1.7t+17φ)`，水平进退约 ±0.25 m。
- 第二道白线 `1.55 + 1.20·wfac ± 0.35·sin(0.55t+11φ)` m；第三道 `3.1+1.8·wfac` m；离岸泡沫团 0.9–3.6 m；礁石环用 G 通道。
- 浪尖泡沫 `smoothstep(0.22,0.78,crest)·smoothstep(0.85,1.5,wave_height)·0.7·foam_amount`（默认浪高 0.72 时几乎不出现）。
- 泡沫 alpha `smoothstep(0.10,0.55,foam)·0.98`；主带中心接近不透明，边缘半透明。

### 2.4 光照 / 昼夜 / 接触影

- GL Compatibility + Intel HD 6000 上 DirectionalLight3D 直接光表现不稳定；采用 **unshaded 手绘方向光**：`ndl = dot(N,sun)/2+0.5`，`lit = mix(shade, sunTint, pow(ndl,1.2–1.7))`。
- 真实阴影关闭；软椭圆接触阴影 MultiMesh 1 dc；夜间灯晕为加法 billboard。
- DAY/DUSK/NIGHT 三套调色板按太阳高度混合：`night = smoothstep(0.02,-0.38,elev)`，`dusk = (1-night)·(1-smoothstep(0.10,0.55,elev))`，`day = 1-night-dusk`。
- 夜间灯池在 terrain shader 用 hut/tower 到片元的世界距离叠加暖色，不依赖引擎点光。

## 3. 参考实现

| 文件 | 作用 |
| --- | --- |
| [`godot-stylized-ocean-v2/scripts/ocean.gd`](../../../godot-stylized-ocean-v2/scripts/ocean.gd) | 海面网格、6 波、CPU 浮力 |
| [`godot-stylized-ocean-v2/shaders/water.gdshader`](../../../godot-stylized-ocean-v2/shaders/water.gdshader) | Gerstner、深度色阶、岸距泡沫、焦散、涟漪、昼夜 |
| [`godot-stylized-ocean-v2/scripts/island_field.gd`](../../../godot-stylized-ocean-v2/scripts/island_field.gd) | 高度场、水深/岸距 SDF 烘焙 |
| [`godot-stylized-ocean-v2/shaders/terrain.gdshader`](../../../godot-stylized-ocean-v2/shaders/terrain.gdshader) | 湿沙、沙底、灯池 |
| [`godot-stylized-ocean-v2/tools/probe_stylized_ocean.gd`](../../../godot-stylized-ocean-v2/tools/probe_stylized_ocean.gd) | 720/1080 性能 probe |
| [`godot-stylized-ocean-v2/docs/TECH.md`](../../../godot-stylized-ocean-v2/docs/TECH.md) | §2–§7 公式/参数；§10 性能 |
| [`godot-stylized-ocean-v2/docs/qa-T-20261126-011.md`](../../../godot-stylized-ocean-v2/docs/qa-T-20261126-011.md) | QA P0：太阳闪点/礁石白环 |
| [`godot-stylized-ocean-v2/docs/art-review-final-T-20261126-012.md`](../../../godot-stylized-ocean-v2/docs/art-review-final-T-20261126-012.md) | 6.2/10 REJECT 与量化 |

## 4. 性能与证据【事实】

| 场景 | 视口 | 平均 FPS | draw calls | 来源 |
| --- | --- | ---: | ---: | --- |
| 默认 | 1280×720 | **77.3** | 66 | T-20261126-021 重测 |
| 雨 | 1280×720 | 58.6 | 67 | 同上 |
| UI | 1280×720 | 54.5 | 171 | 同上 |
| 默认 | 1920×1080 | **31.9** | 65 | 同上 |

- 相对 T-010 的代价：浅水透明 alpha + 岸距场/焦散/多层泡沫采样，720p 96 → 77.3，1080p 53.1 → 31.9（仍满足 Intel 30fps+）。
- QA T-011 / AD T-012 失败证据：水面 **0 个 >0.8 亮斑**（参考同区 30s 有 2274 个 >0.65）；礁石白核角覆盖 **50%**（参考 1%）；浅水色 `#78aca2` vs 参考 `#1985ab`；焦散对比 0.049 vs 0.084；最终 **6.2/10 REJECT**。
- 结论：**局部岸线专项有效，但不能抵消全局光照失败**；通过项不能抵消失败项。

## 5. 坑 / 限制

1. **GL Compatibility 方向光不稳定**：本项目改用 unshaded 手绘光；换 Forward+/Mobile 可恢复真实光，但视觉基线会变。
2. **SDF 星形假设**：当前海岸线满足；凹形/多岛海岸需改极坐标/多源 SDF。
3. **透明浅水排序**：`depth_draw_never` 下单网格透明绘制，鱼群/雨滴等透明体可能与水面排序差异。
4. **1080p 只剩 31.9 FPS**：要余量可把水面按半径 48 m 拆成“透明浅水盘 + 不透明深海环”。
5. **泡沫环“甜甜圈”**：G 通道烘焙时已用噪声打斑，shader 还要按噪声刻蚀；否则所有礁石都是完整白环。
6. **太阳闪点**：`p·9/14` 的频率在 45–95 m 机位下是亚像素；需要降低频率或加屏幕空间闪光，否则静态帧不可见。
7. **目标尺寸 + 25% + 角分箱统计**：白环是否变成白点，不能靠肉眼“有点亮”。

## 6. 复用 checklist

- [ ] 先定海岸线高度场，再生成水深 512² 与岸距 SDF 1024²；两者共用同一高度场。
- [ ] 6 层波先按表起步；近岸阻尼 `smoothstep(0,2.2,depth)` 防穿沙。
- [ ] 浅水必须真透沙底（网格延伸到 72 m），不要只混浅色。
- [ ] 湿沙 3.6–6.0 m + 水线暗带 0.3–0.8 m；泡沫三带 + 断口 + 离岸团。
- [ ] 礁石泡沫环用 G 掩码 + 噪声刻蚀，避免完整白环。
- [ ] 光照先在目标机验证 DirectionalLight3D；不行就改手绘方向光 + 接触影。
- [ ] 性能至少报 720/1080 两档 + dc；透明浅水是主要成本。
- [ ] QA 必须统计亮斑/白核/焦散对比，不只截图目检。

## 7. 许可 / 来源

- 代码/场景/贴图/调色：本项目原创；参考视频只用于视觉语言研究，未复制素材/代码。
- Godot 4.6 MIT；无第三方运行库。
- 复用色板/波浪表/SDF 参数时，在目标项目 `CREDITS.md` 注明 `game-tech/GT-R03` 与 T-20261126-021。
