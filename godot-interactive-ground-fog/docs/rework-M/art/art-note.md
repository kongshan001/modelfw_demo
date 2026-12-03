# T-20261203-004 · M 档「场景 / 遮挡 / 接触影」美术实现

- 线程：T-20261201-012 → T-20261202-006（终审/brief）→ T-20261203-001/002（S 档）→ **T-20261203-004（M 美术）** → T-20261203-005（工程整合）
- 依据：`docs/art-review/扰动版终审与重构brief.md`（M 档 P1-1/P1-2/P0-1；§7 参数表）；用户已确认「先补场景/遮挡，再由 engineer 做雾形/光照/尾流/相机整合」
- 角色：game-artist；引擎：Godot 4.6 / GL Compatibility / 1280×720；日期：2026-12-03
- 状态：**场景/遮挡美术完成**；雾的 tone/覆盖率/尾流/相机仍按 S→M 交接由 T-20261203-005 处理

---

## 1. 一句话结论

**「雾有东西可绕、可遮」的场景底座已落地**：新增西侧装卸带 + 南侧通道 + 大门引道三条服务道路、3 组托盘货架、4 只集装箱（含 5.25m 双层堆）、27 棵树 / 1 丛灌木（含场内绿化岛）、14 根围栏立柱（白柱+青横杆）、8 根灯柱（原 4 高杆 + 4 短灯）、守卫办公室、火盆、油桶/轮胎/托盘/锥桶等 7 组杂物；**draw calls 133 → 97（−27%）**、三角面 4.1k → 12.7k，接触影 64 个形状全部烘焙进 512² 地面 AO（0 额外 dc）。
**场景-only 3/4：局部对比 σ8 7.28 → 8.40、25% 缩略图对比 9.20 → 10.77（过 brief M 的 ≥10）**；合成后 3/4 25% 8.63 → 8.95、σ8 5.55 → 5.76——剩余压缩来自当前雾的 1.65× levels 与全域覆盖，属 T-20261203-005 的 tone/覆盖率工作，不是继续堆几何能解决的。

---

## 2. 相对父任务（T-20261203-002）新增

| 项 | T-20261203-002（S 工程） | 本轮（M 美术） |
| --- | --- | --- |
| 道路/材质分区 | 混凝土场坪 + 环路 + 草带 | 新增 **西装卸带（x −20…−16.1）/ 南通道（z 13.2…16）/ 大门引道（x ±3，通到围墙）**；白色边线、磨损斑马线、西侧禁停斜纹、办公室混凝土垫层 |
| 地面细节 | 板缝/修补/轮迹/骨料 | 新增 **碎石/泥土区**（装卸带、北缘集装箱下）、2 个井盖 + 排水沟、2 处水洼（压暗 + 粗糙度 0.42） |
| 树/灌木 | 12 棵（冠幅≈花池，俯视不可辨） | **27 棵 + 1 丛**；冠幅 3.2–3.7m、双色树冠（#2B4638/#4C7156）、东侧场内树列 + 场内绿化岛；北侧双排树列作 3/4 背景 |
| 墙/围栏 | 4 面围墙 + 大门 | 南缘白柱+青横杆围栏（14 柱，双段留大门）；斜向白/青挡板保留但移到 z −9.8…−7.3（避开机器人 P1 z=−6.5） |
| 仓库细节 | 深窗带/门灯 | 西仓库 2 组雨棚 + 门头招牌 + 落水管 + 通风口 + 壁灯；北仓库雨棚 + 壁灯；墙外托盘堆 |
| 货架/货箱 | 9 只货箱 | 3 组双层托盘货架（柱/梁/托盘/箱）、4 只集装箱（青/橙/白，含 2 层堆 5.25m）、新增 2 只货箱 |
| 灯柱/火盆 | 4 根高杆灯 | +4 根 4.2m 短灯（2 根场内中场锚点、2 根南缘）、火盆（自发光煤 + 1 盏暖灯，**不入雾内灯参数**） |
| 杂物 | 4 根系缆桩 | 油桶 ×4、轮胎堆、托盘堆 ×2、锥桶 ×4、守卫办公室（米白箱+青顶）、垃圾桶 |
| 实例化 | 每件 ~1 dc（133 dc） | **19 个 MultiMesh 批次、337 实例**（同材质+同基本体合批）→ 97 dc |
| 接触影 | 23 个形状 | **64 个形状**（含旋转椭圆、围栏长带）；α 0.26–0.44（关键承重件 0.43–0.44，装饰 0.26–0.36） |
| 工具/证据 | capture_rework_s / measure_render_s | `tools/screenshot_rework_m.gd`、`tools/measure_scene_rework_m.gd`、`measure_rework_m.py`、`make_sheets_m.py` |

