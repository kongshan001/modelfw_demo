# 试验报告 · T-20261216-004 · 按《GPT-6.3 Astra 单日 3D 美术原型工作流》做最小端到端试验

> 项目：`godot-giant-back-trial/`（原创《眠岳脊行》· 巨神背上峡谷）
> 依赖：`docs/workflows/gpt63-astra-game-day.md`（T-20261216-003）、`docs/workflows/game-replication-playbook.md`、`game-tech/`、`game-assets/`、GT-R17
> 日期：2026-12-16 · worker：game-engineer（单轮最小试验）

---

## 1. 结论

- **工作流方法层可复用，且在一个 worker 轮内能跑通**：概念三选一 → 关键资产（复用/程序化）→ 场景 blockout → 贴图/叶卡 → ≥2 轮固定机位迭代 → 出片，全链路有可复现命令与实测证据。
- **本次做出的是「可跑图的 3D 美术原型」**（1280×720、WASD 跑图 + 第三人称/4 固定机位、原创概念《眠岳脊行》：夜蓝峡谷 + 暖橙火塘 + 骨廊 + 红叶 + 瀑布 + 云海 + 眠光点），不是可玩游戏（按规格不做玩法）。
- **成本 ¥0**：Tripo 余额 25 credits（≈¥1.75，低于单次图生 3D 的 40 credits）→ **0 次调用**；2D 出图 0；全部复用 `game-assets`（CC0/项目原创）+ PIL/NumPy 程序化贴图 + GDScript 程序化几何。
- **实测**：headless 600 帧 0 ERROR；smoke `GIANT_BACK_SMOKE_OK checks=125 failures=0`；Intel HD 6000 1280×720 GL Compatibility **64.3–72.6 FPS**（P95 17.57–18.73ms，目标 30FPS+）；12 张真实 GPU 截图 + 12.0s MP4（15.8MB）+ GIF（5.7MB ≤8MB）。
- **自评 6/10（原型级）**：构图/色板/25% 缩略可读性成立；程序化贴图与云海仍有“程序味”，主角是复用 KayKit 资产，未做 Blender 有机雕刻与 6 轮持续模式，也未做独立美术复评——这些是本次试验相对视频的主要差距，已逐条记录。

---

## 2. 按工作流执行情况（哪步做了 / 没做 / 替代方案）

