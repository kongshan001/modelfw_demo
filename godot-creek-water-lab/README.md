# 同一条河 · 8 种 2D 水面做法（Godot 4.6 复刻）

**同一条原创河床、同一机位，1–8 键切换 8 种 2D 水面做法**：序列帧平铺 → UV 滚动 → 多层噪声 → 曲线网格与河道转弯 → 流场贴图与绕流 → 折射/水深/倒影/焦散/波光综合渲染 → 高度场波纹与干涉 → 浅水模拟与开关闸门。带分层开关、参数面板、下雨（雨丝+涟漪）、点水涟漪、闸门、时间暂停、自动巡演、09:35 选型建议表，以及自写的 River2D 式河道编辑（拖动控制点改道 / 青色手柄改河宽）。

> 来源：B 站 **BV16zCRzjEaP**《同一条河，8 种做法！Godot 4 的 2D 水面是怎么动起来的？》（UP 左右互搏猫，601 s）· 任务 **T-20261215-008** → 第二轮视觉整改 **T-20261215-011**（按 [T-20261215-010 brief](docs/art-review/T-20261215-010-brief.md) 的 P0→P1→P2）
> Godot **4.6 / GL Compatibility / 1280×720**；全部几何/纹理/shader/UI/文案**程序化原创**，无外部模型/贴图/字体/音频文件，无 CDN，无第三方运行库。参考帧只存本地 `/tmp`，未入库；插件仓库无 license，**未复制其代码/资产**。
> 相关文档：[参考拆解](docs/参考拆解.md) · [TECH](docs/TECH.md) · [复刻来源与效果对照](docs/复刻来源与效果对照.md) · [迭代记录](docs/迭代记录.md) · [美术复评与整改 brief（T-20261215-010）](docs/art-review/T-20261215-010-brief.md) · [整改自测对照（T-20261215-011）](docs/art-review/T-20261215-011-selfcheck.md) · [整改后独立复评（T-20261215-012，PASS 6.84/10）](docs/art-review/T-20261215-012-rereview.md) · [CREDITS](CREDITS.md) · [perf.json](docs/perf.json)

## 效果展示

### 综合渲染 · 无 HUD hero（1280×720 真实 GPU）

![综合渲染 hero：折射/水深/倒影/焦散/波光 + 石基白沫环 + 岸景](shots/13_hero_composite.png)

### 高度场波纹（无 HUD hero）

![高度场波纹 hero：两次点击干涉 + 石头挡波](shots/15_hero_height.png)

### 8 种做法 · 真实 GPU 截图（1280×720，默认折叠 HUD）

| 1 序列帧平铺 | 2 UV 滚动 | 3 多层噪声 | 4 曲线网格（网格线） |
| --- | --- | --- | --- |
| ![1](shots/01_mode1_sheet.png) | ![2](shots/02_mode2_scroll.png) | ![3](shots/03_mode3_noise.png) | ![4](shots/04_mode4_ribbon_mesh.png) |
| **5 流场绕流（箭头）** | **6 综合渲染** | **7 高度场干涉** | **8 浅水闸门** |
| ![5](shots/05_mode5_flow_arrows.png) | ![6](shots/06_mode6_composite.png) | ![7](shots/07_mode7_height_interference.png) | ![8](shots/08_mode8_shallow_gate.png) |

### 14.5 秒自动巡演（真实 GPU 录屏，compact HUD）

![14.5 秒自动巡演 GIF](media/creek-water-godot-14s.gif)

[完整视频 MP4（14.5 s，1280×720，30 fps，5.7 MB）](media/creek-water-godot-14s.mp4)

> 巡演顺序：8 种做法各 1.35 s（4 带网格线、5 带流场箭头）→ 6 加雨 → 7 连续点击两处出干涉 → 8 关闸涨落水 → 选型表 → 河道编辑拖动。`--autoplay` 使用 compact HUD（左上模式名 + 底章节条）。截图里的 FPS 是瞬时读数，不是性能结论（性能见下表与 `docs/perf.json`）。

其余证据图（共 17 张，均在 `shots/`）：
[09 选型表](shots/09_selection_table.png) · [10 展开面板 + 雨](shots/10_param_panel_rain.png) · [11 河道编辑](shots/11_river_edit.png) · [12 综合渲染·关闭分层对照](shots/12_composite_layers_off.png) · [14 多层噪声 hero](shots/14_hero_noise.png) · [16 浅水闸门 hero](shots/16_hero_shallow_gate.png) · [17 模式 5 速度热图](shots/17_mode5_flow_heatmap.png)

