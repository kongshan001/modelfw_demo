# 2026-12-04 · 实时像素弹簧链复刻经验（T-20261204-006）

> 项目：`web-pixel-breath/`（原创机制复刻 PixelBreath 的弹簧/链/伪 3D 尾巴）
> 证据：`shots/verify-report.json`（45/45）、`shots/perf.json`（59.6 / 60.0 FPS）

## 5 条可复用结论

1. **链的卷曲必须按节累计。** `target_i = base + curl*i + wave` 才能让尾巴成 C 形；写成 `curl*u`（u=i/(n−1)）只会让整条链总共弯 `curl`，视觉上是光滑胡萝卜。改这一行前后差距最大。
2. **headful Playwright 的 FPS 会被窗口遮挡/后台节流污染。** 同一构建在 verify 里测到 29.7 FPS / P95 50 ms（loadavg 39），fresh 进程 + 反节流参数 + `bringToFront` 后是 59.6 FPS / P95 18.5 ms（loadavg 28.9）。性能必须单独脚本、记录 loadavg，不能拿截图里的 FPS 当结论。
3. **对照模式要缓存静态角色。** 双角色直接重画所有链会把 ops 从 ~2080 推到 ~3964；把静态角色缓存成 640×360 离屏图后，对照只有 ~2195 ops，60 FPS 仍成立。
4. **像素尾巴不能只画变半径胶囊。** 关节椭圆 + 外缘毛簇 + 深色环纹 + 小奶油尾尖，缺一个就会读成“大胡萝卜”；纯色 + 光滑 taper 尤其明显。
5. **截图时机要躲开状态窗口。** 尾巴前层在 0.7 Hz 下只持续 ~0.7 s，`waitForFunction(front)` + 截图耗时可能跨过阈值；把频率降到 0.2 Hz 再等待，前/后两张都稳定。攻击同理：t≈0.35 刀刃会横穿脸，等到 t≥0.55 的跟随帧更可读。

## 交付数字（可复核）

- 验收：45/45；0 console error/warning/pageerror；0 外部请求。
- 性能：待机 59.6 FPS / P95 18.5 ms / 2082 ops；对照 60.0 FPS / P95 18.5 ms / 2195 ops（headful Chromium，vsync off，fresh 进程）。
- 媒体：9 张 1280×720 截图；10.2 s MP4（719 KB）；2.31 MB GIF（820 宽 / 10 fps / 160 色）。
- 许可：参考视频只做研究；PixelBreath Apache-2.0（commit e27ad508）只读研究公式，未复制/再分发代码/示例角色/UI/媒体。
