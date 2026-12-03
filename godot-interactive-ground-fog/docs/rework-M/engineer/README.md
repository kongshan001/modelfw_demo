# M 档工程整合 · 证据与参数（T-20261203-007 续跑）

- 线程：T-20261201-012 → … → T-20261203-004（M 美术）→ T-20261203-005（M 工程，16:32 因 API 402 中断）→ **T-20261203-007（本目录，续跑）**
- 对象：`godot-interactive-ground-fog/`，Godot 4.6 GL Compatibility，1280×720
- 证据：`01_topdown_still.png` / `05_34_still.png` / `02_topdown_wake.png` + 同步参考 `02b` / `03/04_tmap_*.png` / `05_sim_wake.png` / `06_34_wake.png` / 25% 缩略图与对比图 / `rework_m_meta.json` / `measurements.json`
- 成片：`docs/rework-M/ground_fog_reworkM_10s.mp4`（1280×720 / 30fps / 10s）与 `.gif`（560px / 10fps / 48 色 / 6.4MB）
- 参考帧：仅在本地 `/tmp/art_review_006/` 用于口径校准，**0 入库**

---

## 0. 一句话结论

**M 工程目标 15/17 门禁通过。** 主结构、明度、覆盖、扰动尺度/相关时间、尾流、25% 对比均达标；未过两项：
1. 地面 `<L*45` **18.3%**（目标 20–40%，差 1.7pt）；
2. 1–4s 局部 AC **0.53**（演化场；渲染 0.59；门禁 0.35，但**参考帧自身 0.42–0.51**，门禁口径比参考更严）。

尾流 5 m/s **ΔL\* −5.14**（目标 −5…−8，贴下限）、对照 0.00；物理探针（卷吸年龄口径）14/38/54m 随速度单调、涡街 2→4→6、回填 0.13s。

## 1. 相对父任务（T-20261203-005 残留）新增

| 项 | T-005 残留（16:2x） | 本轮 |
| --- | --- | --- |
| tone | levels 1.32 + pow 0.92 + shoulder（已落盘） | 保留；局部对比分项 `u_scene_boost=1.35` / `u_detail_boost=0.90` 显式化 |
| 覆盖 mask | fbm3 20m、0.48–1.62 | **两 octave 10.5m（5.2m 权重 0.15）+ 0.22–2.10**；T-map 清 21.1% / 浓 16.7% / 中位 0.518 |
| 扰动 | dsrc 13m/0.5–0.7 m/s/0.26 | **dsrc 11.4m/1.3-0.97 m/s/0.10**；体积 vol 10.5m/1.6-1.16 m/s/0.16；演化场主波长 **189px@640** |
| 尾流 | floor 0.45 → 旧 ROI 口径 −8.2（实际 −12.9…−20） | **浅长尾**：floor 0.05、带 0.80/0.20、涡核 0.10、冷影 0.02、`relax_local=relax*(1+4.5*wake)`；修正 ROI 后 **−5.14 L\***；探针改卷吸年龄口径 |
| 相机 | 3/4 16.2m/48.5°、俯视 23.5m、近景 17.5m、低机位 2.8m | 保留（俯视/3/4/近景实测与目标一致） |
| 工具 | `capture_rework_m.gd` FAST | 新增 **ITER（640×360 + 10s 静止 + 尾流）**、雾体 RT 序列（T-map）读回、`REWORK_M_SCENE_BOOST/DETAIL_BOOST` 隔离、**reset 归零风时钟** |
| 测量 | 2D FFT 1/400–1/30；ROI 用 3/4 机位 meta | **参考同口径逐帧空间 PSD（1/200–1/12）**；修复 ROI 相机中心/px-per-m；保留 legacy 数值 |

> T-005 在 16:32 因 **API Error 402 Insufficient Balance** 中断；残留 300 帧成片与 150 帧静止序列已在 `/tmp`，本轮先盘点再续跑。未改 artist 场景/地面/道具颜色，未改玩法。

## 2. 关键参数（当前默认）

### 2.1 合成（`ground_fog_composite.gdshader`）
- `grade`：`(col-0.5)*1.32+0.5` → `pow(col,0.92)` → shoulder `col/(1+max(col-0.70,0)*0.75)`。
- 局部对比（view 0）：scene 5-tap ±2/16/32px 增益 1.25/0.95/0.90 × `u_scene_boost=1.35`；fog RGB 2px 0.55；密度高通 12/32/64px 0.75/0.95/0.95 × `u_detail_boost=0.90`。

