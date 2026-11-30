# 扫描与余辉 · Radar Scan Afterglow

Godot 4.6 / GL Compatibility 的可交互 2D 雷达 shader demo：用 **UV Rotation** 驱动扫描束，用 **角度窗口** 控制束形，用 **命中时间 + 指数衰减** 做目标余辉，再把 **扇形扫光拖尾** 叠在光束后方。

所有代码、shader、配色、雷达几何、目标布局和中文 UI 均为本任务原创；公开教程只用于理解算法与视觉语言，没有复制作者素材、品牌或代码。参考说明见 [CREDITS.md](CREDITS.md)。

## 效果展示

![全功能总览](docs/screenshots/01_overview_full.png)

*全功能：扫描束 + 扇形拖尾 + 三组目标 + 命中余辉；右侧中文控制台可调全部参数。*

![指数衰减](docs/screenshots/04_afterglow_decay.png)

*Temporal Decay：亮度 = exp(−(now − hitTime) / 寿命)。A / B / C 三组寿命不同，未被再次扫到也继续衰减。*

![琥珀配色](docs/screenshots/07_amber_palette.png)

*配色 · 琥珀：同一套算法切换暖色雷达语言。*

![10 秒演示 GIF](docs/radar_scan_10s.gif)

[完整 10 秒 MP4](docs/radar_scan_10s.mp4)（1920×1080 / 30fps）

更多静态截图：`docs/screenshots/` 下另有扫描束特写、命中闪光、局部坐标网格、静止束、顺时针扫描与 16 目标全景。

## 快速运行

```bash
godot --path godot-radar-scan-afterglow
# 或指定窗口
godot --path godot-radar-scan-afterglow --resolution 1280x720
```

- 逻辑分辨率 1280×720，`canvas_items` 拉伸，可跑 1920×1080；内置中文 HUD 使用系统字体回退。
- 无需第三方运行时依赖；glTF/贴图/外部素材均未使用。
- 默认启动在「⑥ 拖尾」全功能视图，顶部/右侧实时显示 FPS、扫描角、周期与命中日志。

## 操作

| 操作 | 效果 |
| --- | --- |
| 拖动 6 个滑块 | 扫描速度 / 余辉寿命 / 拖尾长度 / 拖尾宽度 / 拖尾软度 / 扫描束宽 |
| 左键按钮 | 6 个步骤、目标组、目标数量、扫描方向、配色、暂停、重置 |
| `Space` | 暂停 / 继续（时间、扫描、余辉一起冻结） |
| `R` | 重置扫描角、命中时间与余辉 |
| `C` | 青绿 / 琥珀配色循环 |
| `D` | 逆时针 / 顺时针扫描 |
| `1`–`6` | 跳到对应步骤视图 |
| `H` | 隐藏 / 显示 UI（隐藏时雷达自动居中） |

## 参数

| 标签 | uniform | 默认 | 范围 | 说明 |
| --- | --- | --- | --- | --- |
| 扫描速度 | `u_angle` 的积分速率 | 0.18 r/s | 0.05–0.60 | 每秒转数；默认周期约 5.6 s |
| 余辉寿命 | 由 GDScript 计算 `glow` | 2.0 s | 0.4–6.0 | 基准寿命，乘组系数后生效 |
| 拖尾长度 | `u_tail_len` | 1.05 rad | 0.0–2.6 | 拖尾在扫描角后方的最远角度 |
| 拖尾宽度 | `u_tail_width` | 0.42 rad | 0.05–2.5 | 拖尾指数衰减的可见宽度 |
| 拖尾软度 | `u_tail_softness` | 0.55 | 0.1–1.0 | 远端截断与扇形的柔化程度 |
| 扫描束宽 | `u_beam_width` | 0.05 rad | 0.015–0.14 | 半宽；默认整束约 5.7° |

目标组寿命是 `基准寿命 × 组系数`：

