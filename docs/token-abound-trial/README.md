# token-abound-trial · 《Token 管够》工作流最小端到端试验（T-20261216-006）

> 上游：[`docs/workflows/token-abound-office.md`](../workflows/token-abound-office.md) §5 最小试验方案（父任务 T-20261216-005 沉淀）。
> 本任务（T-20261216-006）**按方案真实执行了一次**：原创参考帧 → 镜头拆解 → 资产数据库 → Blender 3.4.1 程序化重建 6 个独立 GLB → 同机位渲染 → 同帧对照页 → 1 轮迭代（v1→v2）→ 量化验收 + 8s 运镜 → 报告。
> 执行者：1 个 `general-purpose` worker（一人多角，方案 §5 允许；验收为**自查**，无独立 QA/美术复评）。预算：¥0、0 Tripo credits、0 付费 API、0 下载、1 轮迭代。

## 效果展示

![v2 最终渲染：Blender 3.4.1 程序化重建的「风车小营」1280×720](renders/v2_1280x720.png)

![同帧对照验收页（1440px）：参考帧 | v2 成片、v1/v2 切换、叠加对比与量化表](shots/compare_v2.png)

![v1 首版：塔身右面自阴影导致主体 mask 宽度只有 6.88%（宽误差 67%）](renders/v1_1280x720.png)

运镜（v2 场景，8.0 s · 1280×720 · 24 fps · EEVEE 4 samples）：[`video/shot.mp4`](video/shot.mp4)

![8 秒轻运镜 GIF（640×360，96 帧，1.99 MB）](video/shot.gif)

同帧对照页（本地 `file://` 打开，无外链/无 CDN）：[`compare.html`](compare.html) · 截图：[`shots/compare_v2.png`](shots/compare_v2.png) · [`shots/compare_v1.png`](shots/compare_v1.png) · [`shots/compare_overlay_1440.png`](shots/compare_overlay_1440.png) · [`shots/compare_v2_1440.png`](shots/compare_v2_1440.png) · [`shots/compare_mobile_390.png`](shots/compare_mobile_390.png)

---

## 结论先行

| 问题 | 结论（数字均实测，见 `verification.json`） |
| --- | --- |
| 试验做了什么？ | 用 `game-assets` 的 4 个原创/CC0 GLB + Godot 4.6 摆了一张 **1280×720 原创参考帧**（「风车小营」）；在 Blender 3.4.1 headless 里**从 0 程序化建模 6 个部件并导出独立 GLB**（ground / path / windmill / tree / bush / rock，合计 **1,034 tris**），再**重新导入 GLB**按 asset-db 布局以与参考帧完全相同的相机渲染；产出同帧对照页 + 1 轮迭代 + 8s 运镜。 |
| 验收结果？ | **全部 PASS**。v2：主体 bbox 宽误差 **4.79%**、高误差 **12.09%**（阈值 ≤15%）；主体区平均 L* 差 **2.51**（≤10）；全图主色 ΔE2000 **0.00**、下半画面主色 ΔE2000 **2.05**（≤15）；bbox IoU **0.794**（v1 0.320）。6/6 GLB 经 Godot 4.6 headless 导入 **0 ERROR**；`compare.html` Playwright 自检：console error 0 / pageerror 0 / 外部请求 0 / 1440 与 390px 无横向溢出；MP4 8.0s·1280×720·24fps 完整解码 0 错误；GIF 640×360·96 帧·1.99 MB（≤8 MB）。 |
| 迭代有效吗？ | 有效且可归因：v1 的 3 条差距（塔身受光不均 → 主体 mask 宽误差 67.38%；整体偏亮偏冷；dither 把纯天空抖成两个量化 bin → 主色 ΔE 37.43）经 **1 轮参数化迭代**（主光移到相机正前上方 + 按光照模型反解反照率 + 关 dither + 塔身比例微调）后：宽误差 67.38%→4.79%，主色 ΔE 37.43→0.00，L* 差 2.70→2.51；未改的机位/地平线/土路/树石位姿与天空像素保持回归一致。 |
| 成本？ | **¥0 / 0 credits / 0 付费 API / 0 下载**；1 个 worker、1 轮迭代、4 次静帧渲染（6.7–16.5 s/次）+ 192 帧运镜（94.0 s）。墙钟 **约 17 分钟**（含报告与文档；精确值见 `verification.json` → `wall_clock`，预算 90 分钟）。worker 会话 usage 见 `verification.json` → `usage`（deepseek-flash，cache_read 占绝对多数）。 |
| 视频里的工作流能复用吗？ | **方法层可以，需改 3 处**：① 量化口径要先防脆弱（v1 的 67% 宽误差其实是受光不均把颜色 mask 打散，指标要声明 mask 规则/覆盖率，最好用 ID/同机位 mask）；② Blender 默认 dither 会把纯色背景拆成两个量化 bin，应关 dither 或量化时合并邻 bin；③「一句风格反馈」必须翻译成可执行参数（受光/反照率/比例），且色值调整用「光照模型反解」而不是肉眼调。**不适用**：要求贴图/材质细节或复杂形体的资产（本次树/灌木只到色块近似）、「10 小时精修 / 4K 60fps」档位、「Token 管够」式无预算长跑。 |
| 与视频的差距？ | 1 镜 vs 21 镜；6 GLB vs 12 GLB；1280×720 静帧 + 8s 24fps 运镜 vs 4K 60fps 成片 / 15s 1080p 24fps；约 17 分钟单 worker 全包 vs 【视频自报】40 分钟→70% + 10 小时精修 / 1h10m17s 一轮；无材质贴图级细节与 1:1 造型。详见 §6。 |

