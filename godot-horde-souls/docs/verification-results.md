# 验收结果 · T-20261130-014

日期：2026-12-01 · 机器：Intel Core i7-5650U / Intel HD Graphics 6000 / Godot 4.6 stable / GL Compatibility

## 1. 无头回归

```bash
godot --headless --path godot-horde-souls --quit-after 600
```

结果：无 `ERROR` / `SCRIPT ERROR` 输出（0 条）。

## 2. Smoke

```bash
godot --headless --path godot-horde-souls -s tools/smoke_horde_souls.gd
```

末行：

```
HORDE_SOULS_SMOKE_OK checks=107
```

覆盖：精力消耗/回复、翻滚 i-frames、格挡/破盾、0.22s 弹反、非弹反招式、扇区多杀、
盾骸卫正面减伤/背面全伤/失衡/处决、锁定、三波推进、Boss 三阶段/加速/阶段检查点、
死亡/重生/完整重开、MultiMesh 结构、hit-stop 恢复、HUD/输入/资源。

## 3. 真实 GPU autoplay 完整局

```bash
godot --path godot-horde-souls --resolution 1280x720 -- --autoplay
```

原始日志：`docs/verification-autoplay.txt`。

```
AUTOPLAY wave_start index=1 husks=14 elites=0
AUTOPLAY wave_start index=2 husks=16 elites=1
AUTOPLAY wave_start index=3 husks=20 elites=2
AUTOPLAY boss_start hp=560
HORDE_SOULS_AUTOPLAY_WIN time=91.9 deaths=0 kills=54 parries=7
```

退出码 0；日志中 `ERROR` / `SCRIPT ERROR` 为 0 条。游戏从第 1 波打到 Boss 死亡并进入胜利结算，
用时 91.9s（游戏内计时），0 死亡。

## 4. 性能（真实窗口 1280×720）

工具：`godot --path godot-horde-souls --resolution 1280x720 -s tools/perf_horde_souls.gd`
原始 JSON：`docs/perf_horde_souls.json`；loadavg `3.31 4.29 4.48`；vsync off，`Engine.max_fps=0`。

最新一次（loadavg `3.54 3.94 4.81`）：

| 场景 | 敌人 | avg FPS | P95 | P99 | DC |
| --- | ---: | ---: | ---: | ---: | ---: |
| 第 3 波峰值 | 22 | 61.9 | 23.09 ms | 30.87 ms | 123 |
| Boss | 1 | 92.8 | 15.41 ms | 18.55 ms | 87 |
| 压测 32+2 | 34 | 64.4 | 20.45 ms | 25.12 ms | 123 |

较早一次（loadavg `3.31 4.29 4.48`）第 3 波为 51.0 FPS / P95 27.14 ms / P99 72.97 ms / 119 DC。
两次 P95 均 ≤ 33.3ms（30fps 硬线）；共享主机/GL 驱动有 15–20% 波动，P99 尖峰是已知风险。

## 5. 视觉证据

- 截图：`docs/shots/01_arena_wave.png` ~ `08_victory.png`，8 张 1280×720，真实 GPU SubViewport。
- 视频：`docs/horde_souls.mp4`（10.0s / 30fps / 1280×720 / 2.08MB）。
- GIF：`docs/horde_souls.gif`（10s / 12fps / 640 宽 / 约 2.8MB）。
- 截图工具：`HORDE_SOULS_SHOTS_OK count=8 size=(1280, 720)`。
- 视频由 Movie Maker 以 `--fixed-fps 30` 录制，ffmpeg 裁掉 1.6s 预热并编码。

## 6. 未测 / 限制

- 未测 1920×1080 原生窗口实时帧率（本机屏幕 1440×900）。
- 未做人类 playtest、音频、手柄、存档/设置、Linux/Windows 字体验证。
- 参考视频完整 1080p 下载受 B 站限速；拆解基于 119s 实帧 + 全片 5s 故事板。