| 工作流步骤（§7.2） | 执行 | 做了什么 / 替代方案 | 证据 |
| --- | --- | --- | --- |
| 1 概念三选一 | ✅ 做（替代：程序化自绘 + 实时 grade） | 自绘 1280×720 概念板 `concept_board_B.png` + 色板 `palette_B.png`；同一 blockout 在 `wide` 机位出 A 晴昼 / B 夜蓝 / C 暮色 3 张真实 GPU 图 → 选 B（暖橙火 vs 冷蓝峡谷、骨白剪影、红叶/眠光点可读）；锁死后 r01/r02 只对标 B。**没有 2D AI 出图工具可用，未付费** | `docs/概念brief.md`、`shots/concept_{A_day,B_night,C_dusk}.png`、`docs/iteration_diff.json` |
| 2 关键资产 3D 化 | ⚠️ 部分（Tripo 未调用） | 先查 Tripo：CLI 0.11.6（`--no-install`），`balance --profile cn` = `{"balance":25,"currency":"CNY","frozen":0,"balance_amount":"1.75"}`；单次 image_to_model 用量记录 40 credits → **0 次生成/绑骨，0 credits**。改用 `game-assets`：主角 `kaykit-rogue-hooded`（CC0，76 动画：Idle/Walking_A/Running_A）、树 `foliage-tree-chunju`×10、岩 `foliage-rock-taiyan`×12、灌木 `foliage-bush-xiuqiu`×6；地标骨廊/火塘/栈道/瀑布/云海/提灯全部程序化 | `CREDITS.md`、`docs/TECH.md` §4 |
| 3 场景 blockout | ✅ 做 | 1280×720；火塘起点 → 22 板栈道 → 骨廊（3 拱 + 5 侧肋 = 8）→ 断崖/垂云瀑 → 云海；WASD + Shift 跑图 + 跟随相机 + 4 固定机位；HUD 中文提示；GL 光照走 GT-R17 fallback | `docs/TECH.md` §3–4、`shots/r00_wide.png` |
| 4 贴图/叶卡 | ✅ 做（替代：PIL/NumPy 程序化，两版） | 4 张 512² 无缝贴图（moss_path / canyon_rock / ancient_bark / waterfall）+ 云海 + 2 张 256² 透明叶卡（red/green，alpha scissor）+ v2 重画（canyon_rock_v2 / moss_path_v2）；2×2 平铺预览；全部接入场景 | `assets/textures/`、`shots/tex_*_2x2.png`、`tools/gen_textures.py` |
| 5 对照迭代 ≥2 轮 | ✅ 做（2 轮，非 6 轮） | r01 初版 → 5+ 条毛病（贴图等高线感、苔藓四叶草、骨廊暗棕、雾浓云海亮、叶卡稀/星点白斑）→ r02 整改（v2 贴图、UV 0.24、骨廊 emission+rim、雾 0.023→0.016、光比/曝光、叶卡 44/34→64/56、星点 110→150、云海压暗）；3 固定机位前后像素差见 §4 | `docs/迭代记录.md`、`shots/r01_*` vs `shots/r02_*`、`docs/iteration_diff.json` |
| 6 证据与出片 | ✅ 做（降级：720p 非 1080p60） | smoke 125 项；真实 GPU 12 张 1280×720；perf avg/P95/P99/dc/tris/loadavg；12.0s 跑图 MP4 + GIF（600px/8fps/96 色，5.7MB）；README 效果展示；本报告 | `docs/perf.json`、`media/`、`tools/verify.sh` |
| （视频中的）Blender 雕刻有机岩壁/古树 | ❌ 没做 | 以高度函数（脊背褶皱/肉褶隆起/断崖缺口）+ v2 贴图 + 骨廊管状几何近似；Blender 3.4.1 未启用 | `docs/迭代记录.md` §r02 |
| （视频中的）全局光 + 体积雾 | ⚠️ 替代 | GL Compatibility 无体积雾/SDFGI/SSAO 且本机直射光不可用 → GT-R17：unshaded 自算光照 + sky shader + ACES/glow + 屏幕后处理 + shader 距离雾；保留规范 `OmniLight3D` 作换机复测入口 | `docs/TECH.md` §3 |
| （视频中的）引擎两引擎实测 | ❌ 跳过 | 本机只有 Godot 4.6，无 UE；沿用「Godot 4.6 GL Compatibility」结论；在 perf 中写明硬件/分辨率/采样口径 | `docs/perf.json` |
| （视频中的）1080p 60fps + 旁白 | ⚠️ 降级 / 不做 | 1280×720 真实 GPU + 12s MP4/GIF；不做旁白（无 TTS/剪辑） | `media/giant-back-trial-12s.mp4` |
| 独立美术复评 / 角色分工 | ❌ 没做（流程差距） | 本次为单 worker 最小试验，美术实现 + 工程 + 自审同一人；按 playbook 应派 `game-art-director` 复评（预算/时间盒外） | 本报告 §8 风险 |
| “一天”时间盒 | ✅ 压缩 | 约 35–40 分钟 wall-clock（见 §3）完成最小切片 | — |

---

## 3. 耗时与成本

| 项 | 实测 | 说明 |
| --- | --- | --- |
| 实际耗时 | **约 35–40 分钟**（12:51:40 建项目 → 13:2x 文档收尾，单 worker） | 不含 T-20261216-003 的视频拆解/工作流文档；含程序化贴图、设景、shader、基线修复、2 轮迭代、工具、出片、文档。视频作者是“一天”。 |
| Tripo | **0 credits / ¥0** | 已查：`npx --no-install tripo-cli --version` = 0.11.6；`balance --profile cn` = 25 credits，frozen 0，¥1.75；低于单次 40 credits 用量 → 不充值、不调用；报告按 §7.3 硬上限 0 执行 |
| 2D 出图 | ¥0 | 无可用 2D 出图 skill/额度；概念板/贴图用 PIL/NumPy 程序化 |
| Blender | ¥0 | 未启用（3.4.1 可用，但时间盒内以 GDScript 程序化替代） |
| 其它 | ¥0 | 无付费插件、无 CDN、无外部字体（SystemFont）、无第三方运行库 |
| **现金合计** | **¥0** | 口径：只说明本次试验“实付 ¥0”，不代表复现完整视频质量（Tripo 5 资产 + 2D 出图）的成本 |

