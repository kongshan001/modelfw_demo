# GT-G02 · Legionfall：RTS + 塔防 + 肉鸽的结构与性能教训

- 领域：gameplay · RTS / 塔防 / 肉鸽
- 引擎/版本：Godot 4.6 stable · GL Compatibility · 1280×720 / 1920×1080
- 来源任务：T-20261127-017（failed）→ T-20261127-018（续跑，done）→ T-20261127-019（美术 brief）→ T-20261127-020（美术 pass）→ T-20261127-021（QA，REJECT）→ T-20261127-022（AD 复评，REJECT 6.4/10）→ T-20261127-023（压力测试）
- 状态：**已实现；内部 demo 可玩；外放 REJECT（6.4/10）**
- 适用：RTS/塔防/肉鸽混合的原型；需要框选/编队/建造/波次/三选一/英雄技能/核心血量/胜负/重开；需要理解“美术合并 ≠ 峰值性能”。
- 不适用：需要 NavMesh 寻路、复杂地形、多人联网、写实资产；500 单位同屏的 30fps 承诺。

## 1. 问题

RTS+TD+rogue 的垂直切片要同时跑：单位选择/框选/移动/攻击移动、造兵、塔建/升/卖、索敌、核心、波次、三选一、胜负/重开、强化、UI 点击。常见失败是“每单位 Node + 每单位 MeshInstance”，单位数一上来 draw call 爆掉；美术合并能救基线，但峰值仍可能被结构卡死。

## 2. 方案 / 公式 / 参数

### 2.1 可玩循环（T-018 续跑）

- 3D 俯视战场；RTS 层：左键选择/框选、右键移动/攻击移动、A+左键攻击移动、Ctrl+1/2/3 编队、建造面板 1/2/3（选中空建造点直接建塔，否则呼叫编队）。
- 塔防/经济/波次：3 塔 × Lv1–3、购买小队即时招募、兵营集结点/英雄复活点；6 波 + 三选一强化；核心 HP/人口/波次进度。
- 肉鸽：每波后三选一（强化链必须真正生效；T-018 修过“强化生命未继承新兵/暮霜附魔只影响冰塔”等）。
- 输入顺序：Upgrade/Win/Lose 模态优先 → 键盘快捷键 → UI 阻挡区 → 世界点击/框选；`ui.is_point_blocked` 拦截顶部栏/底栏/小地图/帮助/面板。
- 验收工具：smoke 80 项；全流程机器人 8 塔 Lv3 + 招募 + 自动三选一，6 波全清；perf/stress/screenshot/video。

### 2.2 美术 pass 的结构合并（T-020）

- `scripts/legion_mesh_kit.gd`：程序化低模**顶点色合并器**。每个 body/arms/2 legs/glow/shadow 各 1 个 `ArrayMesh` + 1 材质，把一个单位从 20+ 个 MeshInstance 降到约 6 个 draw；静态遗迹/树/浮岩/远景合并成 1 个 mesh，雾改 1 个 MultiMesh，车道床/余烬各 1 个 mesh。
- 4 玩家角色（筝盾卫士/横向弩弩手/立杖术士/翼肩披风英雄）、3 敌人（骨甲裂爪/尾炮酸刺/熔炉巨像）、3 塔 × Lv1–3 + 等级旗标、3 种原创传送门、7m 核心 + 30/66% 血量态、建造幽灵预览、伤害数字、死亡余烬、Q 三环+余烬、每单位接触影。
- UI 1280×720 设计（1080=1.5×）；HUD 面积 **24.8%**；最小字 12（热键/装饰），关键 16–22；对比 ≥5.33:1；SEED/FPS/DC 移入 F3 调试层。
- 美术读数：地表 L*19.3、石道 37.1（Δ17.8）、敌人 vs 地表 Δ22.4、玩家 vs 地表 Δ46.0；玩家职业剪影最大 IoU 0.586、敌人 0.602；Q 近白 0.011%；全屏 >245 最高 0.69%。

### 2.3 压测夹具（T-023）

- `tools/stress_legion_td.gd`：26 场景 × 720/1080，8s/场景，固定 `1/60` 逻辑步长，JSON/CSV/截图，`LEGION_STRESS_APPEND` 合并两次 fresh run。
- 夹具：核心每帧回满、actor HP<50% 回满，保持计数恒定；debug 资源/绕过人口；20 塔由工具临时实例化。测的是**上限压力**，不是正常波次平均并发。
- 重场景最后跑；1080 基线在 720 阶段跑完 500 规模后会热漂移（~39 → 22.4），发表数据用两个 fresh 进程。
- 记录 loadavg（2.6–9.1）；重复测量差 15–50%（多数 25–40%）。