| 组 | blip 形状（青绿配色） | 组系数 | 默认寿命 |
| --- | --- | --- | --- |
| A | 实心圆点 + 外环 | ×0.6 | 1.2 s |
| B | 菱形 | ×1.0 | 2.0 s |
| C | 空心环 | ×1.7 | 3.4 s |

目标组数量 1–3 组、目标数 4/8/12/16 均可切换；默认 3 组、12 个活动目标。

## 六个步骤

| 按钮 | 内容 |
| --- | --- |
| ① 静止束 | 扫描束固定在 45°，只看雷达底与角度窗口 |
| ② 旋转 | θ = time × speed × 2π，光束随时间扫过圆盘 |
| ③ 局部 | 以中心为原点，显示随光束旋转的 q 网格与 q 轴 |
| ④ 命中 | 扫描束越过目标角度时记录 hitTime；命中后保持亮起并扩散闪光环 |
| ⑤ 衰减 | 亮度 = exp(−(now − hitTime) / 寿命)；三组寿命不同 |
| ⑥ 拖尾 | 全功能：束后扇形拖尾叠加在目标余辉之上 |

## 算法速览

```text
p = (pixel - center) / radius，p.y 翻转成数学坐标（y 向上）
q = R(-θ) · p                          # 把像素旋进扫描局部坐标
beam = 角度窗口 exp(-(Δθ / beamWidth)^2 · 1.8) + 平滑旁瓣
behind = mod(direction · (θ - pixelAngle), 2π)
tail = exp(-behind / tailWidth) · cutoff(behind, tailLen, softness)
hitTime = now - (progress - targetOffset - k·2π) / ω   # 解析回推本次命中
glow = exp(-(now - hitTime) / (baseLife · groupFactor))
```

扫描方向用 `direction = +1 / −1`；顺时针时拖尾的 `behind` 取另一侧，命中时间仍按单调的 `progress = direction × sweep` 计算。完整推导、uniform 列表与性能数据见 [docs/TECH.md](docs/TECH.md)。

## 性能

| 场景 | 结果 |
| --- | --- |
| 1280×720 真实 GPU 探针（240 帧） | **151.6 FPS / 6.60 ms**，DC 140 |
| 1920×1080 SubViewport 截图 | HUD 显示 约 40–90 FPS（PNG 保存会压低瞬时 FPS） |
| 硬件 | Intel HD Graphics 6000 / OpenGL 4.1 INTEL-18.8.16 / macOS |
| 绘制 | 1 个全屏 CanvasItem shader + 纯 Control HUD；无贴图、无逐目标节点 |

要求为 Intel 30fps+，探针在 1280×720 下约 151.6 FPS，满足要求。

## 自测

```bash
# 冒烟：shader uniform、角度/速度、hitTime、exp 衰减、组、方向、暂停/重置、HUD
godot --headless --path godot-radar-scan-afterglow -s tools/smoke_radar_scan.gd
# 真实 GPU 性能
godot --path godot-radar-scan-afterglow --resolution 1280x720 -s tools/probe_radar_scan.gd
# 1920×1080 截图矩阵（9 张）
godot --path godot-radar-scan-afterglow -s tools/screenshot_radar_scan.gd
# 10 秒 GIF/MP4（重新录制 300 帧）
./godot-radar-scan-afterglow/tools/build_media.sh
# 总验收
./godot-radar-scan-afterglow/tools/verify.sh
```

本次实测：smoke **88/88 PASS**；headless / 真实 GPU 各 600 帧无 `SCRIPT ERROR` / `ERROR:`；探针 `RADAR_SCAN_PROBE_OK`；截图 9 张 1920×1080；GIF 4.3 MB / MP4 2.0 MB。

## 文档

- [docs/TECH.md](docs/TECH.md)：坐标空间、UV Rotation、角度窗口、拖尾、命中时间、指数衰减、uniform 与性能。
- [docs/迭代记录.md](docs/迭代记录.md)：参考拆解、视觉迭代、测试证据与已知风险。
- [CREDITS.md](CREDITS.md)：参考来源、原创声明、字体与引擎。
