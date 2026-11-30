# 性能预算模板

> 每个复刻任务在实现前填一次；验收后把实测值补在“实测”列。  
> 口径默认：Intel HD Graphics 6000 / macOS / Godot 4.6 GL Compatibility / vsync off / `Engine.max_fps=0`（仅工具）。

## 1. 设备与环境

| 项 | 值 |
| --- | --- |
| 机器/CPU/GPU | 例：MacBook Air 2015 / i7-5650U / Intel HD Graphics 6000 |
| 渲染器/API | 例：Godot 4.6 GL Compatibility / OpenGL 4.1 |
| 分辨率 | 1280×720（最低）/ 1920×1080（目标） |
| 窗口/离屏 | 真实窗口 / SubViewport（注明） |
| VSync / max_fps | off / 0（仅 probe） |
| MSAA / 阴影 / 后处理 | 开/关 + 参数 |
| 采样 | 预热 60 帧 + 8s；fresh 进程；记录 loadavg |

## 2. 规模与预算

| 项 | 最低 | 目标 | 峰值/硬上限 | 实测 |
| --- | ---: | ---: | ---: | ---: |
| 平均 FPS | ≥30 | 60+（2D/轻 3D） | — |  |
| P95 帧时间 | ≤33.3ms | ≤28ms | — |  |
| 1% low | ≥30fps | — | — |  |
| draw calls | 2D ≤150；低模 3D ≤300 | — | 450–550 |  |
| 每单位 dc | ≤6 | ≤2–4 | — |  |
| 节点数 | 不随单位数增长 | — | — |  |
| 三角面 | 按资产预算 | — | — |  |
| 显存/内存 | 按设备 | — | — |  |

## 3. 规模曲线（至少 4 点）

| 规模（单位/敌人/塔/VFX） | 分辨率 | avg | P95 | dc | 节点 | 备注 |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| 10 | 720p |  |  |  |  |  |
| 100 | 720p |  |  |  |  |  |
| 500 | 720p |  |  |  |  |  |
| 峰值 | 720p/1080p |  |  |  |  |  |

- 不只报通过点；失败点也要报。
- 重场景最后跑；1080p 与 720p 用 fresh 进程；共享主机记录 loadavg 与波动范围。

## 4. 降级顺序（从便宜到贵）

1. 720p / 降低内部 RT（例：640×360 → 480×270）。
2. 关阴影/后处理/Glow/DOF；降低 shadow map/split。
3. 降低规模上限（例：每边 1500 → 750–1000）。
4. 逻辑步 30→20→15Hz；关闭分离力/O(n²)。
5. 合并/实例化：MultiMesh、字体批处理、UI 图集、全局血条。
6. 降低 VFX 池/粒子数/透明 overdraw。
7. 最后才降美术分辨率/贴图；保留可读性。

## 5. 验收命令（示例）

```bash
godot --headless --path <proj> --quit-after 600
godot --headless --path <proj> -s tools/smoke_<name>.gd
godot --path <proj> --resolution 1280x720 -s tools/probe_<name>.gd
<PROJ>_1080=1 godot --path <proj> -s tools/probe_<name>_1080.gd
```

- 末行必须 `*_OK`；0 SCRIPT ERROR / 0 ERROR。
- 截图/录屏不当作性能；性能用独立 probe。
- 报告写：设备、分辨率、采样、avg/P95/1% low/dc/规模、loadavg、复现命令。

## 6. 结论模板

```text
结论：PASS / CONCERNS / FAIL
- 720p：avg __ / P95 __ / dc __（预算 __）
- 1080p：avg __ / P95 __ / dc __（预算 __）
- 规模曲线：10 __ / 100 __ / 500 __ / 峰值 __
- 降级：已启用 __；剩余风险 __
- 未测：__（NOT ASSESSED）
```