### 2.4 性能预算（T-019 P0-5 + T-023 实测）

- 720p 30fps 按“10 单位 + 10 敌人 + 3 塔”承诺；8 塔 + 20 敌人按 ~20fps 预算；峰值要 MultiMesh/全局血条/UI 缓存后才谈 30fps。
- 每单位 dc：合并后 ≤6，目标 ≤2–4；峰值硬上限 450–550。
- UI 帮助层使 720 帧时间 +120ms；HUD 5.2 vs HUD off 13.8 FPS（T-023）。
- O(n²) 分离在 500 单位 sim avg 262ms（占帧 >50%）、200 规模 ~42ms；10–100 规模渲染/dc/VFX 主导；物理节点 0。

### 2.5 失败/续跑

- T-017 failed（API Connection closed）留下 5200 行不可启动草稿：多处 `:=` 对 Variant 推断失败、`LegionWorld.CORE_POS` 未注册、`MultiMesh.visible` 每帧报错、无验收工具。
- T-018 续跑：修全部 parse/runtime 错误、重开冷却、强化生命继承、附魔作用域、freed target、banner 穿透模态；补 smoke/run/perf/screenshot/video；从不可启动到 smoke 80/80、6 波通关、1080p 36.8 FPS。

## 3. 参考实现

| 文件 | 作用 |
| --- | --- |
| [`godot-legion-td/scripts/legion_game.gd`](../../../godot-legion-td/scripts/legion_game.gd) | 游戏主控、选择/框选/输入/波次/胜负 |
| [`godot-legion-td/scripts/legion_actor.gd`](../../../godot-legion-td/scripts/legion_actor.gd) | 单位/攻击/寻路/接触影 |
| [`godot-legion-td/scripts/legion_tower.gd`](../../../godot-legion-td/scripts/legion_tower.gd) | 塔/建造/升级/索敌 |
| [`godot-legion-td/scripts/legion_mesh_kit.gd`](../../../godot-legion-td/scripts/legion_mesh_kit.gd) | 顶点色合并器（单位/静态遗迹/雾/车道） |
| [`godot-legion-td/scripts/legion_ui.gd`](../../../godot-legion-td/scripts/legion_ui.gd) | HUD/建造/三选一/工具提示 |
| [`godot-legion-td/tools/smoke_legion_td.gd`](../../../godot-legion-td/tools/smoke_legion_td.gd) | 80 项 smoke |
| [`godot-legion-td/tools/stress_legion_td.gd`](../../../godot-legion-td/tools/stress_legion_td.gd) / [`stress_plot.py`](../../../godot-legion-td/tools/stress_plot.py) | 26 场景压测/汇总图 |
| [`godot-legion-td/docs/TECH.md`](../../../godot-legion-td/docs/TECH.md) | §1–§13 架构/实测/美术/QA/复评/压测 |
| [`godot-legion-td/docs/stress_T-20261127-023.md`](../../../godot-legion-td/docs/stress_T-20261127-023.md) | 规模矩阵/瓶颈/优化建议 |
| [`godot-legion-td/docs/art-review-final-T-20261127-022.md`](../../../godot-legion-td/docs/art-review-final-T-20261127-022.md) | 6.4/10 REJECT、P0/P1 |

## 4. 性能与证据【事实】