---

## 4. 迭代前后对照（固定机位，1280×720，真实 GPU）

| 机位 | 轮次 r01（初版） | 轮次 r02（整改后） | mean |Δ|/255 | >10 像素占比 |
| --- | --- | --- | ---: | ---: |
| 火塘近景 `fire` | `shots/r01_fire.png` | `shots/r02_fire.png` | 24.69 | 74.8% |
| 眠岳骨廊 `ribs` | `shots/r01_ribs.png` | `shots/r02_ribs.png` | 18.21 | 50.0% |
| 脊谷远景 `wide` | `shots/r01_wide.png` | `shots/r02_wide.png` | 21.69 | 67.6% |

- r01 毛病（5+ 条）与 r02 改动参数逐条见 `docs/迭代记录.md`；核心：**v1 贴图像“等高线/四叶草” → v2 大尺度低对比**；骨廊 `emission 0→0.085 + rim 0.75→1.0` 由暗棕回到骨白；雾 0.023→0.016、云海 1.05→0.78、叶卡 44/34→64/56、星点 110→150（亮度 2.4→2.1）。
- 概念三选一：A↔B 平均差 92.2/255，B↔C 27.8，A↔C 72.6；B 为选定的夜蓝橙火方案。
- 25% 缩略总览 `docs/shots/contact_sheet.png`：主角/骨拱/瀑布/火塘/红叶在缩略下仍可辨。

---

## 5. 关键参数

- 引擎：Godot 4.6.stable.official.89cea1439，`gl_compatibility`，1280×720，`canvas_items` 拉伸，vsync off。
- 光照（r02）：sun `(0.28,0.52,-0.62)` `#99BDFF` 0.58；fill `(-0.5,0.35,0.45)` `#FF994D` 0.38；ambient 0.50（sky `(0.26,0.40,0.64)` / ground `(0.10,0.13,0.20)`）；top 0.15；rim 0.65/3.0；fog 0.016 `(0.10,0.17,0.30)`；ACES exposure 1.05；glow 0.85。
- 地形：84×76 格 = 12,768 tris；走廊 |x|≤~2.2 平缓；壁高 ~4.8 + 远脊 3.2；断崖 `smoothstep(-10.4,-13.2,z)` 下切 8.0。
- 场景：骨廊 8（3 拱+5 侧肋）；栈道 22 板 + 14 桩；树 10 / 岩 12 / 灌木 6；叶卡 红 64 / 青 56；眠光点 150；火塘可见组 5。
- 主角：`Rogue_Hooded.glb` scale 0.78，capsule r0.32 h1.25，走 2.9 / 跑 5.2 m/s，`Idle` / `Walking_A` / `Running_A`，崖边护栏 z ≥ -9.55。
- 机位：`fire (-1.9,1.35,8.2)→(0.2,0.95,3.4) fov52`；`ribs (1.6,1.15,-2.6)→(0.3,2.8,-9.0) fov58`；`wide (-2.8,3.4,8.4)→(0.8,1.6,-8.6) fov56`；`ledge (-2.4,2.2,-6.0)→(1.2,0.7,-12.2) fov56`；`follow` = 玩家 + `(0.85,1.30,4.1)` 越肩，fov 56。
- 贴图：512² 无缝 ×5（含云海）+ v2 ×2；叶卡 256² RGBA；`ALPHA_SCISSOR_THRESHOLD 0.42`。
- 媒体：Movie Maker `--fixed-fps 30 --quit-after 360` → 12.0s；MP4 x264 crf20 15.8MB；GIF 600px/8fps/96 色 5.7MB。

