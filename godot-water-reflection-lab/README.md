# 水和倒影 · Water Reflection Lab

复刻 B 站《独立游戏 | 水和倒影》（BV13z1izHEAb）的**抽象技术**：水面三层 + 倒影四步，做成一个可交互的 2D 像素实验台。场景、角色、风车、鱼、UI 全部原创；只借鉴分层思路与参数。

- 引擎：Godot 4.6.stable · GL Compatibility · 2D
- 画面：世界 640×360 → 2× 最近邻 1280×720；倒影 RT 320×180
- 平台：macOS / Intel HD Graphics 6000 实测 **170.6 FPS / P95 8.99ms**（1280×720，vsync off）
- 任务：T-20261204-003（game-engineer）

## 效果展示

![正常场景：池塘、风车、钓手与倒影](docs/shots/01_hero_clean.png)

![参数台：三层 / 四步开关、滑块、调试与重置](docs/shots/02_hero_ui.png)

![倒影第 1 步：只做镜像 RT（脚底轴、风车单独底板）](docs/shots/06_refl_step1.png)

![10s 演示：白天 → 雨 → 夜](media/water_reflection_lab.gif)

- 完整视频：[`media/water_reflection_lab.mp4`](media/water_reflection_lab.mp4)（10.0s / 1280×720 / 30fps / 2.0MB）
- 更多截图（逐层、逐步、调试、夜景、角色近景）：[`docs/shots/`](docs/shots/)

## 运行

```bash
# 需要 Godot 4.6
godot --path godot-water-reflection-lab
```

无外部依赖；首次启动会程序化生成像素画与水体数据（约 1.4–3.2s）。

## 操作

| 输入 | 作用 |
| --- | --- |
| 左键点水面 | 生成涟漪（扰动倒影） |
| 右键 / 中键拖拽、WASD / 方向键 | 平移相机 |
| 滚轮 | 1× / 2× 整数缩放（以鼠标为锚） |
| Tab | 显示/隐藏参数台 |
| R / F / N | 重置 / 下雨 / 昼夜 |
| 1–4 | 倒影四步开关 |
| 5–7 | 水面三层开关 |
| 0 | 回到最终合成 |

## 水面三层（逐层可开关 / 调参）

| 层 | 做法 | 关键参数 |
| --- | --- | --- |
| ① 底色 + 深度 | 深度 ramp + 两层不同速度的 FBM/正弦漂移；深色 = 底色 ×0.88（−12%） | 浅/中/深三色、alpha 0.80–0.94 |
| ② 波纹 | 26×13 世界像素网格（可调回原片 22×11）；约 48% 格子有短波，4s 生灭；每格小环 | 波速 0.2–2.0、波纹尺度 0.5–2.0 |
| ③ 高光/泡沫/白边 | 岸边亮线 + 泡沫噪声带 + 2.4% 白色闪片 + 涟漪环高光 | 近白泡沫 `#dcf7f0`、闪片 `#f2ffff` |

## 倒影四步（逐步对比 / debug）

| 步 | 做法 | 关键参数 |
| --- | --- | --- |
| 1 镜像 RT | 每个贴水物件以脚底为轴镜像；专用 320×180 RT 相机；风车另绘“底板”倒影 | 脚底轴、半分辨率、关步时 RT UPDATE_DISABLED |
| 2 扰动 UV | `2.4·(0.6 sin + 0.4 sin)` 行位移 + 160×90 扰动场梯度；吸附 2 内部像素 | 扰动强度 0–2 |
| 3 岸线/深度遮罩 | 水 mask + 贴岸收敛 + 越深越淡 | 0→0.014 / 0.34→0.98 |
| 4 染色/菲涅尔/淡出 | 混水色 12%、×0.96、0.72 不透明、深水混 22%、伪菲涅尔 | 倒影不透明度 0–1 |

参数台还提供“逐步对比 0–4”和调试视图：水掩码 / 深度 / 扰动法线 / 倒影 RT 原图。

## 交互与生命

- 鼠标点击、雨滴、3 条锦鲤、钓手脚步、8 片落叶都写入同一张 160×90 涟漪场；倒影 UV 与高光同时响应。
- 钓手沿北岸行走（反射每帧同步）；风车叶片旋转；鱼会转向、摆尾、留下尾迹；落叶随流向漂移。
- 相机可平移/缩放；一键重置恢复相机、参数、图层、雨/夜与所有涟漪。

## 性能（Intel HD 6000 / 1280×720 / vsync off）

| 场景 | avg FPS | P95 ms | P99 ms | draw calls |
| --- | ---: | ---: | ---: | ---: |
| 默认（三层 + 四步 + UI） | **170.6** | **8.99** | 11.10 | 110 |
| 关倒影 | 168.8 | 9.93 | 13.23 | 97 |
| 雨 | 133.1 | 11.64 | 25.09 | 111 |
| 隐藏 UI | 187.0 | 8.52 | 9.96 | 49 |

- 数据：`docs/perf.json`；采样 loadavg 5.24（高负载），60 帧预热 + 8s/4s。
- 截图里的 FPS 是读回帧率，不作为性能结论。

## 复刻边界

- 只研究原片的抽象技术/视觉语言：三层水、四步倒影、脚底轴、0.6+0.4 sin/2.4px、12%/72%、22×11/4s、26 px/s 等。
- **不复制**作者的游戏/场景/角色/UI/品牌/素材；参考帧只在 `/tmp`，仓库无版权素材。
- 对照与差异：[`docs/复刻来源与效果对照.md`](docs/复刻来源与效果对照.md)；拆解：[`docs/参考拆解.md`](docs/参考拆解.md)。
- 已知限制：倒影 RT 可能晚 1 帧；默认 26×13 ≠ 22×11（`u_ripple_scale=0.846` 可调）；夜景是 tint + 2 glow；无音频。

## 工程与文档

- 实现/复用/新做/参数/坑：[`docs/TECH.md`](docs/TECH.md)
- 迭代记录：[`docs/迭代记录.md`](docs/迭代记录.md)
- 验收（smoke/性能/截图/媒体）：[`docs/QA.md`](docs/QA.md)
- 资产/许可：[`CREDITS.md`](CREDITS.md)

```text
scripts/  main / water_field / distortion_field / reflection_rig / pixel_scene / rain_layer / hud
shaders/  water_surface（三层 + 四步 + 调试）/ rain
tools/    smoke / probe / screenshot / capture / build_media.sh
```

## 验证命令

```bash
godot --headless --path godot-water-reflection-lab --quit-after 600
godot --headless --path godot-water-reflection-lab -s tools/smoke_water_reflection.gd
godot --path godot-water-reflection-lab --resolution 1280x720 -s tools/probe_water_reflection.gd
godot --path godot-water-reflection-lab --resolution 1280x720 -s tools/screenshot_water_reflection.gd
bash godot-water-reflection-lab/tools/build_media.sh
```

- `WATER_REFLECTION_SMOKE_OK checks=195 failures=0`
- `WATER_REFLECTION_PROBE_OK`
- `SCREENSHOT_OK n=15`
- `WATER_REFLECTION_CAPTURE_OK frames=300`

## 许可

- 代码/像素画/场景：本项目原创；Godot 4.6 MIT；无第三方运行时依赖。
- 参考视频版权归原作者，仅作技术研究；详见 [`CREDITS.md`](CREDITS.md)。
