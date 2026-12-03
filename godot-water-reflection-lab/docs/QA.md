# QA · Water Reflection Lab（T-20261204-003）

> 执行日期：2026-12-04 · 环境：macOS / Intel HD Graphics 6000 / Godot 4.6.stable / GL Compatibility
> 口径：真实 GPU；性能用独立 probe（vsync off，不用截图 FPS）。

## 1. 命令与结果

### 1.1 headless 启动（600 帧）

```bash
godot --headless --path godot-water-reflection-lab --quit-after 600
```

- rc=0；`grep -cE "SCRIPT ERROR|ERROR|SHADER ERROR"` = **0**。
- 末行示例：`WATER_LAB_READY water_pct=21.4 props=10 mirrors=13 rt=320x180 fish=3 leaves=8 build_ms=3011.6`

### 1.2 headless smoke（E0）

```bash
godot --headless --path godot-water-reflection-lab -s tools/smoke_water_reflection.gd
```

- rc=0；末行：**`WATER_REFLECTION_SMOKE_OK checks=195 failures=0`**
- 覆盖：视口 640×360 / RT 320×180 / 透明背景 / 镜像数 / 水体比例与深度/岸边/出水口流速；水面三层开关 + uniform；倒影四步开关 + uniform + 逐步对比 1–4；关倒影 RT UPDATE_DISABLED；涟漪池/峰值/重置；参数钳制；调试 1–4/RH 面板；雨 210 条/840 顶点/1 dc；昼夜；相机映射/缩放锚点；角色脚底轴/z 序；鱼/叶纹理；重置；18 个 shader uniform 存在；0 粒子节点。

### 1.3 真实 GPU autoplay（600 帧）

```bash
godot --path godot-water-reflection-lab --resolution 1280x720 --quit-after 600
```

- rc=0；`SCRIPT ERROR / SHADER ERROR / ERROR / WARNING` 均 **0** 条。
- 头部：`OpenGL API 4.1 INTEL-18.8.16 - Compatibility - Using Device: Intel Inc. - Intel(R) HD Graphics 6000`
- `WATER_LAB_READY ... build_ms=3210.8`

### 1.4 性能 probe（E2）

```bash
godot --path godot-water-reflection-lab --resolution 1280x720 -s tools/probe_water_reflection.gd
```

```text
PROBE base_avg=170.6 p95=8.99ms p99=11.10ms dc=110
PROBE case=default avg=170.6 p95=8.99 p99=11.10 min=73.3 dc_avg=110 dc_max=110
PROBE case=reflection_off avg=168.8 p95=9.93 p99=13.23 min=50.9 dc_avg=97 dc_max=97
PROBE case=rain_on avg=133.1 p95=11.64 p99=25.09 min=26.3 dc_avg=111 dc_max=111
PROBE case=ui_hidden avg=187.0 p95=8.52 p99=9.96 min=30.4 dc_avg=49 dc_max=49
WATER_REFLECTION_PROBE_OK
```

- 窗口 1280×720；世界 640×360；RT 320×180；vsync off；`Engine.max_fps=0`；60 帧预热；默认 8s、变体 4s；loadavg `5.24 5.79 7.15`（高负载）。
- 硬门槛 avg≥30 fps、P95≤33.3ms：**通过**。截图里的 FPS（1/9/16）是截图读回，不作为性能结论。

### 1.5 截图

```bash
godot --path godot-water-reflection-lab --resolution 1280x720 -s tools/screenshot_water_reflection.gd
```

- `SCREENSHOT_OK n=15 dir=res://docs/shots`
- 15 张 1280×720：01 hero、02 hero+UI、03 base、04 waves、05 foam、06–09 倒影逐步、10 mask、11 depth、12 RT 面板、13 night、14 rain、15 角色 2× 近景。

### 1.6 视频 / GIF

```bash
bash godot-water-reflection-lab/tools/build_media.sh
```

- `media/water_reflection_lab.mp4`：10.000s / 2.0MB / 1280×720 / 30fps（H.264）。
- `media/water_reflection_lab.gif`：5.9MB / 10.0s / 720×450 / 12fps / 80 色。
- 300 帧抓取完成：`WATER_REFLECTION_CAPTURE_OK frames=300`。

## 2. 视觉检查（人工）

- 已看：01/02/03/04/05/06/07/08/09/12/13/14/15，以及视频 4 个时间点帧。
- 通过项：
  - 三层可读：最深/浅水色有区分；岸边白线/泡沫；波纹在不同时间点移动/生灭。
  - 四步对比可读：06（镜像）明显强于 09（最终）；07 扰动后倒影边缘碎开；08/09 逐渐淡出。
  - 角色/风车/树/芦苇倒影清晰；角色倒影逐帧同步；风车底板倒影环可见。
  - RT 面板正确显示 320×180 镜像世界；掩码/深度调试可读。
  - 夜景/雨/交互涟漪无 SCRIPT ERROR。
- 未通过/未评估（NOT ASSESSED）：
  - 与原片逐像素色值/波形 A/B（原创场景，刻意不做 1:1）。
  - 22×11 基准格的像素级对照（默认 26×13；可用 `u_ripple_scale=0.846`，未单独出图）。
  - 出水口流速的视觉对照（默认镜头看不到右侧出水口；数据/smoke 已断言）。
  - 音频、1080p、长时间内存、手柄/无障碍、移动端。
  - 倒影 RT 的 1 帧延迟未量化。

## 3. 失败与修复记录

| 阶段 | 失败 | 修复 |
| --- | --- | --- |
| 首次 headless | shader fragment 使用 `return`（Godot 4.6 不允许） | 改 if/else 分支 |
| 首次 headless | RainLayer 未进树就 set_intensity → `_pos` 越界 | 先 add_child；_rebuild 空数组守卫 |
| 首次 GPU 预览 | 道具全部堆到世界顶部 | `shoreline_y` 扫描上限 60→180 格 |
| 角色/鱼 | texture size 0（Image 赋给 Texture2D） | 生成 ImageTexture 缓存 |
| 首启 | 6.5–9.7s | PackedByteArray 直写 → 1.4–3.2s |
| 视觉 | 点击涟漪粗白“面条” | 降梯度/阈值/高光强度；仍保留倒影扰动 |
| 视觉 | 小路断成斑块 | 点距 28→16px、块 5×5→7×7、cull 减小 |

## 4. 结论

- E0：headless 0 ERROR + 195 项 smoke 通过。
- E1：15 张真实 GPU 截图 + 10s MP4/GIF，链接见 README。
- E2：170.6 FPS / P95 8.99ms / dc 110（UI），远超 Intel 30fps 门槛。
- 未决：上面的 NOT ASSESSED 项；不影响本任务的核心验收。