---

## 6. 实际效果自评

**成立的部分**：
- 概念 B 的冷暖关系在 r02 成立：夜蓝峡谷 + 暖橙火塘 + 骨白拱 + 红叶 + 冷青瀑布/眠光点；25% 缩略图下 5 个要素都能指出。
- 跑图闭环成立：WASD 移动、Shift 奔跑、三态动画切换、相机跟随/切机位、崖边停得住；12s 自动跑图叙事（火塘→栈道→骨廊→断崖）顺畅。
- 性能余量充足：最低 64.3 FPS（目标 30），P95 ≤18.73ms；dc ≤212、tris ≤126k。
- 0 元 + 单 worker 35–40 分钟可复现（`tools/verify.sh` 一键）。

**不足（如实）**：
- 观感仍是**原型级 6/10**：程序化贴图/叶卡缺手绘笔触；云海像蓝色水面；火塘外焰白芯偏大；骨廊是规则管（无雕刻感）；主角是 KayKit 公有资产（Q 版），不是原创角色；岩/树为复用低模。
- 对比概念板：概念板有更强的剪影与光晕层次；实时版地形起伏/垂直尺度更平，远景（巨神脊背）只有轮廓坡。
- 未做独立美术复评；轮次 2 轮 < 视频 6 轮；未做 Blender 雕刻/2D 出图/Tripo 资产/旁白。

---

## 7. 与视频（《巨神星髓》EP.01）的差距

| 维度 | 视频 | 本次试验 | 差距原因 |
| --- | --- | --- | --- |
| 引擎/画质 | Godot 4.8 Ultra，1080p 60fps，RTX 3060 Ti（125–152 FPS） | Godot 4.6 GL，720p，Intel HD 6000（64.3–72.6 FPS） | 本机硬件/引擎版本；无体积雾/SDFGI/阴影 |
| 资产 | Tripo 5 资产 + 自动绑骨 + 待机/走/跑（¥23.45） | 复用 KayKit Rogue_Hooded + 程序化地标/道具 | Tripo 余额 25 < 40 credits；未充值 |
| 贴图/叶卡 | 2D 出图 6 套手绘风 | PIL/NumPy 程序化 4+2（两版） | 无 2D 出图额度/skill |
| 迭代 | 持续模式 6 轮（含 Blender 雕刻、拉满全局光+体积雾、自拍 1080p 审图） | 2 轮（贴图/材质/光照/密度） | 时间盒 + 单 worker + 无 Blender 轮 |
| 有机形 | Blender 雕刻有机岩壁/古树 | 高度函数 + v2 贴图近似 | 未启用 Blender |
| 出片 | 2:03 成片 + MiniMax 旁白 + 剪辑 | 12s 无声跑图 MP4/GIF | 非本次范围 |
| 流程 | 角色分工 + 独立复评（**推断**视频为单人+Agent 自主审图） | 单 worker 自审 | 最小试验裁剪，风险见 §8 |

---

## 8. 工作流可复用结论

**有效（建议保留）**
1. **概念三选一**：同一 blockout 拍 3 套光照 grade 成本极低（分钟级），选 B 的理由能写成一页 brief，后续迭代有唯一对照物。
2. **固定机位 + 轮次编号 + 参数化迭代**（`ITERATION_DEFS` + `apply_iteration(n)`）：前后对比可复现、可量化（像素差 50–75% 像素 >10）；比“感觉更好”可靠。
3. **占屏 70% 先翻新 + 透明叶卡**：苔藓/岩壁贴图 + 叶卡 MultiMesh 立刻把“白模/彩泥感”拉开层次；叶卡用 `ALPHA_SCISSOR_THRESHOLD` 避开透明排序。
4. **0 元复用 + 程序化**：`game-assets` 的 CC0/原创资产 + GT-R17 自算光照，足以在 Intel GL 上做出可跑的 720p 原型（64.3–72.6 FPS）。
5. **把“回退”写进代码**：主角保留程序化 fallback；所有自算材质共享 `lighting.gdshaderinc`，改全局光只改一处。