| 阶段 | 场景 | 分辨率 | avg FPS | P95 | draw calls | 来源 |
| --- | --- | --- | ---: | ---: | ---: | --- |
| T-018 基线 | 8 塔 Lv3 + 第 4 波 + 小队 + Q | 1080p | 36.8 | 36.73ms | 727 | T-018 / TECH §7 |
| T-018 基线 | 同上 | 720p | 38.2 | 35.38ms | 714 | 同上 |
| T-020 美术后基线 | 同上 | 1080p | **41.1** | 29.70ms | **292** | T-020 |
| T-020 美术后基线 | 同上 | 720p | 55.6 | 22.05ms | 292 | 同上 |
| T-020 峰值 | 44 玩家 + 20 敌人 + 8 塔 Lv3 + Q | 1080p | **25.2** | 49.96ms | 639 | 同上 |
| T-022 AD 峰值 | 44 单位 + 12 活敌人 + 8 塔 | 1080p | **22.4** | 57.42ms | 642 | T-022 |
| T-023 压力矩阵 | 基线 | 720p | 36.5（36.5–45.7） | 34.85ms | 295 | T-023 |
| T-023 规模 | 10/50/100/500 单位 | 720p | 26.4 / 16.3 / 10.7 / **2.0** | — | — | 同上 |
| T-023 规模 | 10/50/100/500 敌人 | 720p | 33.5 / 17.0 / 10.9 / 2.1 | — | — | 同上 |
| T-023 塔 | 3/8/20 | 720p | 23.9 / 20.4 / 16.0 | — | — | 同上 |
| T-023 UI | HUD vs HUD off | 720p | **5.2 vs 13.8** | — | — | 同上 |

- smoke 80/80；全流程 6 波 WIN / 131 kills / 129.8s；headless 600 帧 0 ERROR/WARNING。
- QA/AD 结论：**REJECT**。P0：峰值 22.4 FPS / P95 57.42 / 642 dc；per-unit Node 13/8；47 处 12–15px 文本、`start_wave 74×28`、`hero_skill 118×23`；前摇 3 帧/支撑相 0.067s；出生三段/beacon；96m 28/26/32/31 与 25% 5–8px；默认 01 无门。
- 独有发现：`03_hero_skill` HUD 显示 Q 冷却 20s、画面无 9m 三环，所以 Q 近白读数不能作为通过证据。

## 5. 坑 / 限制

1. **美术合并救基线，不救峰值**：727→292 dc 是真实进步，但峰值仍 639/642 dc、22–25 FPS；要 30fps 必须 MultiMesh/全局血条/UI 合批/LOD。
2. **per-unit Node**：guard 13 nodes/8 MeshInstance、hero 15/9、crawler 11/7；100 单位 1204 dc、500 单位 4287 dc。
3. **只看平均 FPS 会误判**：1080p 36.8 看似过 30，P95 36.73ms 已低于 30fps。
4. **共享主机负载**：load 2.6–9.1，重复测量差 15–50%；必须记录 loadavg/fresh 进程/重场景最后跑。
5. **HUD 帮助层很贵**：720 帧时间 +120ms；HUD 5.2 vs 13.8 FPS；需要脏区/缓存/降低刷新。
6. **O(n²) 分离**：500 单位 sim 262ms；高密度要空间哈希/关闭分离/减少迭代。
7. **数值未平衡**：8 塔 Lv3 + 10 单位可轻松通关；需要难度曲线/塔位收益测试。
8. **寻路是直线 + 分离**：没有 NavMesh；单位可能被岩石边缘阻挡。
9. **失败残留**：T-017 的 5200 行草稿不能直接重写；先盘点/修复再补功能。
10. **美术/QA 结论不可自签**：T-021/T-022 独立发现 Q 特效缺失、峰值红灯；实现者自评会漏。

## 6. 复用 checklist

- [ ] 先做可运行闭环（选择/移动/建造/波次/胜负/重开），再谈美术/性能。
- [ ] 单位/塔/敌人从第一天就按“合并 mesh/实例化”设计；不要先 per-unit Node 再改。
- [ ] 压测独立任务：固定逻辑步长、保持计数、fresh 进程、记录 loadavg、重场景最后跑。
- [ ] 报 avg + P95 + 1% low + dc + 规模曲线；不只报平均 FPS。
- [ ] 基线/峰值分开验收；美术 pass 的 brief 写明“基线通过 ≠ 峰值通过”。
- [ ] HUD 用脏区/缓存/10Hz 刷新；帮助层单独测。
- [ ] 600+ 单位同屏先做 MultiMesh/空间哈希/全局血条，再承诺 30fps。
- [ ] QA/AD 独立；P0 全关才签样；美术通过项不能抵消性能红灯。

## 7. 许可 / 来源

- 玩法/场景/角色/塔/UI/数值：本项目原创；参考视频只研究塔防/RTS/三选一的抽象循环，未复制 Warcraft/《军团塔防》素材/UI/关卡/品牌。
- Godot 4.6 MIT；无第三方运行库。
- 复用结构/预算时，在目标项目 `CREDITS.md` 注明 `game-tech/GT-G02` 与 T-20261127-020/023；外放结论引用 T-20261127-022。
