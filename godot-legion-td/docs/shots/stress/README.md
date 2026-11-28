# Legionfall · stress evidence（T-20261127-023）

真实 GPU（Intel HD Graphics 6000，GL Compatibility，vsync off）截图，由
`tools/stress_legion_td.gd` 在每个 8s 采样结束后直接读 SubViewport 保存。
全部画面是真实运行渲染；不是 mockup。

## 720p（1280×720，26 张）

| 场景 | 文件 | 场景 | 文件 |
| --- | --- | --- | --- |
| 基线（8 塔 + 小队 + 第 4 波快照 + Q） | `baseline_720.png` | 10 单位 | `units_10_720.png` |
| 20 单位 | `units_20_720.png` | 30 单位 | `units_30_720.png` |
| 50 单位 | `units_50_720.png` | 100 单位 | `units_100_720.png` |
| 200 单位 | `units_200_720.png` | 500 单位 | `units_500_720.png` |
| 10 敌人 | `enemies_10_720.png` | 20 敌人 | `enemies_20_720.png` |
| 30 敌人 | `enemies_30_720.png` | 50 敌人 | `enemies_50_720.png` |
| 100 敌人 | `enemies_100_720.png` | 200 敌人 | `enemies_200_720.png` |
| 500 敌人 | `enemies_500_720.png` | 3 塔 | `towers_3_720.png` |
| 8 塔 | `towers_8_720.png` | 20 塔（12 座压测临时塔） | `towers_20_720.png` |
| max build（三入口 36 敌人） | `max_build_720.png` | swarm 200 | `swarm_200_720.png` |
| swarm 500 | `swarm_500_720.png` | VFX/弹幕 | `vfx_projectiles_720.png` |
| UI/HUD + 帮助 + 100 选中 | `ui_hud_720.png` | 同世界 HUD 关闭 | `ui_off_720.png` |
| 建造面板 | `ui_pad_720.png` | 升级三选一 | `ui_upgrade_720.png` |

## 1080p（1920×1080，关键场景 6 张）

`baseline_1080.png`、`max_build_1080.png`、`swarm_500_1080.png`、`units_500_1080.png`、
`ui_hud_1080.png`、`vfx_projectiles_1080.png`。

## 汇总图

`stress_summary.png` — 1600×1520，由 `tools/stress_plot.py` 从
`docs/stress_legion_td.json` 生成：单位/敌人 FPS 曲线、dc 曲线、塔规模、
p95 帧预算（sim vs 其余）、关键场景表。

## 夹具披露（不是正常玩法画面）

- 全部压力场景使用 debug 资源（999729 金币 / 99725 精粹）、人口可超过 12、准备计时固定 9999s；
  这些是为了让场景停在同一状态 8s。
- 敌人/单位 HP 被放大并在 <50% 时回满，计数保持恒定（最大规模压力，不是正常波次死亡曲线）。
- `towers_20` 的 12 座塔由工具直接实例化在固定坐标，不在 8 个建造点上、不走经济/出售逻辑。
- `ui_hud_720` / `ui_upgrade_720` / `ui_hud_1080` 打开 F3 调试层（FPS/dc 读数）；其余场景 F3 关闭。
- UI 升级场景的“第 0 波结束”与英雄阵亡/复活计时是压测夹具状态，不是一局真实结算。
- 截图中的“已建造·熔渣炮台”banner 来自建塔动作，不代表额外玩法事件。
