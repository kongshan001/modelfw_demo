# 同一条河 · 8 种 2D 水面做法（Godot 4.6 复刻）

**同一条原创河床、同一机位，1–8 键切换 8 种 2D 水面做法**：序列帧平铺 → UV 滚动 → 多层噪声 → 曲线网格与河道转弯 → 流场贴图与绕流 → 折射/水深/倒影/焦散/波光综合渲染 → 高度场波纹与干涉 → 浅水模拟与开关闸门。带分层开关、参数面板、下雨（雨丝+涟漪）、点水涟漪、闸门、时间暂停、自动巡演、09:35 选型建议表，以及自写的 River2D 式河道编辑（拖动控制点改道 / 青色手柄改河宽）。

> 来源：B 站 **BV16zCRzjEaP**《同一条河，8 种做法！Godot 4 的 2D 水面是怎么动起来的？》（UP 左右互搏猫，601 s）· 任务 **T-20261215-008**
> Godot **4.6 / GL Compatibility / 1280×720**；全部几何/纹理/shader/UI/文案**程序化原创**，无外部模型/贴图/字体/音频文件，无 CDN，无第三方运行库。参考帧只存本地 `/tmp`，未入库；插件仓库无 license，**未复制其代码/资产**。
> 相关文档：[参考拆解](docs/参考拆解.md) · [TECH](docs/TECH.md) · [复刻来源与效果对照](docs/复刻来源与效果对照.md) · [迭代记录](docs/迭代记录.md) · [美术复评与整改 brief（T-20261215-010）](docs/art-review/T-20261215-010-brief.md) · [CREDITS](CREDITS.md) · [perf.json](docs/perf.json)

## 效果展示

### 综合渲染（折射 + 水深 + 倒影 + 焦散 + 波光）

![综合渲染：五层可独立开关](shots/06_mode6_composite.png)

### 8 种做法 · 真实 GPU 截图（1280×720）

| 1 序列帧平铺 | 2 UV 滚动 | 3 多层噪声 | 4 曲线网格（网格线） |
| --- | --- | --- | --- |
| ![1](shots/01_mode1_sheet.png) | ![2](shots/02_mode2_scroll.png) | ![3](shots/03_mode3_noise.png) | ![4](shots/04_mode4_ribbon_mesh.png) |
| **5 流场绕流（箭头）** | **6 综合渲染** | **7 高度场干涉** | **8 浅水闸门** |
| ![5](shots/05_mode5_flow_arrows.png) | ![6](shots/06_mode6_composite.png) | ![7](shots/07_mode7_height_interference.png) | ![8](shots/08_mode8_shallow_gate.png) |

### 14.5 秒自动巡演（真实 GPU 录屏）

![14.5 秒自动巡演 GIF](media/creek-water-godot-14s.gif)

[完整视频 MP4（14.5 s，1280×720，30 fps，3.9 MB）](media/creek-water-godot-14s.mp4)

> 巡演顺序：8 种做法各 1.35 s（4 带网格线、5 带流场箭头）→ 6 加雨 → 7 连续点击两处出干涉 → 8 关闸涨落水 → 选型表 → 河道编辑拖动。截图里的 FPS 是瞬时读数，不是性能结论（性能见下表与 `docs/perf.json`）。

其余证据图（共 12 张，均在 `shots/`）：
[09 选型表](shots/09_selection_table.png) · [10 参数面板 + 雨](shots/10_param_panel_rain.png) · [11 河道编辑](shots/11_river_edit.png) · [12 综合渲染·关闭分层对照](shots/12_composite_layers_off.png)

### 8 种做法对照表