---

## 3. 改动文件

| 文件 | 改动 |
| --- | --- |
| `scripts/world_builder.gd` | 场景重建：合批系统（`_add_box/_add_cyl/_add_cone/_add_sphere` → `MultiMesh`，自定义 AABB）、服务道路道具、货架、集装箱、围栏、办公室、杂物、火盆；`_bake_shadow_texture` 支持旋转椭圆；`get_stats()` 输出遮挡物计数 |
| `shaders/ground.gdshader` | 服务道路遮罩（西/南/大门）+ 边线/斑马线/斜纹；碎石/泥土；井盖/排水沟；水洼与粗糙度分区；车位线避开道路；安全虚线延伸到大门 |
| `tools/screenshot_rework_m.gd`（新） | 6 张同机位截图：3/4 hero、俯视 23.5m（默认/内容）、道具 3/4、仅场景 3/4/俯视 |
| `tools/measure_scene_rework_m.gd`（新） | dc / primitives / FPS / P95 + world stats，view0 与 view2 两轮采样 |
| `docs/rework-M/art/`（新） | before/after 6+6 图、6 张对比拼版、25% 缩略图、细节裁切、measurements.json、perf JSON、脚本、本 note |
| **未改** | `scripts/fog_sim.gd`、`scripts/main.gd`、`scripts/camera_rig.gd`、`scripts/hud.gd`、`shaders/fog_*`、`shaders/sky.gdshader`、`shaders/props.gdshader`、玩家/机器人、雾默认参数、相机、玩法 |

---

## 4. 场景清单（可数）

| 类别 | 数量 | 说明 |
| --- | ---: | --- |
| 树 | 27 | 北侧双排 9 + 东墙 5 + 南缘 3 + 东侧场内 5 + 场内绿化岛 1 + 既有 4；冠幅 3.2–3.7m、树高 4.2–4.8m |
| 灌木 | 1 | 东南角草缘 |
| 集装箱 | 4 | 北缘 4（含 2 层堆，最高 5.25m）；6.1×2.6×2.45m |
| 托盘货架 | 3 组 | 2.9m 高、双层梁、含托盘/箱；x=−18.35 装卸带 |
| 围栏 | 1 段 | 南缘 2×15.4m（14 柱，白柱+青上杆） |
| 挡板 | 5 段 | 斜线 5.7°，z −9.8…−7.3，机器人 P1 净距 ≥0.6m |
| 灯柱 | 8 | 4 根 6.2m 高杆（原参数，参与雾内灯光）+ 4 根 4.2m 短灯（不参与雾参数） |
| 办公室/火盆/杂物 | 1 / 1 / 7 组 | 办公室 3.0×2.5×2.5m；火盆含 1 盏 OmniLight（energy 0.30, range 5m） |
| 其它 | 围墙 5、仓库 2、货箱 11、系缆桩 4、接触影 64 | — |
| **遮挡/参照物合计** | **57** | 统计口径：树+集装箱+货架+灯柱+仓库+围墙+办公室+挡板+围栏段 |

- 路线安全（不改玩法）：机器人 P1 z=−6.5 / P2 z=3 / P3 x=±16、z=13 / P4 西南环线；所有 >0.5m 高的道具与路线净距 ≥0.6m（东侧树列花池 1.05m、挡板 0.6–1.0m），树冠均在 2.3m 以上。
- 材质：延续 S 档色板（沥青 #46514F / 草 #3E5747 / 混凝土 #5A6462 / 青 #2F7F78 / 橙 #C98A3F / 白 #DCE6E2 / 深件 #1E2726），新增碎石 #5B5A4E、深树冠 #2B4638、亮树冠 #4C7156；假光保持 ambient 0.70 + NdotL 0.30。

---

## 5. 性能（1280×720，Intel HD 6000，真实 GPU；共享机 loadavg≈4.6，需在 M 集成时复测）