---

## 1. 按工作流逐步执行情况（`token-abound-office.md` §5.2 / 7 环）

| 步 | 计划（§5.2） | 实际耗时（墙钟） | 产出 | 执行情况 |
| --- | --- | --- | --- | --- |
| 0 参考帧 | ≤10 min | 12:52:35–12:54:14（~1.7 min） | `reference/ref_1280x720.png`、`reference/godot_ref/{build_reference.gd,project.godot}` | ✅ 方案 A：Godot 4.6.stable GL Compatibility（Intel HD 6000 真实 GPU）摆景截图；4 个 `game-assets` 原创/CC0 GLB（临时拷贝到 `/tmp/token_trial_ref_godot/assets/` 导入）+ 地面/土路平面 + 暖色主光 + 纯色天空。 |
| 1 镜头拆解 | ≤8 min | ~2 min | `shot-breakdown.md` | ✅ 1 镜 S01 静帧：机位/FOV/地平线 y=375（52.1%）、主体 mask bbox（x 18.4–39.5%、y 33.3–80.3%、面积 7.32%）、10 个区域中位色 + L*、光源/环境/材质参数。 |
| 2 资产数据库 | ≤7 min | ~1 min | `asset-db.json` | ✅ 7 条（6 个重建部件 + sky/world）：`source`、`reuse_asset_id`、目标 bbox%、主色、建模参数、许可、用于哪一镜；另含 `reuse_gate`。 |
| 3 建模 + 静帧 | ≤20 min | 12:57:01 首张渲染（距 start 6.5 min）；v1→v2 共 4 次静帧 | `build_scene.py`、`models/*.glb`（6 个）、`models/{v1,v2}/*.glb`、`renders/{v1,v2,v2a}_1280x720.png`、`renders/{v1,v2a,v2}_metrics.json` | ✅ `Blender 3.4.1 -b --factory-startup -P build_scene.py -- --version v1|v2`；**先导出 GLB，再清空场景重新导入 GLB 摆位渲染**（保证渲染画面 = 导出资产）；v1 渲染 6.67 s、v2a 16.45 s、v2 9.80 s。GLB 经 Godot 4.6 headless 导入 0 ERROR（`renders/glb_check.log`、`renders/glb_import.log`）。 |
| 4 同帧对照页 | ≤10 min | ~3 min | `compare.html`、`shots/compare_v1.png`、`shots/compare_v2.png`、`shots/compare_{v1,v2,overlay}_1440.png`、`shots/compare_mobile_390.png`、`shots/compare-verification.json` | ✅ 单文件本地页：参考固定、成片 v1/v2 切换、叠加透明度滑块、量化表、色板、7 步回顾、迭代记录、复现命令；Playwright 自检 PASS（0 console error / 0 pageerror / 0 外部请求 / 1440 与 390 无横向溢出 / 图片全部加载）。 |
| 5 运镜（可砍） | ≤15 min | 13:03:05–13:05:04（~2 min；192 帧 94.0 s，0.49 s/帧） | `tools/render_orbit.py`、`video/shot.mp4`、`video/shot.gif`、`renders/orbit_first_frame.png` | ✅ 做了：相机绕主体 ±9° 轻摆 + 升降 0.25 m，8.0 s / 1280×720 / 24 fps / 192 帧；ffprobe 复核 + 完整解码 0 错误；GIF 640×360 / 96 帧 / 1.99 MB（≤8 MB）。**未按 §5.2 原定 10s，按 ≥8s 口径做 8.0s**。 |
| 6 迭代 1 轮 | ≤10 min | ~2.5 min（v2a 校准 + v2 最终） | `renders/v2_1280x720.png`、`CHANGELOG.md` | ✅ 一句反馈：「让塔身受光像参考一样均匀、整体色值靠向参考、天空主色别被抖散，其余构图别动」→ 参数化改受光/反照率/塔身比例/dither → 未改项回归表（见 `CHANGELOG.md`）。v2 内含 2 次渲染校准（v2a 保留为 `renders/v2a_*`）。 |
| 7 验收 + 报告 | ≤10 min | 贯穿 + 收尾 | `verification.json`、`tools/write_verification.py`、`README.md`、`CREDITS.md`、回填 `docs/workflows/token-abound-office.md` §8、更新 `docs/task-plans/research-docs.md` | ✅ 所有数字由脚本从实测文件汇总，不手写；媒体用 `cc-connect send` 发 1–3 个代表附件（截图 + GIF/MP4）。 |