| # | 做法 | 核心原理 | 成本（实测 dc / 采样） | 适用场景 | 截图 |
| --- | --- | --- | --- | --- | --- |
| 1 | 序列帧动画与平铺 | 自绘 4×4 图集 16 帧 @10fps，64px 平铺，每砖错相位 | 1 水面 dc · 1 采样 · 极低 | 手绘/像素风、远景、低端设备 | [01](shots/01_mode1_sheet.png) |
| 2 | UV 滚动 | 一张可平铺水纹图按屏幕方向随时间平移采样坐标 | 1 dc · 2 采样 · 低 | 平直河道、风格统一、远景 | [02](shots/02_mode2_scroll.png) |
| 3 | 多层噪声 | 大波+中波+细碎波 3 层，不同尺度/方向/速度叠加 | 1 dc · 3 采样 · 低 | 通用河水空景、有层次流动感 | [03](shots/03_mode3_noise.png) |
| 4 | 曲线网格与河道转弯 | 沿中心线生成三角带（161×5 顶点），u 横跨 / v 沿河弧长 | 1 dc · 805 顶点 · 低 | 河道弯曲、水纹要跟着河岸走 | [04](shots/04_mode4_ribbon_mesh.png) |
| 5 | 流场贴图与绕流 | 预烘流场（RG 方向 / B 速度 / A 水花）+ 双相位采样，石头绕开并留尾流 | 1 dc · 4 采样 · 中 | 有石头/障碍的绕流与白沫 | [05](shots/05_mode5_flow_arrows.png) |
| 6 | 综合渲染 | 折射 / 水深色阶 / 离线倒影 / 2 层 Voronoi 焦散 / 高频波光，五层独立开关 | 1 dc · ≈10 采样 · 中 | 近景特写、需要质感（按需开层） | [06](shots/06_mode6_composite.png) |
| 7 | 高度场波纹 + 干涉 + 反射 | 128×72 波动方程（双缓冲、阻尼），点击注入高斯波包，两点相交干涉；梯度驱动折射/倒影/高光 | 1 dc · 128×72 模拟 · 中 | 点击/雨滴涟漪、干涉、浅水波纹 | [07](shots/07_mode7_height_interference.png) |
| 8 | 浅水模拟与开关闸门 | 96×54 网格水位 h + 流量 (u,v) 迎风通量；左入流右出流；关闸→上游涨、下游落 | 1 dc · 96×54 模拟 · 中-高 | 水位会变：闸门、水坝、涨落潮 | [08](shots/08_mode8_shallow_gate.png) |

## 快速开始

```bash
cd godot-creek-water-lab
godot --path . --resolution 1280x720
# 14.5 s 自动巡演（自动退出）：
godot --path . --resolution 1280x720 -- --autoplay
```

- Godot **4.6 stable**；`project.godot` 使用 **GL Compatibility**；1280×720，`canvas_items` 拉伸。
- 无外部字体：中文 UI 用 `SystemFont`（PingFang SC / Hiragino Sans GB / Microsoft YaHei / Noto Sans CJK SC 回退）。

## 操作

| 操作 | 说明 |
| --- | --- |
| `1`–`8` 或左侧按钮 | 切换 8 种做法（同一条河同一机位）；右卡片显示 名称 / 原理 / 成本 / 适用 |
| 右侧分层开关 | 折射 / 倒影 / 焦散 / 波光 / 雨（模式 6 全生效、7 部分生效；雨全模式）；模式 4 出现「网格线」，5/8 出现「流场箭头」 |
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

采样口径：**Godot 4.6 / GL Compatibility / Intel HD Graphics 6000（Intel Inc.）/ SubViewport 1280×720 / vsync off / HUD 开启 / 预热 75 帧 + 采样 300 帧**；loadavg `{ 4.71 4.82 5.11 }`；原始数据 [`docs/perf.json`](docs/perf.json)。

| 场景 | 平均 FPS | 平均 ms | P95 ms | P99 ms | Draw calls | Primitives |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 序列帧平铺 | 228.7 | 4.37 | 7.18 | 8.26 | 88 | 14,496 |
| 2 UV 滚动 | 225.7 | 4.43 | 7.26 | 7.70 | 88 | 14,484 |
| 3 多层噪声 | 198.6 | 5.04 | 8.07 | 15.86 | 92 | 14,480 |
| 4 曲线网格 | 203.7 | 4.91 | 7.86 | 8.66 | 108 | 16,120 |
| 5 流场绕流 | 195.5 | 5.12 | 8.32 | 9.14 | 118 | 14,852 |
| 6 综合渲染 | 187.0 | 5.35 | 8.69 | 9.93 | 121 | 14,516 |
| 7 高度场波纹（128×72） | 183.3 | 5.46 | 8.37 | 9.19 | 130 | 14,920 |
| 8 浅水 + 闸门（96×54） | 91.5 | 10.93 | 15.60 | 17.20 | 146 | 15,638 |
| 6 + 雨（雨量 1.0） | 180.3 | 5.55 | 8.01 | 10.01 | 122 | 14,518 |
| 8 高分辨率 128×72（可选） | 47.5 | 21.05 | 34.14 | 36.82 | 137 | 15,640 |