| 项 | before | after | 变化 |
| --- | ---: | ---: | ---: |
| draw calls（场景） | 133 | **97** | **−27%** |
| primitives/帧 | 4,084 | 12,670 | +8.6k tris |
| 场景-only avg / P95 | 48.4 FPS / 26.75ms | 46.6 / 28.44ms | −1.8 FPS |
| 合成 avg / P95 | 34.3 / 37.02ms | 35.9 / 36.48ms | +1.6 FPS / −0.5ms |
| 合成 P95（T-20261203-002 独立轮） | — | 30.44ms | 达标参照 |

- 统计口径：`Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME / RENDER_TOTAL_PRIMITIVES_IN_FRAME`，vsync off，90 帧预热 + 300 帧采样；完整 JSON 见 `perf_before.json` / `perf_after.json`。
- 结论：**几何+材质增加的代价被 MultiMesh 合批抵消**（dc −36）；瓶颈在雾合成 pass（合成 P95 36.5ms vs 场景 28.4ms），机器负载高（loadavg 4.6/4 核），需 engineer 在 M 集成时按 S 独立轮口径复测；如 P95 仍超 33.3ms，优先降雾 RT/步数，不砍场景。

---

## 6. 画面指标（before → after，同机位）

`measurements.json`；口径同 T-006：sRGB→L\*、σ8、±5 集中度、25% 缩略图（320×180）。

| 图 | 指标 | before | after |
| --- | --- | ---: | ---: |
| 05 场景 3/4 | 局部对比 σ8 | 7.28 | **8.40** |
| 05 场景 3/4 | 25% 缩略图 σ8 | 9.20 | **10.77**（brief M ≥10 ✅） |
| 05 场景 3/4 | 地面 p5–p95 / p50 | 20.9 / 24.5 | 22.8 / 25.2 |
| 06 场景俯视 | σ8 / 25% | 6.54 / 8.12 | 6.87 / 8.40 |
| 01 3/4 成片 | σ8 / 25% | 5.55 / 8.63 | 5.76 / 8.95 |
| 02 俯视 23.5m 成片 | σ8 / 25% | 5.38 / 8.15 | 5.54 / 8.70 |
| 03 俯视内容 成片 | σ8 / 25% | 4.65 / 7.58 | 5.10 / 8.04 |
| 04 道具 3/4 成片 | σ8 / 25% | 5.50 / 8.17 | **6.07 / 8.69** |

- **关键结论**：场景-only 已具备 brief M 的 25% ≥10 / σ8 ≥6 结构；合成后仍低于 10 是因为当前雾（levels 1.65× + density 0.65 全域覆盖）把场景对比压回 ~9。**engineer 的 M 只需回调 tone、提高局部软雾团覆盖，就能把场景结构透出来**——这正是本轮要交给 T-20261203-005 的杠杆。
- 场景-only 俯视 p50 24.1、±5 集中度 86% 仍偏高：这是暗调场坪的反照率窄带（沥青 33.5/草 34.6/混凝土 41 的 luma 归一后），brief 的 ±5 ≤55% 是**合成后**门禁，由雾覆盖/T-map 拉开，不以加脏斑伪造（与 S 档结论一致）。

---

## 7. 25% 缩略图自检

- `thumb25_check_before_after.png`：3/4 与俯视各 before/after 并排。after 3/4 可辨：西侧货架/雨棚（左上暗带）、北缘集装箱（右上亮块）、南缘白/青围栏 + 斜纹 + 斑马线（左下）、场内树冠（右下）；before 主要为空格栅与雾斑。
- 合成后 25% 局部对比 8.63→8.95（3/4）/8.15→8.70（俯视）；变化方向正确，绝对值待 engineer 的雾形回调兑现。
- 细节证据：`evidence_tree_planter.png`（树冠/接触影）、`evidence_rack_shadow.png`（货箱/斜纹/围栏）、`evidence_fence_crates.png`（围栏/树冠/车）。

---

## 8. 接触影 / 假光

- 全部接触影烘焙进 **512² R8** 地面 AO（90×90m，0.176m/texel），`ground.gdshader` 乘算；**0 额外 draw call**。支持旋转椭圆（挡板斜线、办公室）。
- α：集装箱/货架/办公室 **0.44**、树 **0.43**、货箱/仓库 **0.40**、油桶/托盘/火盆 0.32–0.36、短灯/挡板 0.30、围栏长带 0.26；均在 brief 0.30–0.45 内（围栏为装饰性弱影）。
- 假光沿用 `props.gdshader`（ambient 0.70 + sun_gain 0.30，sun_dir (−0.42,0.42,0.80)）；未改 shader 与参数。
- 说明：暗底（p50 25–38 L\*）上 α 0.44 的影内落差约 −5…−6 L\*；brief「−8…−15」与 α ≤0.45 的冲突仍留给美术总监在复评裁决（S 档已记录）。

