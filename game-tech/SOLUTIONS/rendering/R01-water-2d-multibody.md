# GT-R01 · 2D 海 / 河 / 湖 / 积水共用 1 个水面 Shader

- 领域：rendering · 2D 水体
- 引擎/版本：Godot 4.6 stable · GL Compatibility · 1280×720 / 1920×1080
- 来源任务：T-20261126-001（基础，done）→ T-20261126-004（美术诊断，done）→ T-20261126-005（视觉整改，done）→ T-20261126-006（QA，**failed**）→ T-20261126-007（复评，**queued**）
- 状态：**已实现；独立 QA/复评未闭环**（不能宣称视觉已放行）
- 适用：俯视/等轴 2D 像素地图，需要海、河、湖、雨后积水共用一张水面，且不想为每种水体加网格/相机/Viewport。
- 不适用：需要真实反射/折射/体积水的 3D 场景；需要逐像素岸线精度的写实水面。

## 1. 问题

一张 2D 地图上有多种水体：海域贴边、河流窄长、内陆湖封闭、雨后低洼积水。常见做法是每种水体一个 shader/网格/动画，draw call 和参数维护都翻倍；岸线、深度、泡沫容易互相错位。

## 2. 方案 / 公式 / 参数

### 2.1 数据层：80×45 的“水体栅格”

- 世界按 **16px 格**采样；地图约 80×45 格（1280×720）。
- `mask.png`：R 硬水 / G 覆盖率 / B 桥面 / A 255；`puddle_mask.png`：R 低洼硬格 / G 覆盖率。
- 对“水体格 ∪ 桥下水体格”做 **2-Pass 8 邻域倒角距离变换**（陆地/桥外为 0 种子）：

```text
正向：d = min(d, left+1, up+1, up_left+1.41421356, up_right+1.41421356)
反向：d = min(d, right+1, down+1, down_right+1.41421356, down_left+1.41421356)
```

- 输出：`depth.R = 1 - exp(-d / 3.2)`（展示水深，浅水缓、深水趋近 1）；`depth.G = d / 16`（距岸格数，shader ×16 还原）。积水用同一算法，种子换成低洼格，`falloff = 1.8`。
- 4×4 合成用例验证斜向权重：挖掉左上角一格后 `(2,2)` 水深为 **1.414** 而不是 1。
- 数据纹理：`mask/depth/category/flow/puddle_mask/puddle_depth`（均 80×45），`meta.json` 存类别统计与全部 SHA-256；`rebuild_pipeline()` 哈希稳定时 `reproducible=true`。

### 2.2 分类：零分配 BFS

- `_comp/_queue/统计数组` 按总格数一次性 `resize`；遍历期间不 new Array/Dictionary/lambda。
- 8 邻域 BFS；每个连通分量统计：是否触边、面积、包围盒、`avg_width = area / max(bbox_w,bbox_h)`、最大水深、PCA 主轴。
- 分类规则：

```text
if not touches_border:  lake
elif avg_width < 9.5:   river
else:                   sea
```

- 当前地图：海域 888 格（68%，最大水深 18.56）、河流 210（16%，4.00）、内陆湖 216（16%，6.00）、低洼积水 88。桥面挖掉 57 个 16px 格，但 mask.A 保留桥下水体，河流仍是 1 个连通分量（smoke 断言水体数 = 3，不是 4）。
- 流向：海 = `normalize(Vec2(1,0.16) - 0.55·∇d)`；河 = PCA 主轴取下游；湖/积水 = 0。

### 2.3 表现层：一个 ColorRect + 一个 shader

- 色板用 **sRGB Color8** 传入 `source_color` uniform（不要在 shader 常量里直接写 sRGB）。
- 海：`#74B0A1 / #66ABA6 / #4A7F85 / #356F77 / #30565C`，断点 2.5/4.5/8/12 格；河：`#87BAA2 / #5D9581 / #3A7264 / #24524A / #12332E`，断点 0.45/1.0/1.7/2.8 格；湖：`#6FA28A / #4A806F / #2D5B52 / #1B3F3D`，断点 0.8/1.8/3.2 格；积水：`#5C7268 / #334C4A`。
- 透沙：`seabed_ratio(dc)` = 0.55/0.40/0.18/0.10/0（0.75/1.75/3.5/5/6.5 格）；浅水混入 `#C9B57E`（0.18）与暖沙，深水 0。
- 折射：`refr_px = 1.5 × (1 - smoothstep(0.5, 4.5, dc))`，4.5 格归零；UV 结果 snap 到 2px 世界块。
- 焦散（T-005）：2 octave Voronoi，主 56 world px、次 23 px（次权重 0.50）；`tq = floor(u_time*8)/8`；窗口 `smoothstep(0.20,0.60,dc)*(1-smoothstep(3.4,4.2,dc))`，窗口外跳过 Voronoi；湖/积水 `caustic=0`。
- 双波前白沫（T-005）：cycle 0.18、相位差 0.5、front 3.6→1.2 格、宽 0.50 格、振幅 1.0/0.65、`sin²` 包络；河 ×0.35，湖 0；白芯 `#F4FAEE`（近白但不触发全通道 >245），青沫 `mix(#9CCDBD,#2B4A45,0.28)`。
- 岸线/湿沙/倒影用**静态 sprite 图层**（不是额外水面网格）：水线暗线、白芯/青沫、湿沙 4–5 base px、桥/船/礁石/芦苇倒影；水面绘制节点仍为 **1**。
- 雨：全屏单层雨丝 + 水面 10px 世界网格涟漪 + 陆地冷色雨雾；`u_rain` gate。
- 调试视图：水体掩码 / 水深 / 类别 / 岸线；进入时隐藏前景桥与芦苇。

