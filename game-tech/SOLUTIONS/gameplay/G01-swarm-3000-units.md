# GT-G01 · Swarmforge 3000 单位：扁平数组 + MultiMesh + 字体批处理

- 领域：gameplay · 大规模单位 / 性能
- 引擎/版本：Godot 4.6 stable · GL Compatibility · 1280×720 / 1920×1080
- 来源任务：T-20261126-017（玩法/规模，done）→ T-20261126-025（brief）→ T-20261126-026（美术/实例化，done）→ T-20261126-033（3D 压测，**failed/WIP**）
- 状态：**2D 生产级已验证；3D 实验 WIP**（不要把 3D WIP 指标当已验收）
- 适用：自走棋/自动战斗/大量同屏单位（1000–3000），需要 CPU 逻辑 + 1–2 个 draw call 渲染。
- 不适用：需要逐单位 Node/复杂骨骼动画/高保真近景；3D 阴影/材质多样性很高的场景。

## 1. 问题

自走棋“三合一/百倍洪流”会把单位数推到 3000。逐单位 `Node2D` + `Sprite2D` 会产生数千 draw call 和 CPU 更新；每帧逐实例 `set_instance_transform_2d` 也会把主线程拖死。目标是：**节点数不随单位数增长、逻辑可复现、2D 1080p 3000 单位 ≥30fps**。

## 2. 方案 / 公式 / 参数

### 2.1 数据布局与逻辑步

- 单位存**扁平 `Packed*Array`**：位置/速度/HP/ATK/阵营/职责/冷却等；连续侧区间（每侧 1500 上限）+ 空间哈希索敌。
- 逻辑步自适应：1000 单位 10Hz→7.1Hz；3000 单位 10Hz→**5Hz**；渲染插值保持平滑。
- 3000 目标实际 **2932** 单位（每边 1500 上限的取整分配）。
- `sim_ms/tick`：98 单位 0.70ms、977 单位 3.37ms、2932 单位 **11.09ms**（5Hz ≈5.5% CPU/秒）；单位 buffer 上传 3.12ms/帧。
- 高密度关闭分离力：3000 sim 约 98ms/tick → 44ms/tick（与负载有关，趋势稳定）；连续侧区间 + 每 tick 去掉 hp 汇总省一半循环。
- 战斗视图 **9 个子节点**（舞台 1、旗 4、雾 2、单位 MultiMesh 1、FX MultiMesh 1），100/1000/3000 都不变；总量 108 节点含 UI。

### 2.2 单位渲染：1 个 MultiMesh + 逐实例 atlas/帧/闪白

- Atlas：`assets/art/units/unit_atlas_10x12_768x640.png`，768×640，10 行（卡）× 12 列（帧），64 px/单元。帧表：0–1 待机、2–3 移动、4–6 攻击（0.08/0.06/0.10s）、7–9 死亡（0.06s/帧）、10 生成、11 精英；右向绘制，敌方 transform X 取负镜像。
- `MultiMeshInstance2D` + `TRANSFORM_2D` + `use_colors` + `use_custom_data`；每实例 **16 floats**：8 transform + 4 color + 4 custom；3000 实例约 192 KB。custom = `(卡0–9, 帧0–11, 闪白0–1, 编码0–3)`；编码 bit0=金卡、bit1=阵营。
- `unit_atlas.gdshader` 读 `INSTANCE_CUSTOM` 生成 atlas UV；`COLOR` 做阵营 tint；片元画底座形（友军圆环/敌军 chevron）、命中闪白；金卡金色冠标 + 金环 + 暖调。
- 动画 20Hz 状态机；攻击由 `cooldown` 上升沿触发；死亡 3 帧 + 消散，0.18s 后隐藏；只更新存活单位，不新增 Node。
- `UNIT_QUAD=9` design px；`scale = base_scale(1.45-n/6500, clamp 0.92–1.45) × clamp(size_mul,0.84–1.30) × (1.04 金卡)`；3000 单位约 10–16px，27 单位 18–25px；**不启用 mipmap**（atlas 逐格 UV 在低 mip 会跨格渗色）。
- 接触影烘焙进每帧底部（不额外开 shadow MultiMesh），省 1 dc + 3000 实例上传。

