# 贴地交互雾 · Interactive Ground Fog

Godot 4.6 / GL Compatibility 的 **2.5D 平流雾** 技术复刻（T-012 首版，T-015 按美术复评整改为**清晨高调雾港**）：俯视 2D 密度/流速仿真（双 RT 乒乓、半拉格朗日回溯、风/推力/旋涡力场、尾流记忆）驱动一层贴地高度雾；车辆与鼠标经过时把雾拨开、留下软暗槽尾流，随后缓慢回弹到基准噪声场。全部场景/车辆/机器人/材质/着色器为程序化原创。

> 参考：B 站 BV1HJW36aEYT《40 秒看懂 Unity 贴地交互雾实现原理》（RepinSky），仅研究抽象机制；未复制视频代码/场景/素材。
> 原理与时间码： [`docs/原理拆解.md`](docs/原理拆解.md) · 技术细节： [`docs/TECH.md`](docs/TECH.md) · 迭代： [`docs/迭代记录.md`](docs/迭代记录.md) · 整改证据： [`docs/art-review/evidence-after.md`](docs/art-review/evidence-after.md)

## 效果展示

![3/4 高角度雾港](docs/screenshots/09_wake_overhead.png)
![垂直俯视：整场乳白雾幕](docs/screenshots/10_topdown.png)
![车后软暗槽尾流](docs/screenshots/04_wake.png)

10 秒演示（3/4 → 垂直俯视 → 贴地低机位；自动圆弧路线 + 鼠标拖拽）：

![10s 演示](docs/ground_fog_10s.gif)

MP4：[`docs/ground_fog_10s.mp4`](docs/ground_fog_10s.mp4)（1280×720 / 30fps / 10s）
整改前同机位对照：[`docs/screenshots_before/`](docs/screenshots_before/)（雾前/雾后、低机位、尾流、回弹、面板、流场、3/4、俯视）

## 视觉指标（T-015，1280×720 实测）

| 指标 | 整改前（T-014） | 整改后 |
| --- | ---: | ---: |
| 02 场地 L* p05/p50/p95 | 14.4 / 41.8 / 71.7 | **56.3 / 62.6 / 68.0** |
| 02 场地 `<L*30` / `>L*70` | 38.7% / 7.7% | **0.0% / 1.1%** |
| 10 俯视开敞区 L* / 乳白覆盖 | 20.5–25.5 / 0.0% | **60.6 / 92.7%** |
| 08 纵剖面跨度 / 16px 最大步进 | 66.1 / −13.6 | **15.1 / +4.6** |
| 远段雾色 vs `#8A9A97` | `#94A3AB` ΔE7.3 | **`#8A9796` ΔE1.8 / H175.1°** |
| 车下保留密度 / 尾流 ΔL* | 2% / −11…−21 | **47% / −3.9** |

完整 P0 矩阵与原始数据见 [`docs/art-review/evidence-after.md`](docs/art-review/evidence-after.md)。

## 玩法 / 操作

| 操作 | 作用 |
| --- | --- |
| `WASD` / 方向键 | 驾驶雾场作业车 |
| 鼠标左键拖拽 | 在地面上推/搅雾，留下短暂轨迹 |
| `C` | 切换 3/4 高角度（默认）/ 第三人称 / 贴地低机位 / 垂直俯视 |
| `空格` | 暂停/继续雾场仿真 |
| `R` | 重置雾场（回到基准噪声） |
| `H` | 隐藏/显示参数面板 |
| `1` / `2` / `3` | 低 / 中 / 高质量档 |
| `F1` | 成片 / 密度场 / 仅场景 / 仅雾体 |

参数台可实时调：雾高度、密度、消光、噪声尺度、细节量、交互半径、恢复速度、风强度、雾色、质量档、视图；右上角显示 FPS / 帧时间 / draw calls / 仿真状态。

## 运行

