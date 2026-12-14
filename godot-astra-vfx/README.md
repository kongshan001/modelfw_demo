# Astra VFX Lab · 星蚀 VFX Lab

> 任务 `T-20261215-001` · 复刻 B 站视频《用GPT6.3Astra在Godot里做特效》（`BV17kyPzKETN`）中演示的 17 个 Godot 特效条目
> Godot **4.6** · **GL Compatibility** · 1280×720 · 全原创程序化资产（无外部模型/贴图/字体/运行时库）

一个可交互的中文 VFX 实验室：17 条特效可单击/热键/自动循环演示，右侧 8 项参数实时可调，支持全屏演示与一键停止；所有 shader 时间由 uniform 驱动，截图 / 录像 / 冒烟都是确定性的。

## 效果展示

![圣裁·六曜天柱](docs/shots/01_holy_pillars.png)

![虚蚀·六门贯光](docs/shots/03_void_beams.png)

![金砂·ABC 三版同屏](docs/shots/14_gold_abc.png)

![13s 实机演示](docs/astra_vfx_demo.gif)

13.0 s 实机演示视频（17 条特效 × 23 帧 @30fps）：[`docs/astra_vfx_demo.mp4`](docs/astra_vfx_demo.mp4)

其余截图（每特效一张 + 参数台 / 全屏 / 调色演示，共 21 张）见 [`docs/shots/`](docs/shots/)。

## 运行

```bash
godot --path godot-astra-vfx --resolution 1280x720
# 首次检出若未导入：
godot --headless --path godot-astra-vfx --editor --quit
```

启动即进入自动演示（17 条循环）。

### 操作

| 操作 | 说明 |
| --- | --- |
| 点击左侧列表 / `↑↓←→` / `1–9` | 选择并试放特效 |
| `空格` 或点击画面 | 试放 / 重播当前特效 |
| `Esc` | 停止并关闭自动演示 |
| `A` / `L` / `F` / `R` | 自动演示开关 / 循环预览开关 / 全屏（隐藏面板）/ 重置参数 |
| 右侧 8 滑杆 | 强度 · 速度 · 寿命 · 数量 · 尺寸 · 色调 · 拖尾 · 震屏（实时作用于当前特效并有范围 clamp） |

### 覆盖清单（17 / 17，与视频顺序一致）

`圣裁·六曜天柱` · `炎爆·连珠火穹` · `虚蚀·六门贯光` · `赤裁·绯红天柱` · `弧焰·十二式同屏` · `星坠·七色同屏` · `冰火双陨·双系同屏` · `潮堇双陨·双系同屏` · `星核震落·双点错时` · `雷蚀双陨·双系同屏` · `元素箭雨·炎霜同屏` · `星蚀飞弹·黑核雷涡` · `金砂·五旋风阵` · `金砂·ABC 三版同屏` · `星幕·五盾同屏` · `三相·熔火燃身` · `焚震·裂地火浪`

逐条拆解/差异见 [`docs/参考拆解.md`](docs/参考拆解.md) 与 [`docs/复刻来源与效果对照.md`](docs/复刻来源与效果对照.md)。（视频菜单里出现但未演示的 `三相·绯红脉冲 / 霜垂冰封 / ABC 版` 等未复刻。）

## 性能与验证（实测）

Intel HD Graphics 6000 · 1280×720 · vsync off（`docs/perf.json`）：

- 逐特效平均 **73.4–164.9 fps**，最差 P95 **29.13 ms**，draw calls 135–201（`docs/perf.json`，loadavg 9.03；前一次 loadavg 8.1 为 100.9–176.2 fps / P95 18.52 ms）
- 整体 autoplay 118.4 fps / P95 12.14 ms（前一次 103.0 fps / P95 17.14 ms）

```bash
godot --headless --path godot-astra-vfx --editor --quit            # 导入 0 ERROR
godot --headless --path godot-astra-vfx -s tools/compile_shaders.gd # 14/14 shader
godot --headless --path godot-astra-vfx -s tools/smoke_astra_vfx.gd # ASTRA_VFX_SMOKE_OK checks=298 failures=0
godot --headless --path godot-astra-vfx --quit-after 600            # 0 ERROR
godot --path godot-astra-vfx --resolution 1280x720 --quit-after 600 # GPU autoplay 0 ERROR
godot --path godot-astra-vfx --resolution 1280x720 -s tools/probe_astra_vfx.gd      # ASTRA_VFX_PROBE_OK
godot --path godot-astra-vfx --resolution 1280x720 -s tools/screenshot_astra_vfx.gd # 21 张截图
bash godot-astra-vfx/tools/build_media.sh                           # 13s MP4 + GIF
bash godot-astra-vfx/tools/verify.sh                                # ASTRA_VFX_VERIFY_OK
```

## 目录

```
godot-astra-vfx/
├─ scenes/       main.tscn（主场景）· demo.tscn（13s showreel）
├─ scripts/      main.gd · fx_catalog.gd · fx_rig.gd · fx_stage.gd · fx_mesh_lib.gd · fx_ui.gd · character.gd · demo_showreel.gd
├─ shaders/      14 个原创 .gdshader（见 docs/TECH.md §5）
├─ tools/        smoke / probe / screenshot / compile_shaders / build_media.sh / verify.sh
└─ docs/         参考拆解.md · TECH.md · 迭代记录.md · 复刻来源与效果对照.md · perf.json · shots/ · astra_vfx_demo.mp4/.gif
```

## 文档

- [`docs/参考拆解.md`](docs/参考拆解.md) — 视频时间线、17 条特效拆解、配色、未复刻项（参考帧仅本地）
- [`docs/复刻来源与效果对照.md`](docs/复刻来源与效果对照.md) — 来源 / 原效果 / 我们的实现 / 差异 / 许可边界
- [`docs/TECH.md`](docs/TECH.md) — 架构、shader 清单、池化 rig、GL Compatibility 踩坑、性能与验收
- [`docs/迭代记录.md`](docs/迭代记录.md) — R0–R6 每轮改动与证据
- [`CREDITS.md`](CREDITS.md) — 原创资产与工具许可

## 已知限制

- 近似复刻而非 1:1：人物为原创低模几何角色（视频为授权模型）；弧焰/金砂/星核细节较视频简化；无后处理 Bloom（GL Compatibility 下靠加色叠层）。
- 高参数组合（强度≥1.5 且尺寸≥1.5）会偏白过曝；切换特效的瞬间存在个别单帧尖峰（均值/P95 远高于 30 fps 线）。
- UI 中文用系统 `SystemFont` 回退，不打包字体；无音频复刻；未做独立 QA / 美术复评（自测交付）。
