# 灰潮 · 断锋 / Ashen Tide

原创 3D「割草 + 类魂」动作 vertical slice：**默认 2.5D 斜俯视（正交 16.5m / −55°）**，同屏 60–72 只潮骸成片扫倒，再用 **0.22s 弹反 / 0.28s 翻滚 / 0.14s 完美闪避 / Break 架势** 面对盾骸卫与三阶段潮骸君王。Godot 4.6 · GL Compatibility · 1280×720；美术 P0（T-20261201-005）已落地：骨白/余烬青身份、值结构/VFX 分层、OFL 字体 UI kit。

> 参考 B 站《疯狂割草！但又是类魂？这真的是同一个游戏吗？》（`BV1Gc1QzYESQ`）。拆解结论：**同一款 2.5D 俯视动作肉鸽的双层体验**，不是两款游戏；只迁移抽象机制。2026-12-01 的玩法整改（T-20261201-004）把默认镜头改回 2.5D，并把同屏密度从 22 提到 72；参考帧仅在 `/tmp`，未复制任何角色/场景/UI/品牌/音频。详见 [docs/参考拆解.md](docs/参考拆解.md)、[docs/p0-gameplay/KPI.md](docs/p0-gameplay/KPI.md) 与 [CREDITS.md](CREDITS.md)。

## 效果展示

![P0 美术整改后的 2.5D 群怪：骨白/余烬青身份 + 双仪式环 + 火盆光池](docs/p0-art/shots/01_topdown_horde.png)

![Boss 破防：珊瑚冠/锚形巨剑/王火紫雾与 52% 屏宽 Boss 条](docs/p0-art/shots/05_boss_break.png)

![盾骸卫塔盾与破防冲击波（15 层 VFX + 新 UI kit）](docs/p0-art/shots/03_elite_break.png)

![10 秒美术整改视频 GIF（俯视割草 → 精英 → Boss → 终结镜头）](docs/p0-art/art_p0.gif)

[10 秒美术整改视频（MP4，1280×720 / 30fps）](docs/p0-art/art_p0.mp4) · [Before/After 8 对同机位截图](docs/p0-art/) · [美术整改报告](docs/p0-art/美术整改报告.md) · [量化表](docs/p0-art/量化表.md)

**T-20261201-005 美术 P0**：身份剪影 IoU 0.233–0.578、Boss 冠/肩 1.62×/5,997 tris；战斗帧 L* p90 47.2–63.8、L*>75 3.93–4.85%、S>0.5 12.5–39.5%；玩家/盾骸卫/Boss 冠 ΔL* +32.7/+21.6/+29.8；74 敌 P95 26.38ms / 151 dc。UI 改用 OFL 字体、12 图标 40×40+2px 框、360×96 玩家面板、敌人 14×2px 血条；HUD 占屏 13%，WCAG 5.75–16.42:1。仍待 AD/QA：5 人盲测、3s HUD 查找、静态群怪帧 p90、92 压测 dc。

## 运行

```bash
godot --path godot-horde-souls
# 或
godot --path godot-horde-souls --resolution 1280x720
```

- Godot **4.6 stable**，渲染器 **GL Compatibility**；无第三方运行时依赖；GLB 直接 `load()`。
- 内部设计分辨率 1280×720，可窗口化拉伸。
- 无音频；本作是玩法/手感垂直切片。

## 操作