> 全流程 8 步 + 报告墙钟约 17 分钟（见 `verification.json` → `wall_clock`）；**没有触发任何 kill criteria**（25 min 前出参考帧、45 min 前出首张 Blender 渲染、70 min 前 6 个 GLB 已落盘）。

## 2. 实际耗时与成本

| 项 | 实测值 | 证据 |
| --- | --- | --- |
| 墙钟 | **约 17 分钟**（12:50:29 开始；精确值见 `verification.json`；预算 90 min） | `verification.json` → `wall_clock` |
| 参考帧生成 | 12:52:35–12:54:14（含 `--import`） | 终端时间戳 |
| v1 建模 + 导出 + 渲染 | 7.9 s 总（建模+导出 1.2 s，渲染 6.67 s） | `TRIAL_BUILD_OK version=v1 … total_secs=7.88` |
| v2a 校准渲染 | 18.9 s 总（渲染 16.45 s，含首次 shader 编译） | `TRIAL_BUILD_OK version=v2 … total_secs=18.89` |
| v2 最终渲染 | 10.9 s 总（渲染 9.80 s） | `TRIAL_BUILD_OK version=v2 … total_secs=10.85` |
| 运镜 192 帧 | 94.0 s（0.49 s/帧，EEVEE 4 samples，1280×720） | `ORBIT_OK frames=192 fps=24 samples=4 secs=93.96` |
| MP4 + GIF 编码 | ~10 s | ffmpeg 输出 |
| 现金 / credits | **¥0 / 0 Tripo credits / 0 付费 API / 0 下载** | 全程只用本机 Blender/Godot/Playwright/ffmpeg |
| 迭代轮次 | 1 轮（v1 → v2；v2 内 2 次渲染校准） | `CHANGELOG.md` |
| worker | 1 个 `general-purpose`（一人多角，方案允许） | 本任务 |
| token / 工具调用 | transcript usage 快照：见 `verification.json` → `usage`（`output_tokens`、`input_tokens`、`cache_read_input_tokens`、工具调用计数） | 解析本次 worker 会话 jsonl |