### 8 种做法对照表

| # | 做法 | 核心原理 | 成本（实测 dc / 采样） | 适用场景 | 截图 |
| --- | --- | --- | --- | --- | --- |
| 1 | 序列帧动画与平铺 | 自绘 4×4 图集（512×512，128px/帧，斜向白浪脊）16 帧 @10fps，120px 平铺，每砖相位+翻转变体 | 1 水面 dc · 2 采样 · 极低 | 手绘/像素风、远景、低端设备 | [01](shots/01_mode1_sheet.png) |
| 2 | UV 滚动 | 一张可平铺水纹图按屏幕方向平移采样坐标（采样左移→画面向右流，实测 60 px/s） | 1 dc · 4 采样 · 低 | 平直河道、风格统一、远景 | [02](shots/02_mode2_scroll.png) |
| 3 | 多层噪声 | 大波+中波+细碎波 3 层（190/105/56 px，速度 0.14/0.25/0.40）不同方向叠加 + 白浪脊 | 1 dc · 3 采样 · 低 | 通用河水空景、有层次流动感 | [03](shots/03_mode3_noise.png) |
| 4 | 曲线网格与河道转弯 | 沿中心线生成三角带（161×9=1449 顶点，横段 8），u 横跨 / v 沿河弧长 | 1 dc · 1449 顶点 · 低 | 河道弯曲、水纹要跟着河岸走 | [04](shots/04_mode4_ribbon_mesh.png) |
| 5 | 流场贴图与绕流 | 预烘流场（RG 方向 / B 速度 / A 水花）+ 双相位采样（T=1.6），石头绕开并留尾流；速度热图开关 | 1 dc · 4 采样 · 中 | 有石头/障碍的绕流与白沫 | [05](shots/05_mode5_flow_arrows.png) |
| 6 | 综合渲染 | 折射 / 统一水深色阶 / 离线倒影 / 域扭曲 2 层 Voronoi 焦散 / 拉长波光 + 泡沫层，五层独立开关 | 1 dc · ≈12 采样 · 中 | 近景特写、需要质感（按需开层） | [06](shots/06_mode6_composite.png) |
| 7 | 高度场波纹 + 干涉 + 反射 | 128×72 波动方程（双缓冲、阻尼、**石头格 Dirichlet 挡波**），点击注入高斯波包；梯度驱动折射/倒影/高光 | 1 dc · 128×72 模拟 · 中 | 点击/雨滴涟漪、干涉、浅水波纹 | [07](shots/07_mode7_height_interference.png) |
| 8 | 浅水模拟与开关闸门 | 96×54 网格水位 h + 流量 (u,v) 迎风通量；左入流右出流；关闸→上游涨（+5.3 cm）、下游落（−15.0 cm） | 1 dc · 96×54 模拟 · 中-高 | 水位会变：闸门、水坝、涨落潮 | [08](shots/08_mode8_shallow_gate.png) |

## 快速开始

```bash
cd godot-creek-water-lab
godot --path . --resolution 1280x720
# 14.5 s 自动巡演（自动退出）：
godot --path . --resolution 1280x720 -- --autoplay
```

- Godot **4.6 stable**；`project.godot` 使用 **GL Compatibility**；1280×720，`canvas_items` 拉伸。
- 无外部字体：中文 UI 用 `SystemFont`（PingFang SC / Hiragino Sans GB / Microsoft YaHei / Noto Sans CJK SC 回退）。
- HUD 默认瘦身：左上标题卡 + 右上折叠标题条 + 底部 8 段章节条 + 提示条（覆盖 11.7%）；点右上条或 `Tab` 展开参数面板。

## 操作