- 8 种默认模式 + 综合雨全部 ≥30 FPS（91.5–228.7 FPS），P95 ≤15.6 ms；可选高档 128×72 单列参考、不计通过线（本轮 47.5 FPS，并发高时曾测得 27.7 FPS）。
- 世界层仅 3 dc（Ground + 1 个水面 + 1 个单 Mesh 美术）；其余 ~85–139 dc 来自 HUD 的 Control 节点。
- 优化：浅水模式 24.7→91.5 FPS、高度场 59.9→183.3 FPS、美术 839→1 dc（详见 [迭代记录](docs/迭代记录.md) §2/§5/§6）。

## 验收证据

| 项 | 命令 | 结果 |
| --- | --- | --- |
| 首次导入 | `godot --headless --path godot-creek-water-lab --editor --quit` | 0 ERROR |
| headless 600 帧 | `godot --headless --path godot-creek-water-lab --quit-after 600` | 0 ERROR / 0 SCRIPT ERROR |
| smoke（238 项） | `godot --headless --path godot-creek-water-lab -s tools/smoke_creek_water.gd` | `CREEK_WATER_SMOKE_OK checks=238 failures=0` |
| 真实 GPU 截图 ×12 | `godot --path godot-creek-water-lab --resolution 1280x720 --fixed-fps 60 -s tools/screenshot_creek_water.gd` | `CREEK_WATER_SHOTS_OK count=12` |
| 真实 GPU autoplay | `godot --path godot-creek-water-lab --resolution 1280x720 -- --autoplay` | 0 ERROR，`CREEK_WATER_AUTOPLAY_DONE frames=479 elapsed=14.51` |
| 14.5 s 视频 | Movie Maker（`--fixed-fps 30 --write-movie /tmp/creek_water.avi --quit-after 470 -- --autoplay`）→ `bash tools/build_media.sh /tmp/creek_water.avi` | 14.5 s；MP4 3.9 MB；GIF 3.8 MB（680px / 10 fps / 128 色） |
| 性能 | `godot --path godot-creek-water-lab --resolution 1280x720 -s tools/perf_creek_water.gd` | `PERF_CREEK_WATER_OK`（8 默认模式 91.5–228.7 FPS，P95 7.18–15.60 ms） |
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
│  ├─ main.gd            主控：模式/开关/参数/输入/自动巡演/河道编辑/--autoplay
│  ├─ mode_info.gd       8 种做法文案 + 选型表
│  ├─ river_model.gd     河道中心线/场纹理/河床/倒影/流场/曲线网格
│  ├─ texture_lib.gd     噪声/4×4 序列帧图集/双环涟漪贴图
│  ├─ river_art.gd       前景（石/芦苇/睡莲/花/闸门）单 ArrayMesh
│  ├─ wave_sim.gd        模式 7 高度场波动方程
│  ├─ shallow_sim.gd     模式 8 简化浅水 + 闸门
│  ├─ ripple_field.gd    64 池 MultiMesh 双环涟漪
│  ├─ edit_overlay.gd    河道编辑控制点/宽度手柄
│  └─ hud.gd             中文 HUD / 选型表 / 水位面板
├─ shaders/              mode1..8 + rain + ripple + common.gdshaderinc
├─ tools/                smoke / screenshot / perf / build_media.sh / verify.sh
├─ shots/ (12 张 1280×720) · media/ (14.5 s MP4 + GIF)
└─ docs/                 参考拆解 / TECH / 迭代记录 / 复刻来源与效果对照 / perf.json
```

更多：[docs/TECH.md](docs/TECH.md)（每模式原理/shader/参数/性能/差异）· [docs/参考拆解.md](docs/参考拆解.md)（时间码/8 种原理/选型表）· [docs/复刻来源与效果对照.md](docs/复刻来源与效果对照.md) · [CREDITS.md](CREDITS.md)