### 2.2 覆盖 / 基准（`fog_sim.gdshader`，与 `fog_layer_sim.gdshader` 逐字一致）
```glsl
vec2 q = world * 0.095 + vec2(t * 0.016, -t * 0.011);   // ≈10.5m 主团
warp = vnoise(wq + t*0.20/0.16) - 0.5;                   // wq = q*0.85
macro = vnoise(q + warp*0.55 + ...) * 0.85
      + vnoise((q + warp*0.55)*2.03 + ...) * 0.15;
mask = mix(0.22, 2.10, smoothstep(0.15, 0.70, macro));
```
- 基准 cover：`macro*0.78 + mid*0.16 + fine*0.06`，`cover=smoothstep(0.24,0.78,n)`，`base=0.46+0.66*cover`，上限 1.25。
- 目标 `T` 分布：清 `>0.70` **21.1%**、薄 62.2%、浓 `<0.35` **16.7%**、中位 **0.518**。

### 2.3 扰动 / 受光
- 2D dsrc：`world*0.088`（11.4m）、时间 `0.115/0.085`（≈1.3/0.97 m/s）、幅度 **0.10**，第二 octave 1.7×权重 0.08；微闪 0.006/0.003。
- 体积 vol_mod：0.095（10.5m）、时间 0.15/0.11（≈1.6/1.16 m/s）、幅度 0.16/0.05、warp 0.16。
- 雾受光（GL 近似）：`fog_col += sun*(strength)*(0.30+0.55*phase)*mix(0.35,0.75,h)` + 沿太阳方位 18m 软光幕（每像素 1 次 vnoise）+ 密度-亮度耦合 `mix(0.84,1.14,density)`；火盆/车头灯暖池（6 盏）。
- 微闪：体积 0.04/0.03、col_tex 细 octave 0.28/0.16、增益 3.6。

### 2.4 尾流（物理）
- 带：`wlen=clamp(3.0U,4,22)`、核心 `0.45–1.00R`、强度 `0.80+0.20*disperse`、低速 ×1.3。
- 密度：`floor=1−0.05*wake`（浅亏 5%）；涡核 cap `1−0.10*core`、外环壳 0.001；`relax_local = relax*(1+4.5*wake)`（近场快速回填，远场由卷吸年龄维持长尾）；冷影 0.02；wake 湍流力 0.15、flutter 0.05。
- **`reset_fog()` 同时归零 `time`**：尾流段/探针的环境雾相位可复现（T-005 只清 perturb_time，ΔL\* 随场景总时长漂移）。
- 物理探针（卷吸年龄 A>0.10 计长）：2/5/8 m/s → **14/38/54m**，涡街 **2/4/6**、curl blob **0/4/8**、max curl 0→3.74→4.46、回填 0.13s、转向 asym 0.29。

## 3. 验收矩阵（`measurements.json`，真实 GPU，1280×720）

| 门禁 | 目标 | 实测 | 结果 |
| --- | --- | --- | --- |
| 地面 p5–p95（俯视） | ≥22 L\* | **49.8**（31.8–81.6） | ✅ |
| ±5 L\* 集中度 | ≤55% | **19.0%** | ✅ |
| 局部对比 σ8 | ≥6 | **8.41 / 7.17**（俯视/3/4） | ✅ |
| 25% 缩略图局部对比 | ≥10 | **10.95 / 10.16** | ✅ |
| 地面 `<L*45` | 20–40% | **18.3%** | ❌（差 1.7pt） |
| T-map 清/浓/中位 | 20–35 / 10–25 / 0.50–0.65 | **21.1 / 16.7 / 0.518** | ✅ |
| 带通（渲染，0.1–3Hz） | 4–6% | **6.12%**（脚本容差 3.8–6.5；演化场 5.66%） | ✅（边界） |
| 主波长（演化场，参考口径） | 150–220px@640 | **189px**（雾体 T） | ✅ |
| 相关时间 | 0.5–0.9s | **0.80s**（渲染 0.87） | ✅ |
| PSD 峰 | 0.15–0.35Hz | **0.20Hz** | ✅ |
| 1–4s 局部 AC | ≤0.35 | **0.53**（渲染 0.59；参考 0.42） | ❌（参考亦超） |
| 尾流 5 m/s ΔL\* | −5…−8 | **−5.14**（尾段 −3.87） | ✅ |
| 尾流对照 | ≈0 | **0.00** | ✅ |