| 操作 | 说明 |
| --- | --- |
| `1`–`8` 或底部章节条 | 切换 8 种做法（同一条河同一机位）；右上标题条/展开面板显示 名称 / 原理 / 成本 / 适用 |
| 右上标题条 / `Tab` | 折叠 / 展开右侧面板（8 开关、6 滑条、6 动作、分辨率） |
| 分层开关 | 折射 / 倒影 / 焦散 / 波光 / 雨（模式 6 全生效、7 部分生效；雨全模式）；模式 4「网格线」、5/8「流场箭头」、5「速度热图」 |
| 参数滑条 | 波速 / 尺度 / 强度 / 流向° / 透明度 / 雨量（全部 clamp 到范围并写入 shader） |
| 左键点击水面 | 双环涟漪；模式 7 同时注入高度场波包（连点两处看干涉） |
| `Q` / 「雨」 | 下雨开关：全屏雨丝 + 雨滴涟漪（+ 模式 7 高度场雨滴） |
| `G` / 「闸门」 | 模式 8 闸门开/关；关闸后上游水位升高、下游降低（左下水位面板显示 cm） |
| `Space` | 时间暂停 / 继续（冻结 shader 时间、模拟、涟漪、雨） |
| `T` | 自动巡演（每 2.4 s 切换下一做法） |
| `V` | 选型建议表（对应视频 09:35「观察距离 + 交互需求」） |
| `E` | 河道编辑：拖动白色圆点改道、拖动青色圆点改河宽（0.5–1.6×）；松手重算全部数据/曲线网格/模拟器 |
| 模式 7/8 分辨率按钮 | 循环 低 / 中 / 高 模拟网格（波场 96×54 / 128×72 / 160×90；浅水 80×45 / 96×54 / 128×72） |
| `R` / `H` | 重置全部默认 / 隐藏 UI |

## 性能（真实 GPU）

采样口径：**Godot 4.6 / GL Compatibility / Intel HD Graphics 6000（Intel Inc.）/ SubViewport 1280×720 / vsync off / HUD 开启 / 预热 75 帧 + 采样 300 帧**；loadavg `{ 2.94 3.91 4.28 }`；原始数据 [`docs/perf.json`](docs/perf.json)。

| 场景 | 平均 FPS | 平均 ms | P95 ms | P99 ms | Draw calls | Primitives |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 序列帧平铺 | 225.0 | 4.44 | 7.69 | 8.57 | 50 | 18,439 |
| 2 UV 滚动 | 221.4 | 4.52 | 7.71 | 12.41 | 50 | 18,437 |
| 3 多层噪声 | 226.2 | 4.42 | 7.73 | 9.96 | 50 | 18,437 |
| 4 曲线网格（1449 顶点） | 217.4 | 4.60 | 7.61 | 10.62 | 50 | 20,995 |
| 5 流场绕流 | 227.3 | 4.40 | 7.76 | 9.05 | 50 | 18,437 |
| 6 综合渲染 | 198.1 | 5.05 | 10.24 | 14.95 | 50 | 18,437 |
| 7 高度场波纹（128×72） | 210.8 | 4.74 | 9.27 | 11.84 | 50 | 18,439 |
| 8 浅水 + 闸门（96×54） | 57.1 | 17.50 | 25.11 | 28.53 | 60 | 18,837 |
| 6 + 雨（雨量 1.0） | 177.7 | 5.63 | 8.57 | 18.21 | 51 | 18,439 |
| 8 高分辨率 128×72（可选） | 30.3 | 33.01 | 47.07 | 49.44 | 58 | 18,839 |

- 8 种默认模式 + 综合雨全部 ≥30 FPS（57.1–227.3 FPS），P95 ≤25.11 ms；单独一轮 mode8 = 64.9 FPS / P95 18.43 ms；并发高（loadavg 4.5）时 mode8 48.9 FPS / P95 30.07 ms。可选高档 128×72 单列参考、不计通过线。
- 世界层 4 dc（Ground + 1 个水面 + RiverArt 单 Mesh + Post）；HUD 默认折叠后总 dc 50–60（初版 88–146）。
- 优化：HUD 瘦身/折叠（dc 88–146→50–60）、美术单 ArrayMesh 1 dc、浅水/高度场列表化模拟；详见 [迭代记录](docs/迭代记录.md) §2/§5/§6/§10。

## 验收证据（T-20261215-011 第二轮整改）

