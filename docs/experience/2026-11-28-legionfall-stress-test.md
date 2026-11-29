# Legionfall 压测：共享主机 + 热漂移下的可复现做法（T-20261127-023）

- 2026-11-28，Godot 4.6 / GL Compatibility / Intel HD 6000（i7-5650U，4 线程）。
- 结论数字见 `godot-legion-td/docs/stress_T-20261127-023.md`：720p 只有基线 ~36.5–45.7fps；10 敌人 33.5；50 单位/敌人 14–17；100 单位 ~11；500 ~2；8 塔+20 敌人+10 单位 ~20；UI 5.2 vs HUD off 13.8。

## 有效做法

1. **固定逻辑步长**：`game.set_process(false)`，每渲染帧手动 `advance(1/60)`。低帧时游戏时间变慢，但每帧 CPU/GPU 成本是满的；压力夹具计数稳定、可复现。
2. **保持计数**：核心每帧回满、actor HP<50% 回满；这是“最大规模上限”，不是正常波次死亡曲线。报告里必须披露。
3. **重场景最后跑**：先把 baseline/10–100/塔/max/UI 测完，再跑 200/500/VFX。否则 500 场景把机器加热，后面的 30fps 边界行会被污染。
4. **720 与 1080 用两个 fresh 进程 + 冷却**，再用 `APPEND` 合并同一 JSON。同进程连续跑时，1080 基线从 ~39 掉到 22.4（HD 6000 热/功耗漂移）。
5. **日志写 load**：工具启动/结束打印 `sysctl -n vm.loadavg`；`docs/stress_logs/run_conditions.md` 记录人工 `uptime`。本次 load 2.6–9.1，同场景重复差 15–50%。
6. **指标要成组**：只报 FPS 会误判；同时报 P50/P95/P99、dc、`advance` 墙钟、对象/三角面、VRAM/static mem、节点/MeshInstance 数、实际计数。`ui_hud` 与 `ui_off` 同世界对照是隔离 HUD 成本的关键。

## 坑

- 低帧场景帧数少（500 规模 16–19 帧/8s），P95≈最大帧；要写 frames。
- 1080/720 的跨 run 比值会被 load/热漂移淹没；不要把它当干净 fill 结论。同进程 A/B 也会被“后半段更热”污染。
- `scaling_3d_scale` 在 host load 9.1 时 A/B 无效；必须在安静机器重测。
- GL Compatibility 无 GPU timer；只能从分辨率差/对照推断。
- 项目无物理节点，物理时间不是瓶颈；不要照搬“物理 CPU”模板。