## 3. 参考实现

| 文件 | 作用 |
| --- | --- |
| [`godot-water-shader/scripts/water_pipeline.gd`](../../../godot-water-shader/scripts/water_pipeline.gd) | 16px mask、2-pass 水深、零分配 BFS、分类/流向、数据图与 meta |
| [`godot-water-shader/scripts/water_controller.gd`](../../../godot-water-shader/scripts/water_controller.gd) | 色板/参数/调试视图/HUD 接线 |
| [`godot-water-shader/shaders/water_surface.gdshader`](../../../godot-water-shader/shaders/water_surface.gdshader) | 单水面：色阶/透沙/折射/焦散/双波前/雨/调试 |
| [`godot-water-shader/scripts/pixel_art.gd`](../../../godot-water-shader/scripts/pixel_art.gd) | 程序化地面、岸线覆盖、静态倒影、芦苇 |
| [`godot-water-shader/tools/smoke_water_shader.gd`](../../../godot-water-shader/tools/smoke_water_shader.gd) | 151 项 smoke；可复现哈希 |
| [`godot-water-shader/docs/TECH.md`](../../../godot-water-shader/docs/TECH.md) | §3–§5 数据/公式/参数；§9 性能；§12 视觉整改 |
| [`godot-water-shader/docs/art-review-T-20261126-004.md`](../../../godot-water-shader/docs/art-review-T-20261126-004.md) | 11 条根因与 12 维评分 |

## 4. 性能与证据【事实】

| 场景 | 平均 FPS | draw calls | 来源 |
| --- | ---: | ---: | --- |
| 1280×720 满雨，隐藏 HUD（T-001） | 172.7（168–178） | 4 | T-20261126-001 / TECH §9 |
| 1280×720 满雨 + HUD | 158.1（157–160） | 67 | 同上 |
| 1920×1080 离屏满雨 | 142.6 | 4 | 同上 |
| 1920×1080 离屏 + HUD | 113.9 | 67 | 同上 |
| 1280×720 默认 HUD（T-005 整改后） | **156.1** | 14（world 11） | T-20261126-005 / TECH §12.9 |
| 1920×1080 默认 HUD（T-005） | **122.7** | 14 | 同上 |
| 1280×720 面板展开 | 116–137 | 75 | 同上 |

- 视觉整改 before → after：海深/浅 L* 42.0/43.2 → **34.1/71.4**；河心 vs 草 ΔL* 1–7 → **12.2**；焦散 9×9 高通 p95 **+1.12 → 4.52 L***，>2 L* 像素 8.3%；湿沙/干沙 **61.6/83.7**；HUD 占屏 18.5% → **16.19%**（T-20261126-004/005）。
- Smoke：`WATER_SHADER_SMOKE_OK checks=151`（T-005）。
- 已知缺口：T-20261126-006 **failed（aborted_tools）**，没有 QA 报告；T-20261126-007 仍 **queued**。因此“整改完成”不等于“已验收”。

## 5. 坑 / 限制

1. **16px 岸线阶梯仍在**：湿沙/泡沫/4px dither 遮掉大部分；8px 栅格需另做预算。
2. **倒影是静态 sprite**：无实时反射/折射；不随相机变化。
3. **分类是启发式**：换地图需重调 `RIVER_MAX_WIDTH`（当前 9.5）；桥下保留水体避免河流被切断。
4. **积水是即时水膜**：无体积积累/排干；雨环、溅水由 `u_rain` gate。
5. **色彩空间**：色板必须用 sRGB Color8 传给 `source_color`，否则整体偏亮/偏灰。
6. **QA 断链**：T-006 失败后没有 retry 就排 T-007，导致“整改完成”被误读；正确顺序是先 retry T-006，再排复评。
7. 水面绘制节点为 1 是 smoke 断言；不要把岸线/倒影 sprite 算成水面网格。

## 6. 复用 checklist

- [ ] 先画 16px mask（硬水/覆盖/桥面/低洼），再跑 2-pass 8 邻域；用 4×4 合成用例验证斜向权重。
- [ ] BFS 分类前统计触边/面积/包围盒/PCA；把分类结果写进 `category.png`，便于调试。
- [ ] 数据图与 `meta.json` 固定种子 + SHA-256；smoke 断言 `reproducible=true`。
- [ ] 色板用 Color8 + `source_color`；浅水必须真的透出沙底，而不是只混一个浅色。
- [ ] 焦散只在浅中水窗口算；湖/积水关闭；窗口外跳过 Voronoi。
- [ ] 泡沫用“覆盖边缘 + 双波前 + 断口”三层，不要一条连续白线。
- [ ] 岸线/湿沙/倒影放静态 sprite 层，保持水面节点 = 1。
- [ ] QA 必须独立重跑同机位 + 25%/4×；P0 全关才签样。

## 7. 许可 / 来源

- 代码/场景/贴图：本项目原创；参考视频只用于机制与视觉语言研究，未复制素材/代码（项目 `CREDITS.md` / TECH 声明）。
- 无第三方运行时依赖；Godot 4.6 MIT。
- 可复用到其他项目；若复用色板/参数，请在目标项目 `CREDITS.md` 注明来源 `game-tech/GT-R01` 与原始任务 T-20261126-005。