**要改（踩坑/成本）**
1. **GL fallback 必须先做探针与几何校验**：本次踩了 2 个硬坑——地形 winding 反（被背面剔除）+ `ConcavePolygonShape3D` 单向（角色掉穿）；以及 `CAMERA_POSITION_WORLD` 不能进用户函数、`get_shader_parameter` 只返回 set 过的值。建议在 `godot-3d-essentials` 检查清单加“trimesh 碰撞射线自检 + backface_collision”。
2. **程序化贴图第一版大概率翻车**：v1 canyon_rock 像等高线、moss 像四叶草 → 必须留 1 轮专门重画（v2：大尺度、低对比、稀疏裂纹）+ 2×2 平铺预览。
3. **加法光晕必须 soft_sphere / radial_fade**：否则球壳/多边形边界可见；火焰叠加亮度要注意 ACES 白芯。
4. **“6 轮持续模式”在单 worker 轮不可复现**：降级为 2 轮是现实切片；若要接近视频必须拆成独立角色轮（artist 改、director 评）+ 独立 QA。
5. **Tripo 余额策略**：25 credits 连一个 40-credit 图生模型都不够 → 工作流文档里“默认 0 调用”应成为硬前提；如需试验需先加预算到 ≥60–100 credits 并限 1–2 个资产。

**不建议**
1. 纯代码硬捏角色/山（本次用复用 KayKit + 高度场 + v2 贴图才成立；纯程序化角色会回到视频吐槽的“彩泥”）。
2. 为了一次试验给 Tripo 充值或改用付费 2D 出图（无法证明方法收益前）。
3. 在 Intel GL 上追 1080p60/体积雾/阴影（无意义，成本高收益低）；应把性能目标写死为 720p 30fps+。
4. 把参考帧/视频截图放进仓库（本次零入库）。

---

## 9. 后续建议

1. **补一个独立 `game-art-director` 复评轮**（P0–P2 + 参数），再按 P0 做第 3 轮（结构/Blender 3.4.1 位移雕刻骨廊/岩石；云海改成软云层；火塘白芯压暗）。预计 +1 轮 15–20 分钟。
2. **Tripo 小额试验**：若批准 ≤100 credits，用 1 张原创参考图做 1 个原创地标/小兽（图生 3D + 可选绑骨）替换程序化骨拱或宠物，对照现有程序化版本出前后对比。
3. **把本次坑写进 `game-tech`**：建议新增一条 GT-R18「Godot GL 低模 3D 美术原型最小管线（自算光照 + 贴图 v2 迭代 + 透明叶卡 + trimesh 碰撞自检）」，或在 R17 增加“程序化地形 winding/碰撞 + 参数化迭代预设”小节。
4. 若要把原型变可玩：仅需在现有 `player.gd` 上扩展交互（拾取眠光点/点亮灯柱），不改本试验范围。

---

## 10. 已知风险 / 既有问题

- **角色分工差距**：本任务同一 worker 完成了美术方向、实现与自测，缺独立美术复评/QA 签字（playbook G5 未闭环）。结论按“原型试验”而非“外放”。
- **复用素材观感**：KayKit Rogue_Hooded 是 CC0 通用角色；Foliage 树/岩/灌木是项目原创低模。许可已在 `CREDITS.md` 写明，但“原创角色美术”未做。
- **3D 观感天花板**：GL 无体积雾/SSAO/阴影；云海像水面；火焰白芯；骨廊规则管。均已列为下一轮 P2。
- **既有工具问题（未改，仅记录）**：`python3 game-assets/tools/import_asset.py import --id noto-sans-sc-hud` 会在 `manifest` 字体条目上 `KeyError: 'files'`（字体条目没有 `files` 字段，而 `cmd_import` 遍历 `asset["files"]`）。本次未改该脚本，HUD 改用 `SystemFont`；另 `import_asset.py import` 在目标无 `project.godot` 时会打印 `NOTE ... has no project.godot; copying anyway`（正常提示）。
- **其他既有未提交工作区改动**：`git status` 中另有其他任务的修改/未跟踪文件（与本次无关），本次只改 `godot-giant-back-trial/` 与 `docs/task-plans/game-demos.md` 对应条目，未触碰。