| 项 | 命令 | 结果 |
| --- | --- | --- |
| 首次导入 | `godot --headless --path godot-creek-water-lab --editor --quit` | 0 ERROR |
| headless 600 帧 | `godot --headless --path godot-creek-water-lab --quit-after 600` | 0 ERROR / 0 SCRIPT ERROR |
| smoke（271 项） | `godot --headless --path godot-creek-water-lab -s tools/smoke_creek_water.gd` | `CREEK_WATER_SMOKE_OK checks=271 failures=0` |
| 真实 GPU 截图 ×17 | `godot --path godot-creek-water-lab --resolution 1280x720 --fixed-fps 60 -s tools/screenshot_creek_water.gd` | `CREEK_WATER_SHOTS_OK count=17`（12 常规 + 4 hero + 1 热图） |
| 真实 GPU autoplay | `godot --path godot-creek-water-lab --resolution 1280x720 -- --autoplay` | 0 ERROR，`CREEK_WATER_AUTOPLAY_DONE frames=380 elapsed=14.56`（Movie Maker：frames=436 elapsed=14.52） |
| 14.5 s 视频 | Movie Maker（`--fixed-fps 30 --write-movie /tmp/creek_water.avi --quit-after 470 -- --autoplay`）→ `bash tools/build_media.sh /tmp/creek_water.avi` | 14.5 s；MP4 5.7 MB；GIF 5.9 MB |
| 性能 | `godot --path godot-creek-water-lab --resolution 1280x720 -s tools/perf_creek_water.gd` | `PERF_CREEK_WATER_OK`（8 默认模式 57.1–227.3 FPS，P95 7.61–25.11 ms） |
| 美术量化复测 | `python3 docs/art-review/measure_art_review_010.py --shots shots --ref-dir <本地ref> --ref-anim-dir <本地> --ours-anim-dir <本地> --out docs/art-review/T-20261215-011-metrics.json` | 见 [selfcheck](docs/art-review/T-20261215-011-selfcheck.md)：06 水面 32.7% / 绿 16.3% / 暖色 20.8% / L_p90 70.4 / ΔE 2.3·4.3·4.4；02 流速 +60 px/s 向右；07 Lmed 56.4；08 sat 0.369 / Lap 8.82 |
| 一键回归 | `bash tools/verify.sh` | `VERIFY_OK` |

## 复现命令

```bash
cd godot-creek-water-lab
godot --headless --path . --editor --quit
godot --headless --path . --quit-after 600
godot --headless --path . -s tools/smoke_creek_water.gd
godot --path . --resolution 1280x720 -s tools/perf_creek_water.gd
godot --path . --resolution 1280x720 --fixed-fps 60 -s tools/screenshot_creek_water.gd
godot --path . --resolution 1280x720 --fixed-fps 30 --write-movie /tmp/creek_water.avi --quit-after 470 -- --autoplay
bash tools/build_media.sh /tmp/creek_water.avi
bash tools/verify.sh
```

## 目录结构

```text
godot-creek-water-lab/
├─ project.godot / scenes/main.tscn
├─ scripts/
│  ├─ main.gd            主控：模式/开关/参数/输入/自动巡演/河道编辑/--autoplay/后处理
│  ├─ mode_info.gd       8 种做法文案 + 选型表
│  ├─ river_model.gd     河道中心线/场纹理/河床岸景/倒影/流场/曲线网格
│  ├─ texture_lib.gd     噪声/512×512 序列帧图集/双环涟漪贴图
│  ├─ river_art.gd       前景单 ArrayMesh（11 石多面体/白沫环/灌木/蕨/树冠/木栈桥/闸门等）
│  ├─ wave_sim.gd        模式 7 高度场波动方程（石头格 Dirichlet）
│  ├─ shallow_sim.gd     模式 8 简化浅水 + 闸门
│  ├─ ripple_field.gd    64 池 MultiMesh 双环涟漪
│  ├─ edit_overlay.gd    河道编辑控制点/宽度手柄
│  └─ hud.gd             瘦身中文 HUD / 折叠面板 / 章节条 / 选型表 / 水位面板
├─ shaders/              mode1..8 + rain + ripple + post + common.gdshaderinc
├─ tools/                smoke(271) / screenshot(17) / perf / build_media.sh / verify.sh
├─ shots/ (17 张 1280×720) · media/ (14.5 s MP4 + GIF)
└─ docs/                 参考拆解 / TECH / 迭代记录 / 复刻来源与效果对照 / art-review / perf.json / agency
```

更多：[docs/TECH.md](docs/TECH.md)（每模式原理/shader/参数/性能/差异）· [docs/参考拆解.md](docs/参考拆解.md)（时间码/8 种原理/选型表）· [docs/复刻来源与效果对照.md](docs/复刻来源与效果对照.md) · [CREDITS.md](CREDITS.md)