## 3. 产出物与如何运行

```text
docs/token-abound-trial/
├── README.md                 # 本报告
├── CHANGELOG.md              # 迭代记录（v1 → v2a → v2 + 回归表）
├── CREDITS.md                # 原创/CC0 资产与工具许可
├── verification.json         # 全部实测数字（metrics/glb/page/video/usage/wall_clock）
├── shot-breakdown.md         # 1 镜镜头表 + 量测参数
├── asset-db.json             # 资产数据库（6 重建 + sky；复用/新建/许可）
├── build_scene.py            # Blender 3.4.1 程序化建模 + GLB 导出 + 同机位渲染（V1 / V2 参数）
├── compare.html              # 同帧对照验收页（本地、无外链、无 CDN）
├── reference/
│   ├── ref_1280x720.png      # 原创参考帧（Godot 4.6 摆景）
│   └── godot_ref/{build_reference.gd, project.godot}
├── models/
│   ├── {ground,path,windmill,tree,bush,rock}.glb   # 最终（= v2）6 个独立 GLB，1,034 tris
│   ├── v1/*.glb              # v1 快照（做回归对比用）
│   └── v2/*.glb              # v2 快照（orbit 脚本引用）
├── renders/
│   ├── v1_1280x720.png · v2a_1280x720.png · v2_1280x720.png · orbit_first_frame.png
│   ├── v1_metrics.json · v2a_metrics.json · v2_metrics.json
│   ├── palette_ref_v1_v2.json · glb_check.log · glb_import.log
├── shots/                    # compare_v1/v2 截图、1440 全页、overlay、mobile 390、自检 JSON
├── tools/                    # measure_scene.py · verify_compare.js · render_orbit.py · write_verification.py
└── video/                    # shot.mp4（8.0s 1280×720 24fps）· shot.gif（640×360 96 帧 1.99MB）
```

**如何查看 / 运行**

```bash
# 看对照页（本地 file:// 打开即可，无需联网）
open docs/token-abound-trial/compare.html

# 复现参考帧（先把 game-assets 4 个 GLB 拷到 /tmp/token_trial_ref_godot/assets/，见 CREDITS.md）
godot --path /tmp/token_trial_ref_godot --import
godot --path /tmp/token_trial_ref_godot --resolution 1280x720 -s build_reference.gd

# 复现建模 + GLB 导出 + 同机位渲染（Blender 3.4.1）
cd docs/token-abound-trial
/Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -P build_scene.py -- --version v2 --out-dir .

# 复算指标 / 色板
python3 tools/measure_scene.py palette --ref reference/ref_1280x720.png
python3 tools/measure_scene.py compare --ref reference/ref_1280x720.png --render renders/v2_1280x720.png --out renders/v2_metrics.json

# 运镜（可选）+ MP4/GIF
/Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -P tools/render_orbit.py -- --frames-dir /tmp/trial_orbit --frames 192 --samples 4
ffmpeg -y -framerate 24 -i /tmp/trial_orbit/frame_%04d.png -c:v libx264 -pix_fmt yuv420p -crf 18 -movflags +faststart video/shot.mp4

# 对照页自检（Playwright） + 汇总 verification.json
node tools/verify_compare.js
python3 tools/write_verification.py

# GLB 校验（Godot 4.6 headless：把 models/*.glb 放进临时项目 models/ 并运行 check.gd；日志见 renders/glb_check.log）
```

## 4. 验收证据