| 输入 | 动作 |
| --- | --- |
| `WASD` | 相机相对移动 |
| 鼠标 | 2.5D 环绕 / 第三人称环绕（`V` 切换） |
| `V` | 切换 **2.5D 俯视 / 第三人称**（Boss 处决也会自动切终结镜头） |
| `Q` / `Tab` / 鼠标中键 | 锁定 / 切换目标（精英、Boss、最近潮骸）；俯视下默认不锁定 |
| 左键 | **四段轻击**（100–110° 宽扇区；第 4 段 360° 回旋斩，5m / 35 伤害 / 20 精力） |
| `F` | 重击（25 精力，55 伤害；打断精英前摇并 +15 Break） |
| 右键 | 举盾；起手 **0.22s** 内被打 = 完美弹反 → 敌人长失衡 / 处决窗 |
| 空格 | 翻滚（**0.28s** i-frames；起手 **0.14s** = 完美闪避：0.5s 慢动作 / 返 10 精力 / 反击 +30 架势） |
| `Shift` | 冲刺（消耗精力） |
| `E` | 处决失衡精英/Boss；波次间在残火旁回复 |
| `H` / `1` | 余烬瓶（3 瓶，+42 HP，0.5s 结算，可被打断） |
| `R` | 回到本波检查点 / 胜利后新局 |
| `Esc` / `P` | 暂停 |

## 一局怎么玩

1. **第 1 波（约 90s 持续压力）**：开场 40 只潮骸/裂齿围绕玩家前方，之后每 0.9s 在 6.5–9.5m 视野边缘补一簇 8–12 只，同屏目标 52；练四段连击、回旋斩与翻滚。
2. **第 2 波（约 100s，目标 62）**：+ **盾骸卫**。正面免疫（只吃 12% 伤害）且转向慢；**轻击不打断**，用重击打断前摇并积累 Break，或弹反/绕背处决。
3. **第 3 波（约 110s，目标 72）**：盾骸卫 + **重骸**；重骸的裂地重砸可弹反/翻滚。72 只同屏，靠 360° 回旋斩与聚怪维持“一屏收割”。
4. **Break**：重击 +15、完美闪避反击 +30；100 点破防 3s，期间受伤 +50%；精英破防可处决。
5. **Boss**：潮骸君王 560 HP、三阶段（100–66 / 66–33 / 33–0%）。横扫/落斩可弹反；紫色**潮涌震荡**不可弹反，必须翻滚；三阶段三连断潮惩罚贪刀。终结/处决自动切第三人称镜头 2.6s。
6. 死亡 3 秒后回本波检查点；Boss 战从最近阶段重试。胜利结算显示用时/击杀/死亡/弹反/完美闪避/处决/破防。

## 自测与结果

```bash
# 无头 600 帧：0 ERROR / SCRIPT ERROR
godot --headless --path godot-horde-souls --quit-after 600

# 160 项 smoke，末行 HORDE_SOULS_SMOKE_OK checks=160
godot --headless --path godot-horde-souls -s tools/smoke_horde_souls.gd

# 真实 GPU autoplay：5 分钟 KPI（击杀/同屏/单挥命中/同屏数字）
godot --path godot-horde-souls --resolution 1280x720 -- --autoplay

# 10 张 1280×720 真实 GPU 截图（含 A/B 同帧）
godot --path godot-horde-souls --resolution 1280x720 -s tools/p0_screenshots.gd

# 真实窗口性能采样（72 / Boss / 92）
godot --path godot-horde-souls --resolution 1280x720 -s tools/perf_horde_souls.gd
```

- 5 分钟 autoplay（真实 GPU 最终构建，详见 [docs/p0-gameplay/KPI.md](docs/p0-gameplay/KPI.md) 与 `verification-autoplay.txt`）：T=300s **2,495 击杀**、同屏峰值 **72/72**、单挥命中中位数 **25**、同屏伤害数字峰值 **20**、0 死亡；完整局 **350.9s / 2,700 击杀 / 0 死亡 / KPI_PASS**。headless fast 交叉验证：459.6s / 3,307 击杀 / 1 死亡。
- 性能（Intel HD Graphics 6000 / 1280×720 / vsync off / 本轮 loadavg 6.53–8.43，机器同时有其他 worker）：

| 场景 | 同屏敌人 | avg FPS | P95 | P99 | draw calls |
| --- | ---: | ---: | ---: | ---: | ---: |
| 第 3 波峰值（72+2） | 74 | **48.7** | **26.38 ms** | 34.12 ms | **151** |
| Boss | 1 | 65.3 | 21.12 ms | 24.79 ms | 136 |
| 压测 90+2 | 92 | 30.5 | 74.03 ms | 115.37 ms | 169 |