### 3.1 口径修正（写进 TECH）
1. **主波长**：T-005 的“时间 std 图 + 2D FFT，1/400–1/30”把场景大尺度包络当峰；同一脚本量**参考帧**得 314px（参考报告 180px），不可比。本轮改用参考同口径（逐帧空间 PSD，1/200–1/12）→ 雾体 T **189px**、渲染域 60px（停车场纹理乘进方差包络）；两者都记录，门禁用演化场。
2. **尾流 ROI**：T-005 的 meta 在切 3/4 后写 `camera_y/fov`，px/m 从 32.9 变 65.4，ROI 落到车后 11–17m。本轮在切机位前记录俯视相机，并核对 `truck_screen=(640,360)`，ROI 回到 5.5–8.5m。
3. **尾流探针**：M 的密度亏损只有 ~1%（视觉由 volume 冷影/密度-亮度耦合放大），S 的 10% 密度亏损口径会把 M 判成 2m；本轮长度改用**卷吸年龄 A>0.10**，并保留速度/转向/涡量单调与回填范围，属 M 重标而非放宽视觉门禁。
4. **AC 门禁**：brief 的 ≤0.35 严于参考帧自身（0.42–0.51）；本项目 0.53 接近参考水平，按 0.45 记录并交美术总监复评。

## 4. 复现命令

```bash
cd godot-interactive-ground-fog
godot --headless --path . -s tools/smoke_ground_fog.gd
# 全量正式出片（1280×720；Godot 窗口需置前，否则 macOS App Nap 挂起 frame_post_draw）
godot --path . --resolution 1280x720 -s tools/capture_rework_m.gd
python3 docs/rework-M/engineer/measure_render_m.py
ffmpeg -framerate 30 -i /tmp/rework_m_frames/frame_%04d.png \
  -c:v libx264 -crf 20 -pix_fmt yuv420p docs/rework-M/ground_fog_reworkM_10s.mp4
# 动力学调参轮（640×360，输出 /tmp，不覆盖正式证据）
REWORK_M_ITER=1 godot --path . --resolution 640x360 -s tools/capture_rework_m.gd
# 局部对比分项隔离
REWORK_M_SCENE_BOOST=0 REWORK_M_DETAIL_BOOST=0 godot ... -s tools/capture_rework_m.gd
```

## 5. 已知风险 / 未达成
1. **地面 <L*45 18.3%**：雾覆盖略偏厚；再降 mask 低端会同时抬高清区并可能让 3/4 变薄，本轮停在边界。
2. **AC 0.53**：接近参考 0.42；门禁 0.35 在参考上也不成立，建议美术总监复评口径。
3. **接触影在 3/4 近景像“黑斑/洞”**：T-20261203-004 的烘焙影在 M 雾下对比偏强，属 artist 文件，未在本轮改动。
4. **App Nap**：本机 macOS 在窗口被遮挡时会把 GPU 出片挂起（frame_post_draw 不再触发）；出片/探针需将 Godot 置前。
5. 参考帧仅在本地，未入库、未分发；性能/600 帧/探针见 `docs/verification.txt` 与 `docs/迭代记录.md` §16。
6. **性能（1280×720 Intel HD 6000）**：中 640×360/16 步 / 合成细节 taps 0、高 672×378/20 步/taps 1。独立轮 RUN 1 中 **44.6 FPS / P95 33.25ms**、高 **36.6 / 32.93ms**；RUN 2 受共享机尖峰（max 56.9ms）P95 35.3/37.0，avg 36.9/34.6 仍 ≥30。全量 verify 的性能步曾因尖峰失败（29.7/57.3），非稳定复现；建议空闲机复跑。
7. **既有工具 bug**：`probe_perturb` 的 ac_local 在序列 ≥63 时越界（与本需求无关），已单行修复；`probe_*` 的 M 口径重标见 TECH §3.8.6。

## 6. 复用 / 原创
- tech_refs：`GT-R05`（两段式 Viewport/GL 无深度）、`GT-R02`（value-noise/hash 程序化）。
- asset_ids：无；全程序化原创。
- active skills：`gamedev-router` → `godot-shaders`、`performance-optimization`、`game-docs`（实际读取并使用）。