| 层 | 项 | 结果 | 证据文件 |
| --- | --- | --- | --- |
| E0 可运行 | 6 个 GLB 经 Godot 4.6 headless `--import` + `load()` 实例化 | **6/6 OK，0 ERROR**；bush 500 / ground 2 / path 2 / rock 80 / tree 380 / windmill 70 tris | `renders/glb_check.log`、`renders/glb_import.log`、`verification.json` → `glb` |
| E0 可运行 | `build_scene.py` 一条命令 `GLB → 重新导入 → 同机位渲染` | ✅ v1 7.9 s、v2 10.9 s，末行 `TRIAL_BUILD_OK` | `build_scene.py`、终端日志 |
| E0 可运行 | `compare.html` `file://` 打开 | **0 console error / 0 console warning / 0 pageerror / 0 外部请求**（请求 4 个全是 `file://`）；图片全部加载；v1/v2 切换与滑块联动正确；1440 与 390px 无横向溢出 | `shots/compare-verification.json` |
| E1 视觉/媒体 | 同帧对照 ≥2 版 | v1 + v2（另有 v2a 校准稿）+ 叠加滑块；`shots/compare_v1.png`、`compare_v2.png` 等 6 张截图 | `shots/` |
| E1 视觉/媒体 | `models/` ≥5 GLB | **6 个**，1,034 tris，总 119,132 B | `models/`、`verification.json` |
| E1 视觉/媒体 | `renders/` ≥2 张 1280×720 | v1 / v2a / v2 共 3 张 + orbit 首帧 | `renders/` |
| E1 视觉/媒体 | 运镜 MP4/GIF | MP4 **8.0 s / 1280×720 / 24 fps / 192 帧**，ffprobe 复核，完整解码 0 错误；GIF 640×360、96 帧、**1.99 MB** | `verification.json` → `video` |
| E2 量化 | 主体 bbox 占比误差 ≤15% | v2：宽 **4.79%** / 高 **12.09%**（v1：67.38% / 5.90%） | `renders/v2_metrics.json` |
| E2 量化 | 主体区平均 L* 差 ≤10 | v2：**2.51**（v1：2.70） | 同上 |
| E2 量化 | 主色 ΔE2000 ≤15 | v2：全图 **0.00**（参考/渲染均 `#6f8fb0`）、地面 **2.05**（v1：37.43 / 5.06） | 同上 |
| E2 量化 | 其余记录 | bbox IoU 0.320→**0.794**；中心偏移 v2 (+0.82, +3.40) 百分点；主体 ΔE2000 1.88；轮次 1；墙钟与 usage 记录 | `verification.json` |
| 交付 | README 效果展示 + 媒体 + 计划文件 + CREDITS | 3 图 + GIF + MP4；`cc-connect send` 发送；`docs/task-plans/research-docs.md` 更新 done；`CREDITS.md` 记录 asset_ids/许可 | 本目录 + 计划文件 |

> **量测口径提醒**：主体 = 风车奶油色塔身颜色 mask（ROI x 18–40.7%、y 15–86%；`R>170,G>145,B<190,G−B>20,0<R−G<40`），参考帧与渲染帧用同一规则。v1 因塔身右面落入自阴影（`rgb 169,167,140`）被 mask 排除，宽误差 67% 被放大——这是受光问题，不只是几何问题（见 §5）。

## 5. 效果自评（自查，非独立复评）

**做得好的**

- **构图/比例/色值可量地对上**：v2 全部 8 项阈值 PASS；地面 `78,122,57`、土路 `172,139,86`、屋顶 `44,53,68`、树冠绿色 `81,125,55` 与参考中位色几乎逐值一致；天空逐像素 `111,143,176`；地平线同为 y=375。
- **资产是真可复用**：6 个 GLB 单 mesh、材质槽清晰、Godot 4.6 headless 0 ERROR 导入；树/灌木/岩石按 asset-db 参数化（种子固定、可改参数重建）。
- **流程闭环**：`build_scene.py` 一条命令完成「建模 → 导出 → 重导入 → 同机位渲染」；`measure_scene.py` 可复算任何新渲染帧；对照页让非技术的人也能对照切版、叠加验收。
- **迭代归因清楚**：v1→v2 的 3 个失败项各有根因、参数改动和回归对照，不是盲调。

**不够好的（如实写）**