```bash
# 直接运行（1280×720，默认 3/4 机位）
godot --path godot-interactive-ground-fog --resolution 1280x720

# 无头验收（127 checks，末行 GROUND_FOG_SMOKE_OK）
godot --headless --path godot-interactive-ground-fog -s tools/smoke_ground_fog.gd

# 真实 GPU 交互读回（车下保留 47%；2.5s 1.05× / 6.5s 1.13×）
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

`WorldViewport(3D)` + `FogSim A/B(256² HDR-2D 乒乓：RG=流速, B=密度, A=尾流记忆)` → `FogVolumeViewport(640×360；高档 720×405；HDR-2D raymarch，输出散射+T)` → `全分辨率合成(scene×T + scatter)` → `HUD`。

- 仿真：半拉格朗日反向追溯 + 风/密度梯度涡量/旋涡/车体推力 + 基准 FBM 噪声回弹；尾流记忆（A 通道，0.18/s 衰减）让软暗槽保留数秒。
- 体积：在 `y∈[0, 5.2m]` 薄板内沿视线步进，`density × heightProfile × detailNoise`，Beer–Lambert `exp(-σΔs)`；灯 glow 整条射线只算一次；稳定 4×4 Bayer 抗条带。
- 交互：玩家 + 4 台机器人打包为 `u_movers[8]`；目标清薄（车下保留 43–50%）+ 尾流沟 + 边缘堆积；鼠标拖拽为径向/速度力。
- 关键 GL 坑：非 HDR 的 2D SubViewport 是 RGB10_A2（alpha 仅 2 bit + 抖动）；**雾体 RT 与仿真乒乓 RT 都必须 `use_hdr_2d = true`**。另外本机 canvas pass 为 sRGB 直出，雾色 uniform 写显示色。详见 TECH §4.1/§9。

## 性能（Intel HD Graphics 6000 / 1280×720 / 垂直同步关）

| 质量档 | 平均 FPS | P95 | 说明 |
| --- | ---: | ---: | --- |
| 中（默认） | **50.4**（verify 44.7） | **28.9 ms**（verify 30.5ms） | 640×360 / 24 步 / 60Hz 仿真 |
| 高 | **43.3**（verify 41.3） | **30.6 ms** | 720×405 / 32 步 / 细节 2；出片档 |
| 低 | **68.0**（verify 62.6） | **19.2 ms** | 480×270 / 12 步 / 30Hz 仿真 |
| 仅场景 | 73.5 | 17.9 ms | 雾体 pass 关闭 |
| 密度场 | 73.6 | 18.8 ms | 俯视密度/流速调试 |

测试为共享 macOS 机器（同时有其它任务 worker），独立复跑 loadavg≈3.6–3.9；verify 全量负载更高。完整数字与口径见 [`docs/TECH.md`](docs/TECH.md) §7。中档两次均 ≥30 FPS 且 P95 ≤33.3ms。

## 已知限制

- 无严格对象级深度遮挡：GL Compatibility 不使用屏幕深度，雾是按解析 y 薄板合成；高光学厚度下远处/物体被统一洗淡（与参考同语言），低机位仍有轻微横向明暗层（跨度 15.1、无 `<L*30`）。
- 2.5D 无法做向上翻腾的烟柱（参考视频也明确说明）。
- 尾流视觉 ΔL* −3.9 处于参考 −3.6…−9.5 的下沿；车下保留 47% / 回弹 1.05×/1.13× 为硬指标。
- 本机 GL Compatibility 直接光贡献≈0（ambient-only）；高调化靠环境光/反照率。换渲染器/机器需复测。
- 参考视频为 Unity URP 且无源码，管线由烧录字幕/画面推断，不做逐像素复刻。

## 文档与证据

- 原理/时间码/映射：[`docs/原理拆解.md`](docs/原理拆解.md)
- 技术/性能/坑：[`docs/TECH.md`](docs/TECH.md)
- 迭代记录：[`docs/迭代记录.md`](docs/迭代记录.md)
- 整改证据/P0 表：[`docs/art-review/evidence-after.md`](docs/art-review/evidence-after.md) · [原始 JSON](docs/art-review/evidence-after.json)
- 原始验收输出：[`docs/verification.txt`](docs/verification.txt)
- 许可/来源：[`CREDITS.md`](CREDITS.md)

## 许可

代码、场景、车辆、机器人、着色器与程序化材质为原创；Godot 4.6 为 MIT。参考视频及其游戏内容仅用于研究，本项目不包含/不再分发其任何素材。详见 [`CREDITS.md`](CREDITS.md)。
