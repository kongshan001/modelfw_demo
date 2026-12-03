# 验证记录 · 像素鱼 · 流体与脊柱波

- 日期：2026-12-04
- 设备：Intel HD Graphics 6000（OpenGL 4.1 INTEL-18.8.16）· macOS · Godot 4.6.stable
- 说明：本机为共享构建机，同一时段有其他 worker 的 ffmpeg/Godot 任务；性能样本必须连同 loadavg 阅读。

## 1. Headless 启动（600 帧）

```bash
godot --headless --path godot-pixel-fish-fluid --quit-after 600
```

结果：0 ERROR / 0 WARNING；`EXIT=0`。原始日志 [`verification_headless.txt`](verification_headless.txt)。

## 2. Headless smoke（40 checks）

```bash
godot --headless --path godot-pixel-fish-fluid -s tools/smoke_pixel_fish.gd
```

```text
SMOKE elapsed=1850ms checks=40 fails=0
PIXEL_FISH_SMOKE_OK checks=40
EXIT=0
```

覆盖：流体网格/步进/脉冲/阻力衰减/涡量/障碍/边界/纹理上传；脊柱 7 节/行波摆动/头稳/朝向速度/摆幅参数；悬停/冲刺/惊吓三态；boids 分离；食物取食；惊吓逃离；石头避障；池壁；参数上下限；固定种子确定性。
原始日志 [`verification_smoke.txt`](verification_smoke.txt)。

## 3. 真实 GPU autoplay（600 帧）

```bash
PIXEL_FISH_AUTOPLAY=1 godot --path godot-pixel-fish-fluid --quit-after 600
```

结果：0 ERROR / 0 WARNING；渲染器 GL Compatibility，Intel HD 6000。原始日志 [`verification_gpu_autoplay.txt`](verification_gpu_autoplay.txt)。

## 4. 真实 GPU 性能（1280×720 · vsync off · `Engine.max_fps=0`）

| 样本 | 文件 | loadavg | avg | P95 | P99 | DC | 鱼 | 网格 |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | --- |
| **12 鱼 · 通过** | [`perf_pixel_fish_12_run1.json`](perf_pixel_fish_12_run1.json) | 4.43/7.89/9.94 | **68.01 FPS** | **24.58 ms（40.7 FPS）** | 31.48 ms（31.8 FPS） | 167 | 12 | 64×36 |
| 12 鱼 · 负载复跑 | [`perf_pixel_fish_12_load7.json`](perf_pixel_fish_12_load7.json) | 6.89/7.83/8.98 | 36.75 FPS | 37.41 ms | 53.3 ms | 167 | 12 | 64×36 |
| 20 鱼 · 负载复跑 | [`perf_pixel_fish_20_load8.json`](perf_pixel_fish_20_load8.json) | 7.79/8.05/9.08 | 17.92 FPS | 78.59 ms | 96.8 ms | 183 | 20 | 64×36 |

- 通过样本：预热 90 帧 + 480 帧，1% best 6.996ms，最差帧 33.03ms。
- 负载复跑与 fluid step 膨胀（9.25→18.07/26.98ms）强相关，判定为外部抢占，不作为放行依据。
- 20 鱼：NOT ASSESSED（安静环境未取得有效样本）；CPU 预算见 [`TECH.md`](TECH.md) §8.3。

## 5. CPU 基准（headless）

```bash
godot --headless --path godot-pixel-fish-fluid -s tools/bench_pixel_fish.gd
```

```text
full_step avg_ms=10.292
advect avg_ms=4.592
vorticity avg_ms=1.094
diffuse avg_ms=2.286
curl avg_ms=0.626
upload avg_ms=1.429
fish20 avg_ms=0.644
```

优化前同脚本 full_step 37.569ms（advect 18.848 / diffuse 9.408 / ambient 2.193 / curl 1.762 / upload 2.500 / fish20 0.966）。

## 6. 截图与视频

```bash
godot --path godot-pixel-fish-fluid -s tools/capture_pixel_fish.gd
PIXEL_FISH_AUTOPLAY=1 godot --path godot-pixel-fish-fluid --write-movie /tmp/pixel_fish.avi --fixed-fps 30 --quit-after 300
```

- 截图：9 张 1280×720，`err=0`，[`shots/`](shots/)；原始日志 [`verification_capture.txt`](verification_capture.txt)。
- 视频：300 帧 @30fps = 10.0s；CPU render 2.43ms/帧；编码 62.9ms/帧（Movie Writer，非性能基准）。
- 输出：[`media/pixel_fish_10s.mp4`](media/pixel_fish_10s.mp4)（3.3MB）、[`media/pixel_fish_6s.gif`](media/pixel_fish_6s.gif)（4.2MB）。
- 原始 Movie Writer 日志 [`verification_movie.txt`](verification_movie.txt)。

## 7. 结论

- 硬门禁：headless 600 0 ERROR；smoke 40/40；真实 GPU autoplay 0 ERROR；截图/视频齐全。
- 性能：12 鱼通过 Intel 30fps+（P95 24.58ms / P99 31.48ms）；20 鱼受共享机负载影响未评估；CPU 预算约 3.7ms/帧模拟。
- 已知风险见 [`TECH.md`](TECH.md) §9。