- **树/灌木/岩石是低模色块近似**：参考里的树冠是细碎叶片、灌木带花枝，重建只是 icosphere 团簇——中位色对上了，但轮廓/细节相似度明显低于视频里 Blender 手工精修级的成片。
- **风车**：参考是带贴图（深蓝屋顶+红边+通风口）的 Tripo 模型；重建为 8 边锥台+锥顶+红檐环，且屋檐在塔顶投下一圈阴影带（参考没有）——这是主体 mask 高误差 12.09% 偏大的直接原因之一。
- **岩石亮度偏高**（灰 mask 中位 114,116,108 vs 参考 97,101,97）；整体风格更像「概念块面」而不是可外放的成品美术。
- **量化口径有脆弱性**：颜色 mask 对受光/阈值敏感（见上）；本次靠「同一规则 + 两面受光一致」才让指标成立，不应当作通用保真度证明。
- **单 worker 自查**：没有独立美术/QA 复评，分数与「像不像」的主观判断由实现者给出。
- **一步没按原方案**：运镜做了 8.0s（方案写 10s）；v2 内有 2 次渲染校准（中间稿 `v2a` 保留）。

## 6. 与视频里效果的差距

| 维度 | 视频（【视频自报】/画面文字） | 本试验（实测） | 差距 |
| --- | --- | --- | --- |
| 镜头数 | 21 镜（S01–S21）+ 121 组同帧对照静帧 | 1 镜 S01 静帧；对照页 3 组（v1/v2/叠加） | 规模 1/21；无运镜分镜表 |
| 可复用 3D 资产 | 12 个独立 GLB + Blender 工程 + 渲染源码/脚本 | 6 个独立 GLB（1,034 tris）+ `build_scene.py` + 渲染脚本 | 数量 1/2；无贴图/材质工程；无 GLB 贴图 |
| 渲染规格 | 4K 60 fps 成片 / 1080p 预览；F1 15 s 1080p 24 fps | 1280×720 静帧 ×3 + 8.0 s 1280×720 24 fps 运镜 | 分辨率 1/9（4K 线）、帧率 24 vs 60 |
| 建模耗时 | 40 分钟 → 70% 模型；10 小时 → 精修；F1 一轮 1h10m17s | 全流程约 17 分钟（建模+渲染 < 1 分钟） | 本试验是简化场景，不能换算成「10 小时精修」的质量档 |
| 迭代方式 | 一句风格反馈 + 参考图 → 重渲染前 4.46 s + 回归 | 一句反馈 → 参数化重渲染 v2（2 次校准）+ 回归表 | 没有「只重渲染受影响分区」的区间机制（本试验是整帧 10 s 重渲，成本可接受） |
| 资产来源 | 《流浪地球》官方设定素材库（授权【未验证】）+ 自制模型 | 仅原创/CC0：`game-assets` 4 项摆参考帧 + 程序化重建 6 个 GLB | 版权合规；无外部素材 |
| 量化验收 | 只有「同帧对照 / 六处重点复核 / 完整解码」，无帧级误差 | bbox 误差 / 平均 L* 差 / 主色 ΔE2000 / IoU + 脚本复算 | 我们多了一层可量化；视频的审美判断仍更强 |
| 成本透明度 | 未披露 token/费用 | ¥0；usage 快照可读 | — |

## 7. 工作流可复用结论（有效 / 需改 / 不适用）

**有效（直接复用）**

1. **先量测后建模**：把参考帧拆成机位/bbox/色值/L*/光源参数后再写建模脚本，v1 一次就拿到构图相近（高误差 5.90% 已过、L* 差 2.70 已过）。
2. **Asset-first + 导出后重导入渲染**：部件单独建、单独导出 GLB（可复用资产），渲染前清场景重新导入——保证「渲染出来的 = 交付的资产」，也天然得到 Godot 导入校验对象。
3. **同帧对照页 + 叠加滑块**：把「像不像」变成可切换/可叠看的验收物；对本次找差距非常直接（叠加一眼看出塔身高度差）。
4. **光照模型反解反照率**：`albedo_lin = target_lin / (ambient + S/π·cosθ·sun)` 让一次改动把地面/土路/塔身/屋顶全部拉到 ΔE 0–2（比肉眼调色稳定得多）。
5. **固定机位/固定种子/脚本化**：Blender headless 10 s 内出静帧，Playwright 15 s 内自检完页面——迭代成本低到可以「多渲一次再定稿」。