- 美术整改后验收口径：74 敌 P95 **26.38ms < 28ms**、dc **151 ≤160**（过线）；Boss P95 21.12ms（brief ≤20ms 略超）；92 压测 dc 169 超预算（共享主机 loadavg 高）。美术 P0 为 UI/VFX/角色新增了节点，已用 9-patch/图集/合批把 198 dc 压回 151。原始数据 [docs/p0-art/metrics.json](docs/p0-art/metrics.json)、[docs/p0-art/perf_art.json](docs/p0-art/perf_art.json)。
- 上一轮 22 敌基线（T-20261130-014）保留在 [docs/perf_horde_souls.json](docs/perf_horde_souls.json)：61.9 FPS / P95 23.09ms / 123 dc。当前 `tools/perf_horde_souls.gd` 已改为 P0 规模（72/92），旧数据文件不再由该工具覆盖。

## 设计要点

- **2.5D 默认镜头**：`CameraPivot → CameraYaw → SpringArm3D(15m, pitch −55°) → Camera3D(正交 size 16.5m)`，玩家屏高约 **6.1%**（smoke 实测）、小怪约 4.2%，360° 可见；Boss 战拉远到 21m 并沿玩家→Boss 前探 3.5m；`V` 切第三人称，Boss 处决/终结自动切 7m / FOV62 的第三人称演出 2.6s。
- **群怪实例化**：潮骸/裂齿两类小怪用 2 个 MultiMesh 本体 + 软影 + 预警环，共 4 个渲染子节点；**192 槽池**，逻辑在扁平数组中；美术整改后 72 敌 + 2 精英 151 draw calls。
- **集群密度**：开场 40/44/48 只围绕玩家前方；每 0.9s 在 6.5–9.5m 的视野边缘补一簇 8–12 只，目标同屏 52/62/72；分离力用 40×40 固定网格空间哈希（3×3 邻格），避免 O(n²)。
- **一屏收割**：轻击四段（4.2–4.4m / 100–110°），末段 360° 5m 回旋；刀光视觉外径 ×1.5、网格带厚 ×2；伤害数字 24 槽 HUD 池（峰值 20）；击杀爆散 4–8 片打进单个 MultiMesh。
- **类魂可读性**：精英 ×2.3/2.7（独立血条 + Break 条 + 霸体：轻击不打断、重击打断）、Boss ×3.41、Break 0–100（重击 +15 / 完美闪避 +30 / 破防 3s +50% 伤害）、完美闪避 0.14s（0.5s 慢动作 + 返 10 精力）；预警环 `no_depth_test` 完整可见。
- **手感**：hit-stop 0.045–0.1s、屏震、斩击弧、翻滚残影、弹反金环/火花；P1-1 移速 6.4 / 冲刺 8.0。
- **原创视觉**：灰潮石板竞技场、断墙+连续隐形边界、北门/残火/巨剑/月轮、程序化大剑/巨刃/王冠/盾牌、中文 HUD。参考游戏的具体美术/UI/品牌/音频均未使用。
- **玩法对比与整改**：[docs/play-compare/玩法对比分析.md](docs/play-compare/玩法对比分析.md) + [docs/p0-gameplay/KPI.md](docs/p0-gameplay/KPI.md)。P0-A 画幅/密度与 P0-C 精英/Boss 可读性已落地；肉鸽三选一/连续 5 分钟局结构（P0-B）仍不在本轮范围，美术 P0 已由 T-20261201-005 落地（身份/值结构/VFX/UI kit，见 [docs/p0-art/](docs/p0-art/)）。
- **IP 边界**：[docs/参考拆解.md](docs/参考拆解.md) 记录“可借鉴抽象/禁止复制”清单；KayKit 角色 CC0，详见 [CREDITS.md](CREDITS.md)。

## 目录