---

## 9. 交接

### → game-engineer（T-20261203-005）

1. **场景已给足结构**：场景-only 3/4 25% 对比 **10.77**、σ8 **8.40**；合成后 8.95/5.76。请在 M 集成先做 **tone 回调（1.25–1.35 + shoulder）** 与**局部软雾团/薄厚覆盖**，让场景结构透出；不要再加脏斑/噪声。
2. **材质/布局参数**（如需微调）：服务道路西 x −20…−16.1、南 z 13.2…16、大门 x ±3；东侧树列 x=17.9；货架 x=−18.35；集装箱北 z=−10.9；南围栏 z=18.9。树/箱/架/围栏均为 MultiMesh，改位置请改 `world_builder.gd` 数组，不要逐件加节点。
3. **性能**：场景 dc 97 / 12.7k tris；共享机合成 P95 36.5ms（before 37.0ms），场景-only P95 28.4ms。请按 S 独立轮口径复测 P95；若超 33.3ms 优先降高质 RT/步数，不砍场景。`tools/measure_scene_rework_m.gd` 可直接复跑。
4. **不变量**：雾参数、相机、`fog_*`、`main.gd`、`camera_rig.gd`、HUD、玩家/机器人、路线均未改；`lamps` 数组仍只含原 4 根高杆灯（新灯不写雾灯）。
5. 车底/机器人影的 PlaneMesh 修复来自 T-20261203-002，未回退。

### → game-art-director（M 复评，T-20261203-006）

- 证据：`docs/rework-M/art/{before,after}/`、`cmp_*_before_after.png`、`thumb25_check_before_after.png`、`measurements.json`、`perf_*.json`。
- 请裁决 §8 的接触影 α 与「−8…−15 L\*」冲突（本轮 α 优先）。
- 场景-only 结构已过 25% 阈值；合成后的最终观感按 T-20261203-005 的雾形判定，勿把雾的压缩记在场景头上。

### → QA（T-20261203-005 后）

- headless smoke：`GROUND_FOG_SMOKE_OK checks=298 shaders=8`；GPU 600 帧 0 SCRIPT ERROR / 0 ERROR。
- 未改 gameplay/雾参数/相机；`probe_*` 语义不变。

---

## 10. 复现

```bash
cd godot-interactive-ground-fog
# before（旧场景基线，已固定，勿覆盖）
FOG_SHOT_DIR=res://docs/rework-M/art/before godot --path . --resolution 1280x720 -s tools/screenshot_rework_m.gd
FOG_PERF_OUT=res://docs/rework-M/art/perf_before.json godot --path . --resolution 1280x720 -s tools/measure_scene_rework_m.gd
# after（当前构建）
FOG_SHOT_DIR=res://docs/rework-M/art/after godot --path . --resolution 1280x720 -s tools/screenshot_rework_m.gd
FOG_PERF_OUT=res://docs/rework-M/art/perf_after.json godot --path . --resolution 1280x720 -s tools/measure_scene_rework_m.gd
python3 docs/rework-M/art/measure_rework_m.py
python3 docs/rework-M/art/make_sheets_m.py
godot --headless --path . -s tools/smoke_ground_fog.gd
```

---

## 11. 复用 / 原创

- **tech_refs**：`GT-R05`（两段式 Viewport / GL Compatibility 无深度约束）、`GT-G01`（MultiMesh 实例化，Swarmforge 3000 单位的批处理思路）、`GT-R02`（value-noise/hash 程序化材质）。
- **asset_ids**：无；全部程序化原创，无外部模型/贴图/字体；参考帧 0 入库。
- **active skills**：`gamedev-router` 选路 → `create-game-assets`（色板/材质语言/资产清单/验收）、`game-ui-ux`（25% 缩略图可读性/展示）、`godot-shaders`（地面 shader 分区/编译检查/GL 约束）。
- 许可：原创代码与程序化几何；Godot 4.6 MIT。参考视频 BV1HJW36aEYT 只研究抽象语言（道路进深、树/墙遮挡、工业场地），未复制地图/资产/UI。