**需改（下次照做）**

1. **量化口径要防脆弱**：主体颜色 mask 会被受光不均放大误差（v1 宽误差 67% 根因是右面自阴影）；建议指标里同时记录 mask 覆盖率/分面阈值，或第一步就从参考帧导出一张同机位 ID mask（Godot 可另出一张 mask 图）再比对。
2. **Blender 默认 `dither_intensity=1`**：纯色背景会被抖到两个量化 bin，主色指标直接失真；建模/渲染脚本默认 `dither_intensity=0`，或量化时合并相邻 bin。
3. **「一句风格反馈」要能翻译成参数**：本试验把反馈落成「受光方向/强度、环境光、反照率、塔身比例、dither」五类参数；纯感性描述在脚本化流程里落不了地——这也是与视频「Astra 连续看参考图」最大的能力差。
4. **每步耗时自动记录**：本次用终端 `date` 手工记录；下次在 `build_scene.py`/`write_verification.py` 里写时间戳日志，直接产 wall-clock 表。
5. **迭代轮次与中间稿管理**：v2 内部做了 2 次校准（v2a 保留）；若严格按「≤1 轮」口径，应在开渲前用「数学反解 + 小图」把校准做完，只留 v1/v2 两次正式渲染。

**不适用 / 慎用**

1. **材质/贴图级相似度**：程序化低模 + 纯色反照率只能对齐「构图/色调/块面」，不能替代贴图/雕刻级精修（树冠、灌木花枝、屋顶通风口等细节对不上）。
2. **「1:1」的声称**：bbox/L*/ΔE 过阈值 ≠ 视觉 1:1；本试验只敢说「主体比例与主色对齐」。
3. **长时间自主 + Token 管够**：视频的 10 小时精修/4K 60fps 需要不封顶预算；我们这边必须保留时间盒/轮次上限/¥0 硬约束（本次 1 worker、1 轮、0 credits、0 下载，全部守住）。
4. **单 worker 一人多角**：只适合「最小试验/可行性验证」；正式项目仍走 playbook 角色链（设计→美术 brief→实现→独立 QA→独立美术复评），本次自评只能算自查。

**回填到父任务文档**：`docs/workflows/token-abound-office.md` 新增 §8「试验回填（T-20261216-006）」。

## 8. 已知风险与局限

- 参考帧是本任务用 Godot 自摆的**原创**简单场景（非电影素材），复杂度远低于视频里的太空电梯片段；本试验只验证流程与量化口径，不代表复杂场景可行性。
- 主体量化用颜色 mask，规则写死在 `tools/measure_scene.py`（`SUBJECT_ROI` + 阈值）；换场景需重新标定，不能直接套用。
- 单 worker 自查，无独立 QA/美术复评；「效果自评」中的主观判断不代表独立验收结论。
- Blender 3.4.1 EEVEE Legacy 在 Intel HD 6000 上渲染正常（静帧 7–16 s，运镜 0.49 s/帧）；换机器/版本需重测（4.2 EEVEE Next 在本机会崩，见 playbook）。
- 运镜为 8.0 s（方案写 10 s，E1 口径 ≥8 s）；v2 内做 2 次渲染校准（`renders/v2a_*` 为中间稿）。
- `compare.html` 只做本地 `file://` 验收（不部署、不发外链）；所有图片与数据均为相对路径。
- 所有数字来自本机实测文件（`renders/*_metrics.json`、`shots/compare-verification.json`、`renders/glb_check.log`、ffprobe 输出、transcript usage），复算脚本为 `tools/write_verification.py`。