### 2.3 VFX / 环境 / UI

- VFX：`vfx_atlas_96x192.png`（3 帧 × 6 类），`FX_MAX=1000`，1 draw call；事件 `shot/hit/死亡/生成/胜利`；所有 FX 为 pool slot，无 per-effect Node；暂停冻结、不重写 buffer。
- 环境：烘焙舞台 `arena_1800x570.png` + 4 旗 + 2 雾，环境层 **7 dc**（≤15）；旗/雾小面积 overdraw。
- 卡牌/UI：卡面 atlas 1024×768；主题色 TEXT `#e6f2fa` 15.28:1、MUTED 6.89:1、DIM 5.20:1、GOLD 9.43:1、CYAN 10.48:1、RED 5.87:1、VIOLET 8.23:1；图标 17 个 20px。
- **字体批处理**：Noto Sans SC 子集（OFL，244KB，740 字形）+ Oxanium SemiBold（OFL，28KB）；从 `SystemFont` 换为打包 `FontFile` 后 UI 文本批处理，draw calls **739 → 123–125**，是 FPS 提升主因之一。新文案需重新子集化。

### 2.4 优化贡献排序（按收益）

1. MultiMesh buffer：3000 单位从逐实例 `set_instance_transform_2d`（约 36.7ms/帧）→ 连续 buffer（约 7.4ms/帧）。
2. 高密度关闭分离力：98ms → 44ms/tick。
3. 连续侧区间 + 每 tick 去掉 hp 汇总。
4. 自适应逻辑步 10Hz→5Hz。
5. 战斗阶段收起卡牌详情，减少 UI dc。
6. 背景线合并 `draw_multiline`、预分配 FX 池、颜色只在编队时写。
7. 打包字体替代 SystemFont（739→125 dc）。
8. FX 连续 16-float buffer（每效果 3 次 API → 1 次）。
9. 单位动画 20Hz、只写存活单位。
10. 烘焙接触影/环境纹理。

## 3. 参考实现

| 文件 | 作用 |
| --- | --- |
| [`godot-swarm-autobattler/scripts/swarm_state.gd`](../../../godot-swarm-autobattler/scripts/swarm_state.gd) | 扁平数组、商店/升本/三合一/洪流/阵容码 |
| [`godot-swarm-autobattler/scripts/swarm_battle.gd`](../../../godot-swarm-autobattler/scripts/swarm_battle.gd) | 自动战斗、空间哈希、索敌/结算 |
| [`godot-swarm-autobattler/scripts/swarm_battle_view.gd`](../../../godot-swarm-autobattler/scripts/swarm_battle_view.gd) | 2D MultiMesh 单位/FX/环境/9 节点 |
| [`godot-swarm-autobattler/assets/shaders/unit_atlas.gdshader`](../../../godot-swarm-autobattler/assets/shaders/unit_atlas.gdshader) | 逐实例 atlas/帧/闪白/底座 |
| [`godot-swarm-autobattler/scripts/swarm_battle_view_3d.gd`](../../../godot-swarm-autobattler/scripts/swarm_battle_view_3d.gd) | 3D MultiMesh 实验（WIP） |
| [`godot-swarm-autobattler/tools/perf_swarm.gd`](../../../godot-swarm-autobattler/tools/perf_swarm.gd) / [`perf_swarm_3d.gd`](../../../godot-swarm-autobattler/tools/perf_swarm_3d.gd) | 2D/3D 性能采样 |
| [`godot-swarm-autobattler/tools/smoke_swarm_battler.gd`](../../../godot-swarm-autobattler/tools/smoke_swarm_battler.gd) | 123 项 smoke |
| [`godot-swarm-autobattler/docs/TECH.md`](../../../godot-swarm-autobattler/docs/TECH.md) | §4 战斗、§7 实例化、§8 性能、§9 测试 |
| [`godot-swarm-autobattler/docs/perf_measurements.json`](../../../godot-swarm-autobattler/docs/perf_measurements.json) | 原始性能 JSON |

## 4. 性能与证据【事实】

最终版（T-026 美术接入后，无性能叠层，单次 1.8s 采样）：

