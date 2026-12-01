# 贴地交互雾 · Interactive Ground Fog

Godot 4.6 / GL Compatibility 的 **2.5D 平流雾** 技术复刻：俯视 2D 密度/流速仿真（双 RT 乒乓、半拉格朗日回溯、风/推力/旋涡力场）驱动一层贴地高度雾；车辆与鼠标经过时把雾拨开、留下尾流，随后缓慢回弹到基准噪声场。全部场景/车辆/机器人/材质/着色器为程序化原创。

> 参考：B 站 BV1HJW36aEYT《40 秒看懂 Unity 贴地交互雾实现原理》（RepinSky），仅研究抽象机制；未复制视频代码/场景/素材。
> 原理与时间码： [`docs/原理拆解.md`](docs/原理拆解.md) · 技术细节： [`docs/TECH.md`](docs/TECH.md) · 迭代： [`docs/迭代记录.md`](docs/迭代记录.md)

## 效果展示

同一机位的雾前 / 雾后（真实 GPU 1280×720）：

![雾前（仅场景）](docs/screenshots/01_fog_before.png)
![雾后（2.5D 贴地雾）](docs/screenshots/02_fog_after.png)

车后拨雾通道（左）→ 等待 6s 后回弹（右）：

![拨开尾流](docs/screenshots/04_wake.png)
![回弹](docs/screenshots/05_recovery.png)

低机位穿雾 + 参数面板：

![低机位雾中](docs/screenshots/08_wake_low.png)
![参数面板](docs/screenshots/06_panel.png)

10 秒演示（自动圆弧路线 + 三机位 + 鼠标拖拽）：

![10s 演示](docs/ground_fog_10s.gif)

MP4：[`docs/ground_fog_10s.mp4`](docs/ground_fog_10s.mp4)（1280×720 / 30fps / 10s）
更多截图：[`docs/screenshots/`](docs/screenshots/)（雾前、雾后、低机位、尾流、低角度、回弹、面板、2.5D 流场、3/4 尾流、垂直俯视）

## 玩法 / 操作

| 操作 | 作用 |
| --- | --- |
| `WASD` / 方向键 | 驾驶雾场作业车 |
| 鼠标左键拖拽 | 在地面上推/搅雾，留下短暂轨迹 |
| `C` | 切换 第三人称 / 高角度 3/4 / 贴地低机位 / 垂直俯视 |
| `空格` | 暂停/继续雾场仿真 |
| `R` | 重置雾场（回到基准噪声） |
| `H` | 隐藏/显示参数面板 |
| `1` / `2` / `3` | 低 / 中 / 高质量档 |
| `F1` | 成片 / 密度场 / 仅场景 / 仅雾体 |

参数台可实时调：雾高度、密度、噪声尺度、交互半径、恢复速度、风强度、雾色、质量档；右上角显示 FPS / 帧时间 / draw calls / 仿真状态。

## 运行

```bash
# 直接运行（1280×720）
godot --path godot-interactive-ground-fog --resolution 1280x720

# 无头验收（111 checks，末行 GROUND_FOG_SMOKE_OK）
godot --headless --path godot-interactive-ground-fog -s tools/smoke_ground_fog.gd

# 真实 GPU 交互读回（拨开 0.220 → 0.004，移除后回弹 0.296）
godot --path godot-interactive-ground-fog --resolution 1280x720 -s tools/probe_interaction.gd

# 性能（1280×720，中/高/低/仅场景/密度场）
godot --path godot-interactive-ground-fog --resolution 1280x720 -s tools/probe_ground_fog.gd

# 截图 / 10s 视频
godot --path godot-interactive-ground-fog --resolution 1280x720 -s tools/screenshot_ground_fog.gd
./godot-interactive-ground-fog/tools/build_media.sh        # 逐帧 30fps → MP4 + GIF
./godot-interactive-ground-fog/tools/verify.sh             # 全量门禁
```

要求 Godot **4.6.x**（GL Compatibility）。项目无第三方运行库、无外部贴图/模型；HUD 用系统字体。

## 渲染管线（一句话）

`WorldViewport(3D)` + `FogSim A/B(256² 乒乓：RG=流速, B=密度)` → `FogVolumeViewport(640×360 HDR-2D raymarch，输出散射+T)` → `全分辨率合成(scene×T + scatter)` → `HUD`。

- 仿真：半拉格朗日反向追溯 + 风/密度梯度涡量/旋涡/车体推力 + 基准 FBM 噪声回弹；旋涡带 age/life（2.6s，最多 8 个）。
- 体积：在 `y∈[0, 雾高度]` 薄板内沿视线步进，`density × heightProfile × detailNoise`，Beer–Lambert `exp(-σΔs)`；4 盏静态灯 + 车头灯动态暖光。
- 交互：玩家 + 4 台机器人打包为 `u_movers[8]`；车后窄尾流沟 + 边缘堆积；鼠标拖拽为径向/速度力。
- 关键 GL 坑：非 HDR 的 2D SubViewport 是 RGB10_A2（alpha 仅 2 bit + 抖动）；雾体 RT 必须 `use_hdr_2d = true` 才能精确存透射率。详见 TECH §4.1。

## 性能（Intel HD Graphics 6000 / 1280×720 / 垂直同步关）

| 质量档 | 平均 FPS | P95 | 说明 |
| --- | ---: | ---: | --- |
| 中（默认） | **38.7–46.1** | **25.2–31.4 ms** | 640×360 / 18 步 / 60Hz 仿真（两次采样） |
| 高 | 26.1–29.1 | 40.9–43.7 ms | 640×360 / 26 步 / 细节 3；出片档，共享负载下会跌破 30 |
| 低 | 60.3–69.4 | 20.8–22.2 ms | 480×270 / 10 步 / 30Hz 仿真 |
| 仅场景 | 75.3–82.4 | 15.3–20.4 ms | 雾体 pass 关闭 |

测试为共享 macOS 机器（同时有其它任务 worker），两次 240 帧采样，含 HUD；完整数字与口径见 [`docs/TECH.md`](docs/TECH.md) §7。默认中档两次均 ≥30 FPS；最低一次 avg 38.7 / P95 31.4ms。

## 已知限制

- 无严格对象级深度遮挡：GL Compatibility 不使用屏幕深度，雾是按解析 y 薄板合成；运动物体靠局部清雾保持清晰。
- 2.5D 无法做向上翻腾的烟柱（参考视频也明确说明）。
- 高质量档在共享负载下 26–29 FPS；默认中档两次采样均满足 30+。
- 参考视频为 Unity URP 且无源码，管线由烧录字幕/画面推断，不做逐像素复刻。

## 文档与证据

- 原理/时间码/映射：[`docs/原理拆解.md`](docs/原理拆解.md)
- 技术/性能/坑：[`docs/TECH.md`](docs/TECH.md)
- 迭代记录：[`docs/迭代记录.md`](docs/迭代记录.md)
- 原始验收输出：[`docs/verification.txt`](docs/verification.txt)
- 许可/来源：[`CREDITS.md`](CREDITS.md)

## 许可

代码、场景、车辆、机器人、着色器与程序化材质为原创；Godot 4.6 为 MIT。参考视频及其游戏内容仅用于研究，本项目不包含/不再分发其任何素材。详见 [`CREDITS.md`](CREDITS.md)。