---

## 11. 自测输出（原始结果摘录）

```text
# import
$ godot --headless --path godot-giant-back-trial --editor --quit
exit=0，0 ERROR/SCRIPT ERROR/SHADER ERROR

# headless 600 帧
$ godot --headless --path godot-giant-back-trial --quit-after 600
exit=0，SCRIPT ERROR/SHADER ERROR/^ERROR 命中 0

# smoke
$ godot --headless --path godot-giant-back-trial -s tools/smoke_giant_back.gd
checks=125 failures=0
GIANT_BACK_SMOKE_OK checks=125 failures=0

# 截图（真实 GPU，1280×720）
$ godot --path godot-giant-back-trial --resolution 1280x720 --fixed-fps 60 -s tools/screenshot_giant_back.gd
GPU=Intel(R) HD Graphics 6000 method=gl_compatibility
SHOT ... concept_A_day/B_night/C_dusk, r00_wide, r01_fire/ribs/wide, r02_fire/ribs/wide/ledge/follow_hud (12 张)
GIANT_BACK_SHOTS_OK count=12

# 性能（真实 GPU）
$ godot --path godot-giant-back-trial --resolution 1280x720 -s tools/perf_giant_back.gd
r02_follow fps=67.0 avg=14.92ms p95=17.57ms p99=20.79ms max=30.14ms dc=212 tris=126175 objs=474
r02_fire   fps=64.3 avg=15.54ms p95=18.57ms p99=26.19ms max=75.38ms dc=177 tris=112183 objs=445
r02_ribs   fps=70.5 avg=14.19ms p95=18.73ms p99=21.03ms max=27.37ms dc=97  tris=71001  objs=365
r02_ledge  fps=72.6 avg=13.78ms p95=17.93ms p99=26.08ms max=81.92ms dc=58  tris=41865  objs=326
r01_follow fps=59.1 avg=16.91ms p95=19.63ms p99=27.35ms max=36.63ms dc=212 tris=124087 objs=474 (参考，不计通过线)
PERF_GIANT_BACK_OK

# 出片
$ godot --path godot-giant-back-trial --resolution 1280x720 --fixed-fps 30 --write-movie /tmp/giant_back.avi --quit-after 360 -- --autoplay
360 frames at 30 FPS (movie length: 00:00:12:00)
$ bash tools/build_media.sh /tmp/giant_back.avi
media/giant-back-trial-12s.mp4  15MB  (duration=12.000000)
media/giant-back-trial-12s.gif  5.7MB (duration=12.010000)
MEDIA_OK

# 一键验收
$ bash tools/verify.sh
ALL_PASS
```

## 12. 复用 / 新做（摘要）

- **复用 tech**：GT-R17（GL 自算光照/sky/ACES+glow/屏幕后处理/距离雾/软球光晕思路）、GT-T01（技能路由、README 媒体、验收门禁）。
- **复用资产（asset_ids）**：`kaykit-rogue-hooded`（CC0）、`kaykit-rogue`（CC0，回退保留）、`foliage-tree-chunju`、`foliage-rock-taiyan`、`foliage-bush-xiuqiu`（项目原创）。
- **真新做**：原创概念《眠岳脊行》+ 概念板/色板；峡谷地形高度场/网格/碰撞；骨廊/栈道/火塘/瀑布/云海/叶卡/眠光点程序化几何；10 个 shader；PIL/NumPy 贴图 5+2(v2)+2 叶卡；主角提灯微光/程序化回退；WASD/相机/HUD/autoplay/迭代系统；smoke/screenshot/perf/contact-sheet/build_media/verify 工具；全部项目文档。

> 关键 skills / 工具：`gamedev-router`、`godot-3d-essentials`、`godot-shaders`、`performance-optimization`；agent=game-engineer；Godot 4.6 headless/真实 GPU（Movie Maker）、PIL/NumPy 程序化贴图与像素差、ffmpeg（MP4/GIF）、Tripo CLI 余额查询（0 调用）、git。