| 单位数 | 分辨率 | 平均 FPS | draw calls | SIM ms/tick | 渲染更新 ms |
| --- | --- | ---: | ---: | ---: | ---: |
| 98 | 1280×720 | 190.0 | 123 | 0.70 | 0.16 |
| 977 | 1280×720 | 166.2 | 123 | 3.37 | 1.08 |
| 2932 | 1280×720 | **126.5** | 125 | 11.01 | 2.41 |
| 99 | 1920×1080 | 120.2 | 123 | 1.43 | 0.27 |
| 977 | 1920×1080 | 115.0 | 123 | 4.42 | 1.24 |
| 2932 | 1920×1080 | **94.0** | **125** | 11.09 | 3.12 |

- 原型 739 dc → 125 dc；换字体前同构建 1080p/3000 为 **61.5fps**；3000/1080p 最终 **94.0fps**。
- 123 项 smoke：卡表/概率/出售、初始金币/商店/买卖/刷新、三合一、升本/权重、贪婪潮、洪流×100、3000 数组完整性、真实战斗、同种子复现、阵容码、战役结算、重开、主场景实例化。
- 3D 实验（T-033 failed/WIP）：1080p 3000 单位 **41.3 FPS / 165 dc**（无阴影），开阴影 **23.0 FPS / 185 dc**；720p 52.8 FPS；44 个 3D 节点 / 8 个 MultiMesh。**WIP，不作为验收**。
- 保守口径：共享主机负载升高时可能接近 30fps；降级路径 720p、每边 750–1000、避免 4×。

## 5. 坑 / 限制

1. **逐实例 `set_instance_transform_2d` 是主线程杀手**：必须连续 buffer 更新。
2. **SystemFont 会破坏 UI 批处理**：打包 FontFile 后 dc 739→125；新文案要重新子集化。
3. **atlas 不能开 mipmap**：逐格 UV 在低 mip 跨格渗色。
4. **金卡 1px 外描边在 8–12px 会退化成金框**：改暖调 tint + 冠标 + 金环 + 4% 尺寸。
5. **25% 缩略不可读卡名/费用**：只保证稀有度框、费用宝石、×N 形状与面板层级；50% 才是文字可读档。
6. **逻辑 5Hz 有轻微步进**：渲染插值保持平滑；高刷新率下不影响可读性。
7. **单位间无刚体碰撞**：高密度靠洪流重叠表达，避免 O(N²)。
8. **3D WIP 不能冒充 2D 验收**：2D 94.0fps 与 3D 41.3fps 是不同任务/不同结论。
9. **数值平衡是垂直切片近似**：镜像/种子可复现，但不代表正式平衡。

## 6. 复用 checklist

- [ ] 先定规模上限与每边上限；用扁平 `Packed*Array`，不要 per-unit Node。
- [ ] 单位/ FX 各 1 个 MultiMesh；环境 7 dc；战斗视图节点数固定。
- [ ] 连续 buffer 更新；不要逐实例 API。
- [ ] atlas 逐格 UV 不启用 mipmap；帧表/动画状态机 20Hz。
- [ ] UI 用打包 FontFile（OFL 子集）；新文案重新子集化。
- [ ] 逻辑步自适应；高密度关分离力；连续侧区间。
- [ ] 至少报 100/1000/3000 × 720/1080 六档 + dc + SIM ms。
- [ ] 2D/3D 分开任务与验收；WIP 指标不进 README 结论。
- [ ] 25%/50% 缩略分别定义“可读什么”，不要承诺 25% 读出卡名。

## 7. 许可 / 来源

- 玩法/数值/单位/卡牌/环境/VFX/图标：本项目原创；参考视频只研究抽象机制（商店、升本、三合一、洪流、阵容码），未复制 Hearthstone/Blizzard/全军出鸡/鸡械绿洲的素材/角色/UI/文案/品牌。
- 字体：Noto Sans SC、Oxanium 均为 **OFL**，随包保留许可；新文案子集化后仍保留许可。
- 美术资产由 `tools/art_gen/` 程序化生成，无 AI 图像模型/外部图片/CC0 模型（项目 `assets/art/PROVENANCE.md`）。
- Godot 4.6 MIT；无第三方运行库。
- 复用结构/参数时，在目标项目 `CREDITS.md` 注明 `game-tech/GT-G01` 与 T-20261126-026。