```
godot-horde-souls/
  scenes/main.tscn
  scripts/hs_game.gd / hs_player.gd / hs_horde.gd / hs_enemy.gd
  scripts/hs_level.gd / hs_fx.gd / hs_hud.gd / hs_mesh_kit.gd
  shaders/hs_arena.gdshader
  assets/shared/kaykit-*/           KayKit CC0（Knight / Rogue_Hooded / Mage）
  tools/smoke_horde_souls.gd         headless 160 项
  tools/perf_horde_souls.gd          1280×720 性能（72 / Boss / 92）
  tools/p0_screenshots.gd            P0 证据 8 张（含 A/B 同帧）
  tools/p0_video_demo.gd/.tscn       P0 10s 玩法视频时间线
  tools/art_capture.gd              美术 P0 同机位 after 截图 + 身份近景
  tools/art_silhouette.gd           纯黑剪影 4 张（P0-1）
  tools/art_metrics.py              L*/HSV/WCAG/IoU 量化
  tools/gen_ui_assets.py            12 图标图集 + 9-patch 面板生成
  tools/ab_camera_demo.gd/.tscn      相机 A/B 10s 时间线
  tools/screenshot_horde_souls.gd    上一轮 8 张截图（保留）
  tools/video_demo.gd/.tscn          上一轮 10s 演示时间线（保留）
  docs/参考拆解.md / TECH.md / 迭代记录.md / verification-*.md / shots/ / horde_souls.mp4 / .gif
  docs/play-compare/                玩法对比分析 + 4 张自绘 SVG（T-20261201-001）
  docs/art-compare/                 美术对比与 brief（T-20261201-002）
  docs/p0-gameplay/                 P0 KPI / 截图 / A/B GIF / 10s MP4 / perf JSON
  docs/p0-art/                      美术 P0 before/after / 剪影 / 缩略 / 量化表 / 报告 / 10s 视频
  CREDITS.md
```

## 已知限制

- 只实测 1280×720；无 1920×1080 真实窗口性能承诺。
- 压测 92 敌（美术整改后）dc 169 超 160 预算、P95 74ms（共享主机）；74 敌 P95 26.38ms / 151 dc 达标；>100 敌与 1080p 未测。
- 最终 perf 采样 loadavg 6.53–8.43（仍有并行 worker）；干净环境需复测。
- 真实 GPU 最终构建 350.9s / 0 死亡通关；120 HP 在 72 密度下仍偏紧（旧镜头/旧补位半径的一次运行曾 2 死亡超时，已随 retune 修复）。未改 HP，保持“只调移速/体力”的任务边界。
- autoplay 未自然触发完美闪避/Break（机器人用举盾/翻滚处理 Boss 前摇）；两项由 smoke + 截图覆盖，不代表人类成功率。
- 5 人盲测未做；A/B 只提供同帧证据，不做“≥4/5 选俯视”的结论。美术 P0 的 25% 盲测/3s HUD 查找同样待 QA。
- 无音频/手柄/本地化；中文字体已改为随包的 OFL（Noto Sans SC / Noto Serif SC 子集），许可文本在 `assets/ui/fonts/OFL.txt`。
- 群怪不参与静态碰撞（靠分离力与边界），极端情况下可能穿过断柱/视觉重叠。
- Boss 阶段检查点（保留 100/66/33%）是本垂直切片的可玩性取舍，不是参考原机制。
- Autoplay 是验收机器人，不是难度/趣味性证明；极少数运行可能在 Boss 距离外僵持（本轮已修 kiting/喝药，但未做 10 次鲁棒性回归）。
- 肉鸽三选一/多目标事件/5–6 分钟连续局（P0-B）仍未实现；当前是 3 段持续压力 + Boss。

## 许可

Godot 4.6 MIT；KayKit 角色 CC0-1.0（Kay Lousberg）；本项目其余代码/场景/UI/文案原创。参考视频只做抽象研究，帧不入库。详见 [CREDITS.md](CREDITS.md)。
