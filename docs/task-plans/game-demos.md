# 任务规划 · 游戏 Demo

## 进行中

## T-20261217-001 · 复刻「GPT 6.3 astra 以后想玩什么游戏自己做就行了」视频里的游戏（今日头条 7719951555369157156）
- 来源: 飞书消息（2026-12-17，https://m.toutiao.com/is/1bqWHsMXQAY/ → https://m.toutiao.com/video/7719951555369157156/，82s，UP 越野狂飙模拟营；描述：“GPT 重回王座 6.3 astra…以后想玩什么游戏自己做就行了，游戏行业迎来了自己的红果时代。连这个视频也是我一句话让他剪辑的，配音和音乐也是他自己用 browser use 用 tts 和 google flow music 做的”；用户要求“复刻游戏”）
- 类型: game-demo（视频→Godot 游戏复刻 / 视频拆解）
- 目标: 拆解视频里展示的游戏（类型/玩法/画面/操作/UI/机制/美术/音乐线索），用 Godot 4.6 复刻一个原创可玩的同款玩法 vertical slice（原创名称/美术/素材，不复制原游戏素材/品牌）
- 交付: `godot-astra-game-replica/` 可运行 Godot 4.6 GL Compatibility 项目；`docs/参考拆解.md`（时间码/玩法/画面，参考帧只存本地）；README 效果展示（截图 + GIF/MP4）；TECH/迭代/CREDITS/复刻来源与效果对照；headless 600 帧 0 ERROR + smoke + 真实 GPU 截图 ≥8 + 12–15s MP4/GIF + perf
- 约束: 原创资产与名称（不复制视频/游戏素材/角色/品牌）；Godot 4.6 GL Compatibility；1280×720；Intel 30fps+；参考帧不入库；不引入外部 CDN/付费素材
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261217-001/result.md
- 验证: headless 600 帧 0 ERROR；smoke `ASTRA_GAME_SMOKE_OK checks=166 failures=0`；`ASTRA_GAME_SHOTS_OK count=12`（真实 GPU 1280×720）；perf `PERF_ASTRA_GAME_OK`（Intel HD 6000 1280×720 GL：title 152.4 / overworld 138.9 / fire_blow 135.7 / fishing 127.8 / build_mid 96.8 / win 106.2 FPS，P95 9.90–13.89ms，dc 92–209；真实窗口 36.4–39.4 FPS）；14.73s MP4 4.6MB + GIF 5.7MB；`bash godot-astra-game-replica/tools/verify.sh` → ALL_PASS
- 结论: 视频里是「ASTRA / 荒岛求生」Q 版 3D 荒岛生存沙盒（无敌人）：5 步钻木取火+吹火风力/火候（37%→6%）、…→! 试探/咬钩钓鱼+张力收线、81 件 6 阶段搭屋+4 色屋顶+烟囱烟、室内壁炉（未覆盖）；原创新名《星火暖屿》+ 原创程序化 low-poly 3D（无外部素材，asset_ids=[]）+ 代码合成 18 条音效；覆盖 5 步取火（含吹散 37%→6%）、钓鱼三段、81 件搭屋、采集、计分/胜利/失败/重开/暂停参数面板；未覆盖室内剖面/家具/壁炉、拖拽手势、BGM/旁白；单 worker 无独立美术/QA 签字（已记迭代记录）；相对父任务新增可玩工程 + 12 图 + 14.73s 录屏 + 166 项 smoke + perf + 5 份文档
- 关键 skills / 工具: gamedev-router、godot-shaders、godot-3d-essentials；agent=game-engineer；yt-dlp/ffmpeg 抽帧、Godot 4.6 headless/真实 GPU/Movie Maker、ffmpeg、PIL 取色

## T-20261216-004 · 按新沉淀工作流做最小试验：Godot 3D 美术原型（T-20261216-003 依赖）
- 来源: 飞书消息（2026-12-16，“沉淀工作流，并试验一下效果”）；依赖: T-20261216-003（工作流文档）
- 类型: game-demo（3D 美术原型 / 工作流试验 / Godot）
- 目标: 按 `docs/workflows/gpt63-astra-game-day.md` 做一次最小端到端试验（原创“巨神背上/星髓峡谷”方向 3D 美术原型）：概念→1–2 个模型（Tripo CLI 小额度或复用 game-assets/程序化）→ Godot 4.6 GL Compatibility 可跑图 3D 场景（篝火起点、可移动角色、巨神体表峡谷/山/树/水）→ 贴图/材质对照概念改 ≥2 轮 → 真实 GPU 出图/视频；写试验报告（时间、成本、效果、与视频差距、工作流可复用结论）
- 交付: `godot-giant-back-trial/` 可运行项目；`docs/TRIAL_REPORT.md`（步骤/耗时/成本/迭代前后对照/结论）；README 效果展示（截图 + GIF/MP4）；TECH/迭代/CREDITS/复刻来源与效果对照；headless 600 帧 0 ERROR + smoke + 真实 GPU 截图 ≥6 + 10–12s MP4/GIF + perf
- 约束: 原创名称/美术（不直接用《巨神星髓》名称/素材）；Godot 4.6 GL Compatibility（本机）；1280×720；Intel 30fps+；Tripo 调用需节制（记录实际 credits，≤小额；不可用则用 game-assets/程序化替代并说明）；参考帧不入库；不改其他项目
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261216-004/result.md
- 验证: headless 600 帧 0 ERROR；smoke `GIANT_BACK_SMOKE_OK checks=125 failures=0`；`GIANT_BACK_SHOTS_OK count=12`；perf `PERF_GIANT_BACK_OK`（Intel HD 6000 1280×720 GL：r02_follow 67.0 / fire 64.3 / ribs 70.5 / ledge 72.6 FPS，P95 17.57–18.73ms，dc 58–212）；12.0s MP4 15.8MB + GIF 5.7MB；`bash tools/verify.sh` → ALL_PASS
- 结论: 方法层可复用且单 worker ~35–40 分钟跑通；成本 ¥0（Tripo 余额 25 credits ¥1.75 < 单次 40 → 0 调用；复用 kaykit-rogue-hooded CC0 + foliage-tree/rock/bush + PIL/NumPy 程序化贴图 v1/v2 + 程序化几何）；概念三选一选 B，r01→r02 两轮对照概念整改（贴图 v2、骨廊提亮、雾/光比、叶卡 44/34→64/56、星点 110→150）；自评 6/10 原型级（无 Blender 雕刻/6 轮/独立美术复评/2D 出图/Tripo 资产，已知风险与既有问题已记）；相对父任务新增可运行工程+实测证据+可复现工具链
- 关键 skills / 工具: gamedev-router、godot-3d-essentials、godot-shaders、performance-optimization；agent=game-engineer；Godot 4.6 headless/真实 GPU、PIL/NumPy、ffmpeg、Tripo CLI 余额查询

## T-20261215-014 · 独立美术复评 + 整改 brief：2D 水面 Lab（T-20261215-010 重试，T-20261215-008 follow-up）
- 线程: T-20261215-008；父任务: T-20261215-008（done）；重试: T-20261215-010（failed：worker API ECONNRESET，无产出）
- 类型: game-demo（独立美术复评 / 参考对比 / 整改 brief）
- 目标: 同 T-20261215-010——对照原视频（B 站 BV16zCRzjEaP）参考帧与 `godot-creek-water-lab/` 当前截图/GIF，量化诊断视觉差距，输出 P0–P2 整改 brief + fail-closed 验收阈值；不改代码/资产
- 交付: `godot-creek-water-lab/docs/art-review/T-20261215-010-brief.md`（文件名沿用，供 T-20261215-011 引用）+ metrics JSON + 对比图（含参考帧的图只存本地不入库）；媒体
- 约束: 参考帧用本地 `/tmp/creek_water_ref/`（不入库）；不复制视频素材；只评审不改代码；中文
- 指派: game-art-director worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261215-014/result.md
- 验证: 参考升级 1280×720（`/tmp/creek_water_ref/ref720.mp4`，本地）重抽 50 帧 + 6 段 0.8 s 连续帧；`METRICS_OK`：ours 8 模式 / ref 11 帧 / 7 组 ΔE2000 / 跨模式一致性 / 构图占比 / 15 段动画窗口 / UI 覆盖率与对比度；未改任何项目代码/资产
- 结论: **REJECT（加权 4.1/10）**——机制/工程/性能全过（smoke 238、91.5–228.7 FPS），观感停在程序化原型；3 条 P0：P0-1 场景美术重做（66% 平草地 / 平涂石头 / 13px 棕岸线 / 无白沫环）、P0-2 06 综合水体（白·高光 13.9% vs 1.6%，L* 跨度 56 vs 28，浅水 ΔE 17.2）、P0-3 构图 + 默认 HUD 瘦身（可见水面 9.7% vs 44–58%，HUD 30.5% vs ≈8%）；P1：02 流向反且慢 2.9×、07 暗 18 L*、08 过饱和、01 图集重画、07 石挡波、UI 字号/对比；复评门槛（T-012）：加权 ≥6.5 + P0 全关 + P1 ≥80% + smoke/perf ≥30fps；相对父任务新增：720p 参考、metrics JSON、测量脚本

## T-20261215-013 · 复刻「GPT-6.3 Astra 6 小时做的无限地图机甲游戏」（今日头条视频 7719016281650790962）
- 来源: 飞书消息（2026-12-15，https://m.toutiao.com/video/7719016281650790962/，“复刻”；标题：“GPT-6.3 Astra 6 小时做的无限地图机甲游戏，纯代码，没有外部资源，没有使用Blender，优化非常好，Mac book air 都能流畅运行”，约 40s）
- 类型: game-demo（Godot 3D 无限地图机甲游戏复刻 / 程序化 / 性能）
- 目标: 拆解视频（机甲外形/移动/战斗/无限地图/敌机/UI/镜头/画面氛围），用 Godot 4.6 复刻原创 3D「无限地图机甲游戏」vertical slice：分块程序化无限地形（流式生成/回收、内存有界）、可驾驶机甲（移动/转向/冲刺/跳跃或喷射）、射击/锁定/武器切换、敌机 AI/波次、HUD/小地图/计分、纯代码程序化资产、优化（MultiMesh/对象池）
- 交付: `godot-mecha-infinite/` 可运行 Godot 4.6 GL Compatibility 项目；`docs/参考拆解.md`（时间码/拆解，参考帧只存本地）；README 效果展示（截图 + GIF/MP4）；TECH/迭代/CREDITS/复刻来源与效果对照；headless 600 帧 0 ERROR + smoke + 真实 GPU 截图 ≥8 + 12–15s MP4/GIF + perf
- 约束: 原创程序化资产（无外部模型/贴图/Blender；参考帧不入库、不复制视频素材/品牌）；Godot 4.6 GL Compatibility；1280×720；Intel 30fps+；无限地图须真正流式生成/回收（可量化：长时间移动 chunk 无限、内存有界）
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261215-013/result.md
- 验证: headless 600 帧 0 ERROR；`MECHA_INFINITE_SMOKE_OK checks=184 failures=0`；真实 GPU Intel HD 6000 1280×720：标题 109.0 FPS/P95 14.65ms，autoplay 战斗 79.1 FPS/P95 22.52ms/P99 26.55ms/dc 125/节点 85；12 张截图（`MECHA_INFINITE_SHOTS_OK n=12`）；15s MP4+GIF；`verify.sh` ALL_PASS
- 结论: 纯代码程序化原创 3D 无限地图机甲 vertical slice；复用 GT-G01（MultiMesh/扁平数组/对象池）+ GT-R17（GL 自算光照 fallback），asset_ids=[]；参考视频为纯飞行探索，保留其视觉语言/HUD 版式并新增原创战斗/敌机/波次/计分/雷达/autoplay；已知：无独立 QA/美术复评、相机无遮挡避让、偶发单帧 162ms、无音频

## T-20261215-010 · 独立美术复评 + 整改 brief：2D 水面 Lab「效果没有视频那么好」（T-20261215-008 follow-up）
- 线程: T-20261215-008（同一条河 8 种 2D 水面做法 · godot-creek-water-lab）
- 父任务: T-20261215-008（done）；依据: 用户 2026-12-15 反馈“效果没有视频那么好”
- 类型: game-demo（独立美术复评 / 参考对比 / 整改 brief）
- 目标: 对照原视频（B 站 BV16zCRzjEaP）参考帧与 `godot-creek-water-lab/` 当前真实 GPU 截图/GIF，逐项诊断视觉差距（水面配色/明暗/层次/纹理、河岸与场景美术、折射/倒影/焦散/波光、高度场/浅水可读性、动画节奏、镜头构图、UI 等），输出 P0–P2 整改 brief（问题→参考依据/时间码→根因→可执行改法→可测验收阈值）与 fail-closed 复评门槛；不改代码/资产
- 交付: `godot-creek-water-lab/docs/art-review/T-20261215-010-brief.md` + metrics JSON + 对比图（含参考帧的图只存本地不入库）；媒体
- 约束: 参考帧用本地 `/tmp/creek_water_ref/`（360p 匿名流，可自行拉高清源存本地）且不入库；不复制视频素材；给可测参数；只评审不改代码；中文
- 指派: game-art-director worker（dispatcher）
- 状态: failed
- 产出: /Users/ks_128/.cc-connect/tasks/failed/T-20261215-010/result.md
- 备注: worker API ECONNRESET（14:31 启动，14:47 失败，无产出）→ 重试 T-20261215-014

## T-20261215-011 · 2D 水面 Lab 视觉整改（按 T-20261215-010 brief，T-20261215-008 follow-up）
- 线程: T-20261215-008；父任务: T-20261215-008（done）；依赖: T-20261215-014（T-20261215-010 重试）美术复评 brief
- 类型: game-demo（视觉整改 / shader 美术 / 性能回归）
- 目标: 按 T-20261215-010 的 P0–P2 brief 整改 `godot-creek-water-lab/` 8 种水面视觉与观感（配色/层次/水纹细节/河岸/石头/倒影/折射/焦散/波光/高度场/浅水/动画节奏/镜头/UI），尽量接近原视频观感；保留全部既有功能、smoke 全过、性能 30fps+
- 交付: 更新 `godot-creek-water-lab/`；新截图 ≥12 + 14.5s MP4/GIF；更新 TECH/迭代记录/README 效果展示；smoke/perf 全过；媒体
- 约束: 原创（参考帧只本地不入库、不复制视频素材）；Godot 4.6 GL Compatibility；1280×720；Intel 30fps+；不改其他项目
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261215-011/result.md
- 验证: `CREEK_WATER_SMOKE_OK checks=271 failures=0`（238→271，+33）；headless 600 帧 0 ERROR；`CREEK_WATER_SHOTS_OK count=17`；autoplay `frames=380 elapsed=14.56`（Movie Maker 436/14.52）；`PERF_CREEK_WATER_OK`：Intel HD 6000 8 默认模式 57.1–227.3 FPS / P95 7.61–25.11 ms / dc 50–60（单独一轮 mode8 64.9 FPS；并发高 48.9 FPS）；`bash tools/verify.sh` → `VERIFY_OK`；metrics：06 水面 0.327 / 绿 0.163 / 暖色 0.208 / L_p90 70.4 / HUD 0.117 / ΔE 2.3·4.3·4.4 / 跨度 27.5 / 白 0.99% / iso 0.03% / Lap 10.10 / 岸带 L74.4 hue188 / 白沫环 8/9 块；02 流速 +60 px/s 向右；07 Lmed 56.4 ΔEmid 2.5；08 sat 0.369 Lmed 63.1 Lap 8.82；01 ΔE 4.4/6.1/5.1 hue195.3 跨度29.4 白1.17%；运动能量 11.09/2.33/2.23/2.20/2.23/1.03；L 极差 10.8 / sat 极差 0.041；UI 对比 11.56:1 字号 12/13/14/26 按钮 32+
- 结论: 按 brief 完成 P0-1/P0-2/P0-3/P1-1/P1-2/P1-3/P1-4/P2-1/P2-2/P2-4（P2-3 河道编辑加点/预设未做）；所有 brief §B P0 阈值、§C P1 阈值均达标（多项临界：06 L_p90 70.4、跨度 27.5、07 Lmed 56.4、08 Lap 8.82、02 能量 2.33、03 能量 2.23）；08 运动能量 0.30 低于 §3 参考（为满足 Lap≤9，C 表未列）；相对父任务新增：加宽加弯河道 + 11 石多面体受光/白沫环/湿地表/暖叶/树冠/木栈桥、统一水色 + 06 重做、01 新图集、02 流向修正、07 石挡波、HUD 瘦身折叠、后处理、速度热图、17 截图 + 新 MP4/GIF + metrics/selfcheck；实现者自测，独立复评留 T-20261215-012

## T-20261215-012 · 2D 水面 Lab 整改后独立美术复评（T-20261215-008 follow-up）
- 线程: T-20261215-008；父任务: T-20261215-008（done）；依赖: T-20261215-011（整改完成）
- 类型: game-demo（独立美术复评 / 放行门禁）
- 目标: 按 T-20261215-010 brief 的验收阈值复评整改后的 `godot-creek-water-lab/`（对照参考帧/原视频），逐项判定 PASS/REJECT、列残留 P0–P2、判断是否达到“接近视频观感”，给放行结论
- 交付: `godot-creek-water-lab/docs/art-review/T-20261215-012-rereview.md` + metrics/对比（参考帧不入库）；媒体
- 约束: 独立评审不改代码/资产；参考帧只本地不入库；中文
- 指派: game-art-director worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261215-012/result.md
- 验证: 独立重抽 720p 参考帧（12 帧 + 7 段连续帧）与 435 帧录屏帧 → `measure_art_review_010.py` → `docs/art-review/T-20261215-012-metrics.json`（逐值复现 T-011 selfcheck）；新增 `docs/art-review/check_rereview_012.py` → `T-20261215-012-checks.json` → `CHECKS_OK`（B 18/18、C 20/20、perf 2/2）；复评本人复跑 smoke `checks=271 failures=0`、headless 600 帧 0 ERROR；真实 GPU 临时取证展开面板（06/08）正常；17 截图 1280×720 / MP4 14.5 s 435 帧 / GIF 145 帧；含参考帧的并排/缩略图/4× 局部只存本地 `/tmp/creek_art_review_012/extra/` 不入库
- 结论: **PASS（复评通过），加权 6.84/10（T-010 4.1 → 6.84）**；三条 P0 全关（06 水面 32.7% / 绿 16.3% / 暖色 20.8% / L_p90 70.4 / HUD 11.7% / ΔE 2.3·4.3·4.4 / 跨度 27.5 / 白 0.99% / 孤点 0.03% / Lap 10.10 / 岸带 74.4·188° / 白沫环 8/9）；画面进入“同一完成度层级的风格化作品”，达到“接近视频观感”的量化判据，但还不是“像视频”，且低于外放线 7.0（差 0.2）。残留：P1-1 01 拼砖接缝+3.6× 闪烁（能量 11.09、corr 0.42、tile 120 vs 帧 128）、P1-2 08 近乎静止（能量 0.30 vs 2.79）、P1-3 02/03/04 白浪脊成团；P2×6（白沫环圆规感、07 点击暗斑、石头暗面过重、`10_param_panel_rain.png` 实为折叠面板、开关按钮 28px、焦散偏弱）。流程债：25% 缩略图盲测 1/2（复评人本人 1/1 通过，第 2 人未执行）。相对父任务新增：独立复测 metrics + 自动阈值判定脚本/JSON + 25% 盲测 + 01/08 动画证据 + 展开面板 GPU 取证（本地）
- 后续: 若冲外放线 7.0 → 新建整改 follow-up（P1-1 → P1-2 → P1-3 → P2）

## T-20261215-008 · 复刻「同一条河，8 种做法！Godot 4 的 2D 水面是怎么动起来的？」（B 站 BV16zCRzjEaP）
- 来源: 飞书消息（2026-12-15，https://b23.tv/5WsIur0 → https://www.bilibili.com/video/BV16zCRzjEaP，601s，UP 左右互搏猫；简介含章节：00:30 序列帧/01:19 UV 滚动/02:04 多层噪声/02:43 曲线网格与河道转弯/03:40 流场贴图与绕流/04:54 折射水深倒影焦散波光/06:44 高度场波纹干涉反射/07:56 浅水模拟与开关闸门/08:59 River2D 插件编辑河道/09:35 选型建议；插件地址 https://github.com/waitingfy/godot-creeklight-2d.git）
- 类型: game-demo（Godot 2D 水面 shader / 浅水模拟 / 视频复刻）
- 目标: 用 Godot 4.6 复刻视频「同一条河 8 种 2D 水面做法」为可交互对比 Demo：同河床下逐一切换/叠加 8 种做法（序列帧平铺、UV 滚动、多层噪声、曲线网格+河道转弯、流场贴图绕流、折射/水深/倒影/焦散/波光、高度场波纹+干涉、浅水模拟+开关闸门水位），带分层开关、参数面板、点水涟漪/下雨/闸门/河道编辑交互与选型建议表
- 交付: `godot-creek-water-lab/` 可运行 Godot 4.6 GL Compatibility 项目；`docs/参考拆解.md`（时间码/8 种做法原理与参数/选型表，参考帧只存本地）；README 效果展示（截图 + GIF/MP4）；TECH/迭代/CREDITS/复刻来源与效果对照；headless 600 帧 0 ERROR + smoke + 真实 GPU 截图 ≥8 + 12–15s MP4/GIF + perf
- 约束: 原创实现（不复制视频素材；River2D 插件仓库无 license → 只学思路/不复制代码或按许可处理）；Godot 4.6 GL Compatibility；1280×720；Intel 30fps+；参考帧不入库；复用 GT-R01/R07/R04 既有 2D 水面方案
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261215-008/result.md
- 验证: `CREEK_WATER_SMOKE_OK checks=238 failures=0`；`CREEK_WATER_SHOTS_OK count=12`；`PERF_CREEK_WATER_OK`：8 默认模式 91.5–228.7 FPS / P95 7.18–15.60 ms / dc 88–146（Intel HD 6000, GL Compatibility, 1280×720, vsync off；综合雨 180.3 FPS；可选高档浅水 128×72 47.5 FPS，并发高时 27.7）；headless 600 帧 0 ERROR；真实 GPU autoplay 0 ERROR（frames=479, elapsed=14.51）；14.5 s MP4 3.9 MB + GIF 3.8 MB；`bash tools/verify.sh` → VERIFY_OK；水位差实测关闸 330 步 上游 +5.0 cm / 下游 −15.8 cm；双波源干涉 Δ=0.1
- 结论: 完成；Godot 4.6 GL Compatibility 原创程序化复刻 `godot-creek-water-lab/`：同一原创河床上 1–8 切换 8 种 2D 水面做法（序列帧平铺 / UV 滚动 / 多层噪声 / 曲线网格 / 流场绕流 / 综合渲染五层 / 高度场波纹+干涉 / 浅水模拟+闸门），带分层开关、6 参数、雨、点水涟漪、闸门、暂停、自动巡演、09:35 选型表、自写河道编辑（控制点改道+宽度手柄）；asset_ids=[]，tech_refs=GT-R01/GT-R04/GT-R07 + godot-water-shader TECH（思路复用，代码重写）；参考帧仅存本地 /tmp 不入库；未复制插件/视频代码或素材（插件无 license → 只学交互思路）
- 已知限制: worker 自测（未派独立 QA/美术复评）；倒影为离线镜像图；浅水省非线性平流、高分辨率 128×72 在 HD 6000 <30fps（可选档）；河道编辑无加点/删点/预设/配色；曲线网格极窄弯可能自交；系统字体回退；参考视频 360p 匿名流，小字可能个别误差
- 后续: 用户反馈“效果没有视频那么好” → T-20261215-010（独立美术复评 brief）→ T-20261215-011（视觉整改）→ T-20261215-012（复评）

## T-20261215-006 · 复刻「deepseek1214 直出绘画过程 vs GPT6.3Astra」（B 站 BV1fNUczBELn）
- 来源: 飞书消息（2026-12-15，https://b23.tv/TqRSLIh → https://www.bilibili.com/video/BV1fNUczBELn，91s，UP 雨林霖木木；简介“deep了个seek”）
- 类型: game-demo（2D 绘画过程动画 / 程序化笔触 / 视频复刻）
- 目标: 拆解视频里 deepseek1214 与 GPT6.3Astra 的“直出绘画过程”效果（画了什么/笔触顺序/节奏/风格/UI/对比形式），用 Godot 4.6 复刻原创可交互 2D「绘画过程」演示：画面逐笔/逐层绘制完成，可播放/暂停/重播/调速/阶段跳转/参数调节，双方案风格可切换对比（以视频实际形式为准）
- 交付: `godot-paint-process/` 可运行 Godot 4.6 GL Compatibility 项目；`docs/参考拆解.md`（时间码/画面拆解/笔触与阶段表；参考帧只在本地）；README 效果展示（截图 + GIF/MP4）；TECH/迭代/CREDITS/复刻来源与效果对照；headless 600 帧 0 ERROR + smoke + 真实 GPU 截图 ≥8 + 10–15s MP4/GIF + perf
- 约束: 原创画面/笔触（Godot 程序化绘制，不复制视频素材/角色/品牌/文案）；Godot 4.6 GL Compatibility；1280×720；Intel 30fps+；参考帧不入库；不引入外部 CDN/付费素材
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261215-006/result.md

## T-20261215-005 · 复刻「DeepseekV4.1Flash 1214 生成的果冻泻湖岛」（B 站 BV1DvC9zcETc）
- 来源: 飞书消息（2026-12-15，https://b23.tv/F9CDMTT → https://www.bilibili.com/video/BV1DvC9zcETc，77s，UP 豆沙Paste；简介含原提示词：“构建 Atoll Jelly —— 单个自包含 HTML，原生 WebGPU + WGSL…马尔代夫绿松石色果冻泻湖微缩场景：方块边长 5.2、海平面 1.3、白沙泻湖深约 0.3 并向蓝洞倾斜、八座珊瑚礁隆起（脑珊瑚/枝状珊瑚/海扇）、后左角沙岛（沙滩环/茅草伞/躺椅）+8 棵椰子树、木板栈桥斜穿泻湖两侧交错五间别墅+末端一间较大别墅、切面糖果色分层（沙/贝壳层/焦糖/巧克力）、按日程运行的水上飞机、果冻下珊瑚礁生物”）
- 类型: game-demo（Godot 3D 场景复刻 / 程序化微缩场景 / 果冻水体 shader）
- 目标: 用 Godot 4.6 复刻视频里的「果冻泻湖岛」3D 微缩场景：方形切割马尔代夫绿松石果冻泻湖 + 白沙底/蓝洞 + 8 座珊瑚礁（脑珊瑚/枝状/海扇）+ 后左沙岛（沙滩环/茅草伞/躺椅）+ 8 棵椰子树 + 木板栈桥（5 间悬空别墅 + 末端大别墅）+ 按日程运行的水上飞机 + 果冻下水生物 + 切面糖果色分层（沙/贝壳/焦糖/巧克力）；可交互/自动巡演/参数开关
- 交付: `godot-jelly-lagoon/` 可运行 Godot 4.6 GL Compatibility 项目；`docs/参考拆解.md`（视频时间码/提示词规格/画面观察，参考帧只存本地）；README 效果展示（截图 + GIF/MP4）；TECH/迭代/CREDITS/复刻来源与效果对照；headless 600 帧 0 ERROR + smoke + 真实 GPU 截图 ≥8 + 10–15s MP4/GIF + perf
- 约束: 原创程序化资产（不复制视频素材/贴图/模型）；Godot 4.6 GL Compatibility（默认引擎；原作为 Web GPU 单 HTML，TECH 写明引擎选择理由）；1280×720；Intel 30fps+；参考帧不入库；水/果冻用 GT-R03/GT-R17 或自写 shader；按提示词具体数字复刻（5.2/1.3/0.3/8 礁/8 椰树/5+1 别墅/四层切面）
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261215-005/result.md
- 验证: `JELLY_LAGOON_SMOKE_OK checks=179 failures=0`；`JELLY_LAGOON_SHOTS_OK count=14`；`PERF_JELLY_LAGOON_OK`：day overview UI 开 83.0 FPS / P95 19.98ms / dc 114，UI 关 76.6 FPS / P95 19.97ms / dc 14，果冻特写 67.2 FPS / P95 20.54ms，夜晚 76.1 FPS / P95 19.09ms（Intel HD 6000, GL Compatibility, 1280×720；另次采样 70.7–81.3 FPS）；headless 600 帧 0 ERROR；真实 GPU autoplay 0 ERROR（frames=461, 12.42s）；12 s MP4 8.8 MB + GIF 6.4 MB；果冻晃动 A/B Δ>4 像素 8.78%
- 结论: 完成；Godot 4.6 GL Compatibility 程序化复刻（原作为 WebGPU 单 HTML，TECH 写明引擎理由）；asset_ids=[]，tech_refs=GT-R03/GT-R17/GT-R02/GT-T01；参考帧仅存本地 /tmp 不入库；无第三方素材/代码复制
- 已知限制: worker 自测（未派独立 QA/美术复评）；珊瑚/椰树为低模程序化造型；未做水母/海鸥/竖屏画面；参考视频全片仅 640×360 + 720p 前 ~64s

## T-20261215-004 · 引入「潜行手电筒」2D SDF 软阴影视线方案（T-20261214-002 follow-up）
- 线程: T-20261214-002（2D 俯视角搜打撤 ·《残响中继站》）
- 父任务: T-20261214-002（done）；依据: 用户 2026-12-15 分享 B 站《Shader 解析 20｜潜行手电筒》并建议“2D 俯视角那个游戏可以考虑引入这一套方案”
- 来源: 飞书消息（2026-12-15，https://b23.tv/RThpEGX → https://www.bilibili.com/video/BV1EmCfztE8J，415s，UP Hankz__；简介：2D 距离场 → Ray Marching 安全圆推进单条射线 → Soft Shadows k·h/t 半影 → 俯视角潜行视野；课程代码 https://shader01.hkz404.com/lessons/stealth-soft-shadows/）
- 类型: game-demo（2D 俯视角 / 潜行视野 / SDF 软阴影 shader）
- 目标: 拆解该方案并在 `godot-extraction-raid/` 落地：基于墙体/掩体 2D SDF 的手电筒式潜行视野（ray marching 安全圆推进 + k·h/t 软阴影半影：近实远柔），与玩法结合（手电开关、敌人视线阴影遮挡/潜行侦测），参数可调、保留旧 shader A/B 与全量回归
- 交付: 更新 `godot-extraction-raid/`（SDF 距离场生成 + 手电筒软阴影 shader + 玩法集成 + 调试/参数开关 + 测试工具）；`docs/参考拆解.md`；更新 TECH/迭代记录/README 效果展示/复刻来源；扩展 smoke + 真实 GPU 截图 ≥8 + 10s MP4/GIF + perf
- 约束: 只改本项目与计划文件；算法学习自公开课程/视频，Godot shader 自行实现，不整段复制外部代码/图片；参考帧只本地不入库；Godot 4.6 GL Compatibility；1280×720；Intel 30fps+；不得破坏原 210 项 smoke 与全部玩法
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261215-004/result.md
- 验证: `EXTRACTION_SMOKE_OK checks=286 failures=0`（原 210 + 新 76）；`EXTRACTION_SHOTS_OK count=9`；`EXTRACTION_STEALTH_SHOTS_OK count=12`；`EXTRACTION_AUTOPLAY_OK`（20/20）；`EXTRACTION_STEALTH_VIDEO_FRAMES_OK frames=300`（1280×720/30fps/10s MP4 1.51MB + GIF 5.87MB）；`EXTRACTION_PERF_OK`：raid avg 51.04 FPS / P95 28.46ms / 1% low 25.93 / dc max 230（父任务 52.88 / 27.71ms，loadavg 6.57 vs 5.24）；headless 600 帧 0 ERROR；editor 导入 0 ERROR
- 结论: 完成；算法参考 BV1EmCfztE8J/shader01 课程页（参考帧仅本地不入库），Godot 4.6 GL Compatibility 1280×720，Intel HD 6000 ≥30fps；旧 dusk shader 保留可 A/B；无第三方代码/素材复制
- 已知限制: 共享主机 FPS 波动；SDF 绑定固定地图需重建；worker 自测（未派独立 QA/美术复评）

## T-20261215-003 · 复刻「gpt6.3制作的2D横版动作演示，丝滑无比」（B 站 BV1gcC2z3Ej8）
- 来源: 飞书消息（2026-12-15，https://b23.tv/bGmU0YA → https://www.bilibili.com/video/BV1gcC2z3Ej8，46s，UP 秋月白开水；简介：“gpt6.3 astra纯序列帧生成的动作”）
- 类型: game-demo（2D 横版动作 / 序列帧动画 / 手感）
- 目标: 拆解视频（动作/连招/位移/特效/镜头/节奏/帧数），用 Godot 4.6 复刻原创 2D 横版动作 vertical slice：流畅移动/奔跑、攻击连段、冲刺/闪避、跳跃、受击/击退、敌人 AI、命中反馈；动画丝滑（序列帧或程序化骨骼 + 输入缓冲/取消窗口/缓动），可交互、可录自动演示
- 交付: `godot-side-action/` 可运行 Godot 4.6 GL Compatibility 项目；`docs/参考拆解.md`（时间码/动作清单/帧数/参数/参考帧只存本地）；README 效果展示（截图 + GIF/MP4）；TECH/迭代记录/CREDITS/复刻来源与效果对照；headless 600 帧 0 ERROR + smoke + 真实 GPU 截图 ≥8 + 12–15s MP4/GIF + perf
- 约束: 视频拆解用 yt-dlp/ffmpeg 抽帧（参考帧只在本地不入库）；原创角色/场景/动画资产，不复制视频素材/角色/品牌；Godot 4.6 GL Compatibility；1280×720；Intel 30fps+；不复制任何 IP
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261215-003/result.md
- 验证: `SIDE_ACTION_SMOKE_OK checks=208 failures=0`；headless 600 帧 0 ERROR；editor 导入 0 ERROR；`SIDE_ACTION_SHOTS_OK count=14`；`SIDE_ACTION_MEDIA_OK`（14.03s/1280×720/30fps）；`SIDE_ACTION_PERF_OK autoplay_avg=54.7 p95=29.21ms idle_avg=64.8`（dc 27–43，loadavg 3.10；另有高负载 4.12 样次 45.4 FPS/29.47ms；优化前 7.7 FPS/645dc→SideBatch 批处理后达标）；自动演示 42s 击破 8/8
- 结论: 完成；原创角色「绯影」/三类敌人/三主题背景/特效/UI 全部运行时程序化矢量（无外部图片/音频/字体文件/第三方库）；复用 game-feel playbook 参数与 dream-parry 验收工具结构、astra-vfx 媒体管线；无独立 QA/美术复评（单 worker 自测）
- 已知限制: 无音频；性能受共享主机负载影响；无具象能量体形态；字体依赖系统 SystemFont

## T-20261215-001 · 复刻「用GPT6.3Astra在Godot里做特效」（B 站 BV17kyPzKETN）Godot 特效 Demo
- 来源: 飞书消息（2026-12-15，https://b23.tv/FdCoQng → https://www.bilibili.com/video/BV17kyPzKETN，64s，UP 写点bug；简介：“GPT6.3Astra太强了，用来做特效完爆之前的模型”）
- 类型: game-demo（Godot 特效复刻 / 视频拆解）
- 目标: 拆解视频里出现的游戏特效（类型/分层/参数/触发/画面表现），用 Godot 4.6 复刻同一批特效为可交互 VFX lab：每个特效可单独触发/循环播放、参数面板可调、可与参考帧对照；原创 shader/粒子/贴图（不复制视频素材）
- 交付: `godot-astra-vfx/` 可运行 Godot 4.6 GL Compatibility 项目；`docs/参考拆解.md`（时间码/特效清单/分层参数表/参考帧只存本地）；README 效果展示（截图 + GIF/MP4）；TECH/迭代记录/CREDITS/复刻来源与效果对照；headless 600 帧 0 ERROR + smoke + 真实 GPU 截图 ≥8 + GIF/MP4 + perf
- 约束: 拆解视频用 yt-dlp/ffmpeg + 字幕/OCR（参考帧只在本地不入库）；原创特效资产，不复制视频/他人素材/角色/品牌；Godot 4.6 GL Compatibility；1280×720；Intel 30fps+；特效数量与类型以视频实际出现为准，不确定处如实标注
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261215-001/result.md

## T-20261214-005 · 复刻《幻唐志》手游角色属性界面（Godot 1:1，目标相似度 ≥95%）
- 来源: 飞书消息（2026-12-14，“再实现另外一个游戏 Demo，参考一下《幻唐志》手游的一个角色角色界面角色属性界面吧。然后用 Godot 去 1:1 复刻完整的一个效果。注意要做到相似度能够达到 95% 以上的，让我感受到这个界面打开就是在玩《幻唐志》手游”）
- 类型: game-demo（Godot UI / 1:1 界面复刻）
- 相关: T-20261121-014/015/017（幻唐志背包 UI 线程；复用其测量驱动 1:1 方法、F1 对齐覆盖层思路与原创资产管线）
- 目标: 参考《幻唐志》手游角色/属性界面截图，用 Godot 4.6 做可交互 1:1 复刻：角色立绘/装备展示、角色名/等级/门派/战力、页签（属性/加点/抗性等，按参考实际）、属性数值面板、加点与联动、悬停/切换/关闭等交互；布局/比例/配色/字号/信息层级/动效对标
- 交付: `godot-character-ui/` 可运行项目（1280×720 逻辑 / 1920×1080 截图，GL Compatibility）；`docs/fidelity-1to1.md`（参考归一化坐标/色值/字号/参考 vs 实现误差表）；F1 对齐检查覆盖层；原创重绘素材；截图 ≥8 + GIF/MP4；README/TECH/迭代记录/CREDITS/`docs/复刻来源与效果对照.md`；smoke
- 约束: 参考帧只存本地（`~/Documents/private-assets/htz-char-refs/`，不入库）；**不复制**幻唐志截图/图标/Logo/UI 切图/文案，素材全部原创重绘；不用游戏名做品牌（demo 自定名）；参考来源与访问日期写清，找不到/低清如实说明；Godot 4.6 GL Compatibility；1280×720；Intel 30fps+；不改其他项目
- 指派: game-artist worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261214-005/result.md

## T-20261214-004 · 2D Roguelite 卡牌构筑 · 技能组合 + 可微调打击感调参台
- 来源: 飞书消息（2026-12-14，“再弄一个新的一个游戏 Demo，实现一个卡牌构筑技能组合的一个 2D Local-Lite 的一个游戏。然后要有很强烈的一些打击感的效果，然后打击感效果可以让我去微调各个参数，以控制这个打击感的一个用户体验”）
- 类型: game-demo（2D 卡牌构筑肉鸽 / 技能组合 / 打击感可调）
- 目标: 原创 2D 卡牌构筑 roguelite vertical slice：单角色回合制卡牌战斗，抽牌/能量/弃牌、攻击/技能/能力牌、元素/标记技能组合（如灼烧+风扩散、冰+重击碎裂）、卡牌奖励/升级构筑、3–5 场遭遇+Boss、死亡重开；每击分层强打击感（顿帧/闪白/受击反应/击退/粒子/伤害数字/震屏/推拉/音效）；提供**实时打击感调参台**滑杆微调全部参数 + 预设 + A/B + 存读
- 交付: `godot-card-roguelite/` 可运行 Godot 4.6 GL Compatibility 项目（1280×720）；打击感调参面板 + 打击训练木桩模式；README 效果展示（截图 ≥8 + GIF/MP4）；TECH/迭代记录/CREDITS/复刻来源与效果对照；headless 600 帧 0 ERROR + smoke + 真实 GPU autoplay 全流程 + perf
- 约束: 原创，不复制 Slay the Spire 等任何游戏名称/卡牌/美术/UI；2D 平滑矢量风格（非像素风）；按 `docs/game-feel-hit-impact-playbook.md` 参数范围；Godot 4.6 GL Compatibility；1280×720；Intel 30fps+；滑杆有推荐范围/安全上限；不引入外部 CDN/付费素材
- 指派: game-engineer worker（dispatcher）
- 状态: failed
- 产出: /Users/ks_128/.cc-connect/tasks/failed/T-20261214-004/result.md

## T-20261214-003 · 3D 场景 · 昼夜动态 + 春夏秋冬四季天气（鬼灭私有模型角色，本地私有）
- 来源: 飞书消息（2026-12-14，“再弄一个新的一个游戏吧。实现一个 3D 的一个场景，然后模型使用之前那个鬼灭之刃的那个，我用 Tripod 去生成的那个模型资产作为一个角色。然后实现一个白天黑夜的一个场景的一些动态效果，然后再实现一个春夏秋冬的一个四季的一个天气效果吧”）
- 类型: game-demo（Godot 3D 场景 / 昼夜 / 四季天气 / 私有角色接入）
- 目标: 新建可交互 Godot 4.6 3D 场景 vertical slice：第三人称角色（复现之前 Tripo 生成的鬼灭 P2 模型，仅本地私有）在原创自然场景中探索；昼夜循环（日出/正午/黄昏/夜晚：日月轨迹、天色/环境光/雾/星空/灯火）+ 春夏秋冬四季与天气（花开/夏雨/落叶/冬雪 + 晴/雨/雪/风切换，树/地面/水面随季节变化）
- 交付: `godot-four-seasons/` 可运行项目（原创 3D 场景、角色控制+动画、昼夜系统、四季天气系统、UI 面板、自动巡演）；README 效果展示（公开安全：原创/CC0 fallback 角色截图 + GIF/MP4）；TECH/迭代记录/CREDITS/复刻来源与效果对照；headless 600 帧 0 ERROR + smoke + 真实 GPU 自动巡演 + perf；私有角色截图/视频仅飞书私发不入库
- 约束: 鬼灭模型/参考图/渲染**仅本地私有**：放 repo 外 `~/Documents/private-assets/demon-slayer/`，不入 commit_paths、不推送；公开 repo/README 用 CC0/原创 fallback 角色；Godot 4.6 GL Compatibility（读 GT-R17：本机 GL 直射光/阴影失效用自算光照 fallback）；1280×720；Intel 30fps+；原创场景
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261214-003/result.md
- 验证: 首次导入 0 ERROR；headless 600 帧 0 ERROR/WARNING；`FOUR_SEASONS_SMOKE_OK checks=374 failures=0`；真实 GPU autoplay `FOUR_SEASONS_AUTOPLAY_DONE frames=650 steps=11 errors=0`；`FOUR_SEASONS_SHOTS_OK count=12 mode=public`；perf（Intel HD 6000/720p/vsync off/300帧/loadavg 10.07）：春正午 80.8 FPS/P95 14.91ms/dc 74，夏雨 75.0/16.85/74，秋风 62.6/22.18/76，冬夜雪 59.7/23.84/75；MP4 13.5s 1280×720 30fps，GIF 6.36s 5.5MB
- 结论: 原创山谷场景 + 昼夜（180s 连续循环 + 4 时段手动/1.2s 过渡）+ 四季（1.4s 权重过渡：春花/夏绿/秋叶/冬雪结冰）+ 天气（晴/雨丝+涟漪/雪+积雪/风摆+落叶花瓣；夏雨确定性闪电）+ 第三人称角色（走/跑/斩击/起舞）+ 中文面板 + 11 步 14s 自动巡演全部完成；复用 GT-R17（unshaded 自算光照/投影条带/顶点+接触 AO/天空/ACES/调色）与 GT-T01，`asset_ids=[kaykit-rogue]`（CC0 回退角色），其余场景/shader/UI/工具新做。**私有鬼灭模型阻塞**：Tripo 任务 `4ea49267…`/`314ee067…` 返回 `files_expired=true`（2026-12-09 删除），/tmp 已清空；未花 credits 重新生成；私有加载路径（外部 GLB→AABB 1.72m/脚底 0/yaw -90°/idle-walk-run-slash-dance）已实现并单测，仓库/截图/视频无任何该 IP 内容；私有角色版截图（≥6 张）未产出
- 已知限制: 私有角色未用真模型验证/未出图；影子为贴地条带无真实遮挡；闪电无音效；冬季球簇树无独立枝干骨架；角色自算光照不含法线贴图/透明裁切；性能受共享机负载影响（高负载运行曾现 OS 抢占尖峰，已在低负载窗口重测并通过）；未做独立 QA/美术复评；无音频/手柄/触屏/存档

## T-20261214-002 · 用 DeepSeek-V4.1-Flash-1214 生成 Godot 2D 俯视角搜打撤 Demo
- 来源: 飞书消息（2026-12-14，“来帮我用这个最新的模型去生成，就利用 Godot 去开发一个那种 2D 俯视角的一个搜打撤游戏”）
- 类型: game-demo（2D 俯视角 / 搜打撤 / 新模型实测）
- 目标: 用最新 DeepSeek-V4.1-Flash-1214（`deepseek-flash` 已自动路由）从零生成可玩的 Godot 4.6 2D 俯视角搜打撤 vertical slice：潜入→搜箱→交火→背包→撤离带出→仓库/升级→再部署；死亡丢失当局物资，仓库/升级保留；原创名称/美术/UI
- 交付: `godot-extraction-raid/` 可运行 Godot 4.6 GL Compatibility 项目（1 张原创地图、≥3 敌型、≥8 类战利品、网格背包、撤离/死亡结算、仓库 + 3 项升级、存读、HUD/小地图）；README 效果展示（截图 + GIF/MP4）；TECH/迭代记录/CREDITS/复刻来源与效果对照；headless 600 帧 0 ERROR + smoke + 真实 GPU 自动演示 + 1280×720 截图 ≥6 + 10s GIF/MP4；媒体发送
- 约束: 原创，不复制任何游戏/他人素材/品牌/UI；Godot 4.6 GL Compatibility；1280×720；Intel 30fps+；2D 俯视角平滑渲染（默认不做像素风）；复用门禁（先读 playbook/INDEX/MANIFEST/godot-fog-harbor 文档，result/TECH 写明复用/新做）；记录模型路由依据与耗时
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261214-002/result.md
- 验证: 首次导入 0 ERROR；headless 600 帧 0 ERROR/0 WARNING；`EXTRACTION_SMOKE_OK checks=210 failures=0`；`EXTRACTION_SHOTS_OK count=9`；真 GPU autoplay `EXTRACTION_AUTOPLAY_OK`（20/20，0 ERROR）；1280×720 vsync off loadavg 5.24：行动 avg 52.88 FPS / P95 27.71ms / 1% low 30.66 / dc max 217，大厅 avg 80.16 FPS；MP4 1280×720/30fps/10.0s/300 帧
- 结论: 完整可玩循环（大厅→部署→搜箱→交火→6×4 背包→3s 撤离→结算→回基地）通过；9 类战利品、3 类敌人 FSM+墙体遮挡+友军警觉传播、3 项升级、`user://` 存读；复用 `godot-fog-harbor` 的结构/验收思路（无素材/文案/美术复制），名称/世界观/地图/美术/数值/文案全新原创，`asset_ids=[]`，`tech_refs=[GT-T01]`；实际用 skills：gamedev-router、godot-gdscript、godot-gdscript-headless-testing、game-feel；模型路由 `deepseek-flash`→DeepSeek-V4.1-Flash-1214，墙钟约 24 分钟，6 轮返工（类型推断 4 处、smoke 首轮 19 失败含 3 个真实问题、截图目检 6 项、视频时间轴/GIF 体积、测试泄漏、巡逻点推演）
- 已知限制: 无音频/触控；系统 CJK 字体依赖；暮色 shader 为伪光照不投影；敌人无寻路；单张手绘地图；存档非原子写；共享主机 FPS 波动；未做独立 QA/美术复评
- 后续: T-20261215-004（引入「潜行手电筒」2D SDF 软阴影视线方案，follow-up）

## T-20261205-005 · 养成版视觉/UI 终审 + 整改 brief（T-20261205-003 follow-up）
- 线程: T-20261205-002/003（河谷养成）
- 父任务: T-20261205-003（done）；依据: T-20261205-004 场景终审（若已出）
- 类型: game-demo（游戏视觉 / UI 终审）
- 目标: 用户反馈「效果真不好」；对 `godot-valley-life` 的截图/视频做终审：相机/构图、场景明度/资产、UI 工艺/信息层级、角色/营地可读性、反馈/VFX；对比用户喜欢的河谷图/参考视频；给 P0–P2 整改 brief；明确是否换相机（电影感 3/4）与 UI 重做
- 交付: `godot-valley-life/docs/art-review/养成版视觉终审与整改brief.md` + 并排/差分图；不实现
- 约束: 参考帧本地不入库；不复制资产；给可测参数；允许推翻当前相机/UI/场景做法
- 指派: game-art-director worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261205-005/result.md
- 验证: 4.2/10，REJECT 外放；UI 玩法 41.8% / 烹饪 53.9% / 夜 59.0%；主角 57.6% 被客人面板覆盖、05 主角出画；主角 15.3–19.4%；clean 黄昏 L* 2.2/33.2/82.5、S 0.664、草 S 0.875；真实夜地面 L*0.8 / 夜河 L*89.7 / 天空 L*40.4；河面 0 盏灯；`metrics.json` 全表 + 10 张证据图
- 结论: 独立终审完成。不是“加粒子”，是相机/UI/营地/夜/反馈的画面语法问题；明确换电影感 3/4（探索 17°/服务 14°/hero 8.7°）、UI 重做（纸/木/16 px/≤18%）、营地帐篷/火塘/灯池、夜 grade/水 shader/24–30 盏河灯、上菜盘子/铜钱/客人反应；P0×5/P1×3/P2×8；MVP 8–10 人日预计 5.8–6.1，外放 +6–9 人日预计 6.8–7.1。与 T-004 衔接：场景 P0/P1 列为 P1-2 继承，不重复造。未改代码/资产；飞书发 3 张对比图
- 已知限制: 无 5 人盲测；无音频；夜/河灯会补拍来自 /tmp 副本；动画脚滑未逐帧；T-004 场景整改未落地；性能未含 P1 增量

## T-20261205-004 · 河谷场景表现终审 + 整改 brief（T-20261205-001 follow-up）
- 线程: T-20261205-001（Godot 十层光照场景）/ T-20261204-004（Three.js 原版）
- 父任务: T-20261205-001（done）
- 类型: game-demo（场景美术终审）
- 目标: 用户反馈「效果真不好」；对 Godot/Three.js 河谷场景做独立终审 vs 参考视频，诊断平/灰/空/廉价的原因（构图/剪影/材质/植被/水面/天空/光照/后处理/密度），给 P0–P2 可测整改 brief；明确以 Godot 版为整改目标
- 交付: `godot-lighting-layers/docs/art-review/场景终审与整改brief.md` + 并排/差分图；不实现
- 约束: 参考帧本地不入库；不复制参考资产；按图像/参考给参数；允许推翻现有场景做法
- 指派: game-art-director worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261205-004/result.md
- 交付物: `godot-lighting-layers/docs/art-review/场景终审与整改brief.md`（4.53/10，REJECT 外放）、`measure_scene.py`、`metrics.json`、`img/` 6 张证据图；飞书 3 张对比图（含参考帧，仅内部评审，不入库）
- 验证: Godot 07_clean_stones L* p5/p50/p95 **0.0/38.1/89.0**，L*<10 **22.4%**，S 中位 **0.513**、S>0.55 **45.4%**；参考 01:14 **10.4/43.6/79.9**、3.1%、0.244/10.8%；太阳层水面 ΔL* **+0.24**、右岸沙地 +21.2；角色外套 vs 沙地 ΔL* **−8.4**；桥面 L* **86.9** vs 参考 16.1；UI 覆盖 **36.9%**、角色 100% 在左面板下；远/近边缘能量比 **2.67** vs 参考 1.0；逐层仍 10/10、性能/ smoke 未改
- 结论: 独立美术终审完成；不是层不够，是值域/彩度、太阳影、构图/UI、瀑布背景墙把十层信号淹没。给 **P0×3 / P1×3 / P2×2** 五段式 brief（问题→参考参数/时间码→根因→改法→可测验收），MVP 3.5–5 人日预计 6.3–6.6，P1 后 7.5–7.8；明确 Godot 为整改目标、Three.js 仅对照。新增根因：水 shader 无太阳漫反射、瀑布固定亮色、影贴片近黑、UI 盖主角、桥面过亮、近实远虚反向。未改代码/资产；参考帧只在本地
- 已知限制: 无 5 人盲测；参考精确参数不可得；P1 后性能未测；下游 `godot-valley-life` 需回归

## T-20261205-002 · 养成玩法设计：河谷旅人营地（场景图 + 原创养成）
- 来源: 飞书消息（2026-12-05，用户贴同款低模河谷场景图，要求复刻场景表现 + 养成玩法；`base.apk` 因飞书大小限制未收到，原养成循环未拿到）
- 类型: game-demo（养成玩法设计 / 垂直切片 brief）
- 目标: 基于已复刻的低模河谷场景，设计一个原创养成循环：采集/钓鱼/烹饪/招待/升级/解锁，3–5 分钟单局、7 天/季节节奏、资源产出/消耗、成长曲线、阶段目标、场景/交互/UI；给 2–3 个方案评分并选 1 个；明确「原 APK 养成循环未收到，本设计为原创，后续可对齐」
- 交付: `godot-valley-life/docs/养成玩法brief.md`（结论先行/循环图/数值表/MVP/验收）+ 截图；不写代码
- 约束: 原创，不复制原游戏美术/品牌/UI；场景复用 Godot 十层光照版；30fps 目标；成本从简
- 指派: game-designer worker（dispatcher）
- 状态: done

## T-20261205-003 · 河谷养成 vertical slice（T-20261205-002 依赖）
- 线程: T-20261205-002（河谷养成）
- 父任务: T-20261205-002；依据: 其 brief + `godot-lighting-layers` 场景（T-20261205-001 done）
- 类型: game-demo（Godot 3D 养成实现）
- 目标: 在 Godot 十层光照场景基础上做可玩养成 vertical slice：玩家移动/交互、采集/钓鱼/烹饪/招待/升级/解锁，资源/成长/日循环，3–5 分钟一局；复用场景/光照/资产；原创
- 交付: `godot-valley-life/` 可玩 demo；截图/GIF/MP4；README/TECH/迭代/CREDITS；smoke + 30fps+
- 验收: brief MVP 全绿；核心循环可完成；数值/节奏按 brief；0 ERROR；30fps+
- 约束: 原创；不复制 APK/参考素材/品牌；Godot 4.6 GL Compatibility；1280×720
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261205-003/result.md
- 验证: headless 600 → 0 SCRIPT/SHADER/ERROR；smoke **161 checks / 0 failures**（`VALLEY_LIFE_SMOKE_OK`）；balance **2/2 路线**过河灯会（`BALANCE_SIM_OK`，113/145 钱、口碑 38）；真实 GPU autoplay 完成 Day 1（6 采集→2 菜→挂灯→2 客→收入 21/口碑 4→Day 2）0 ERROR；10 张截图；MP4 10 s/1.4 MB、GIF 10 s/4.2 MB；perf 高 **101.0 FPS / P95 15.27 ms / 131 dc / 50,786 tris**，中 96.1/16.82、低 85.8/21.36（Intel HD 6000 / SubViewport 1280×720）
- 结论: 完成。复用 T-20261205-001 河谷/十层光照（GT-R16/GT-R17）与 GT-T01 交付流程；新做 DaySim/数值/玩家/相机/交互/营地/3 灯位/6 采集点/客人换色/中文 UI/四时段/验收工具；`asset_ids=[]`。原 APK 未收到，玩法为原创，非 1:1；季节/雨雪/R6/L3/存档/音频/手柄未做；资源数字 16 px；未做独立 QA/美术复评/5 人 playtest

## T-20261205-001 · 十层光照 Godot 版（T-20261204-004 follow-up）
- 线程: T-20261204-004（十层光照 Three.js 版）
- 父任务: T-20261204-004（done）；依据: 同参考 B 站 BV1wKkCz7EGF 与 Three.js 版参数
- 类型: game-demo（Godot 3D 光照 / 后处理移植）
- 目标: 把 Three.js 十层光照 demo 移植到 Godot 4.6 GL Compatibility：原创低模河谷/小人/踏脚石/桥/提灯，十层 toggle（太阳影、天光、冷暖、AO、tonemap、雾、rim、glow、动画、调色+暗角）、三机位、参数/质量档、逐层对照
- 交付: `godot-lighting-layers/`；`docs/参考拆解.md`（Three.js→Godot 映射 + GL 限制/fallback）；README/TECH/迭代/CREDITS；逐层/全关/全开截图 + 10s GIF/MP4；smoke + 真实 GPU 30fps+
- 约束: 原创资产；不复制参考/Three.js 版素材；Godot 4.6 GL Compatibility；1280×720；glow/AO/fog 在 GL 的不可用项必须写 fallback
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261205-001/result.md
- 验证: headless 600 / autoplay 900 → 0 SCRIPT/SHADER ERROR；smoke **189 checks / 0 failures**（`LIGHTING_LAYERS_SMOKE_OK`）；24 张截图；逐层 **10/10** 可测（最小 rim 1.60/1.90%）；全开 vs 全关 **43.25 mean / 89.89% changed>4**；motion on 3.62/8.97% vs off 0/0；真实 GPU **高 112.8 FPS / P95 14.31ms**，中 114.7/15.57，低 107.3/16.30；122 dc / 40,270 tris；MP4 10 s/5.3 MB、GIF 10 s/6.1 MB
- 结论: 完成。GL 直射光/SSAO 本机不可用，已用 unshaded 自算光照 + 贴合地形投影影条带 + 顶点/接触 AO + Environment glow/ACES/屏幕纹理后处理；规范 DirectionalLight3D/OmniLight3D 参数保留并记录。复用 GT-R16/GT-T01 与 godot-marble-race/godot-fairway-nine 的 GL/验收模式；新做原创河谷/小旅人/吊灯、十层控制器、中文 UI、24 张截图/差异/perf/媒体工具与 **GT-R17**；`asset_ids=[]`
- 已知限制: 影子是投影条带（无真实遮挡）；AO 非 SSAO；低质量档 FPS 受共享机采样噪声影响；未做独立美术复评；截图 FPS 不是性能结论
- 后续: T-20261205-004 场景美术终审（4.53/10，REJECT 外放；P0×3/P1×3/P2×2；Godot 为整改目标）

## T-20261204-006 · 复刻「静态像素图自然动起来｜PixelBreath」（B 站 BV1Z51CzDEo1）
- 来源: 飞书消息（2026-12-04，https://b23.tv/3W30cKe → https://www.bilibili.com/video/BV1Z51CzDEo1，79.2s，UP FGtiancai；开源 PixelBreath，Apache-2.0，github.com/FGTCA/PixelBreath）
- 类型: game-demo（Web 交互 / 像素动画物理）
- 目标: 复刻 PixelBreath 的核心动画物理：单图拆件、弹簧跟随（身体先动、头发/尾巴慢半拍）、多节弹簧链、尾巴伪 3D（左右摆+前后椭圆、近大远小、自动切前后层）、摆姿/挥刀惯性；做可交互单页 demo（原创像素素材），参数可调
- 交付: `web-pixel-breath/` 单页 Web（本地，无 CDN）；`docs/参考拆解.md`（时间码/物理参数/与开源实现对照）；README/TECH/迭代/CREDITS（若复用 Apache-2.0 代码需署名/保留许可）；截图 ≥6 + GIF/MP4；Playwright 0 error；60fps
- 约束: 原创像素素材（不复制视频中的角色/精灵）；复用开源代码必须遵守 Apache-2.0；Web 例外（参考是浏览器工具）；1280×720
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261204-006/result.md
- 复用: `GT-T01`（交付/QA 流程）、`GT-R15`（本次新增）、`threejs-face-illusions/TECH.md`（单页 Playwright 验收模式）；`asset_ids` 无；PixelBreath Apache-2.0 仅机制研究，未复制代码/示例角色/UI/媒体

## T-20261204-005 · 复刻「Switch Sports 高尔夫 9 洞」（B 站 BV1Yu411E7zW）
- 来源: 飞书消息（2026-12-04，https://b23.tv/tGoSB8r → https://www.bilibili.com/video/BV1Yu411E7zW，693.8s，UP leighlei13；Switch Sports 高尔夫经典 9 洞世界纪录 -21）
- 类型: game-demo（3D 高尔夫 / 体育）
- 目标: 复刻核心高尔夫体验：瞄准、蓄力/精准度、球杆选择、风、地形（球道/长草/沙坑/果岭）、坡度/推杆、进洞、9 洞计分、OB/水障碍；原创低模球场/球手，不复刻任天堂球场/角色/UI/品牌
- 交付: `godot-fairway-nine/` 可玩项目（9 洞 + 计分卡）；`docs/参考拆解.md`；README/TECH/迭代/CREDITS；截图 ≥6 + GIF/MP4；smoke + 30fps+
- 约束: 原创名称/资产/球场/UI；不复制 Nintendo Switch Sports 的角色/球场/UI/品牌/音频；Godot 4.6 GL Compatibility；1280×720；Intel 30fps+
- 复用: `godot-marble-race`（RigidBody3D/相机/物理）、`game-assets` KayKit（CC0 球手）或程序化；result 记录复用/新做
- 指派: game-engineer worker（dispatcher）
- 状态: failed

## T-20261204-004 · 复刻「AI做游戏 3D画面怎么做出高级感」十层光照（B 站 BV1wKkCz7EGF）
- 来源: 飞书消息（2026-12-04，https://b23.tv/7SEemxO → https://www.bilibili.com/video/BV1wKkCz7EGF，90s，UP 做游戏的花生；简介：00:00–01:20 十层光照/画面提升）
- 类型: game-demo（Three.js / 低多边形光照 / 渲染分层）
- 目标: 原创低模河谷 + 小人/踏脚石/桥/提灯，复刻十层：太阳+影子、天光、冷暖分离、环境光遮蔽、色调映射、雾、轮廓光、辉光、动画、调色+暗角；每层可开关、全关/全开对比、三处机位（踏脚石/桥脚/提灯特写）
- 交付: `threejs-lighting-layers/` 单页 Web（本地 three.module.js，无 CDN）；`docs/参考拆解.md`（时间码/参数/层表）；README/TECH/迭代/CREDITS；逐层截图 ≥10 + 全关/全开 + GIF/MP4；Playwright 0 console/page error；30fps+
- 约束: 原创场景/角色/UI；不复制作者素材/角色/品牌；参考为 Three.js 单页演示，Three.js 属明确例外（TECH 写理由）；1280×720；Intel 30fps+
- 指派: game-engineer worker（dispatcher）
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261204-004/result.md
- 验证: Playwright headful / Intel HD 6000 / 1280×720 **ALL PASS**；高质量 **60.0 FPS / P95 18.5ms**（perf loadavg 7.25/13.90/15.68）；低质量 59.7/18.7（7 pass）；52 dc / 34,070 tris / 9 pass；console/pageerror/外部请求 0；逐层 10/10 可测；motion on 19.90% vs off 0.00%；全开 vs 全关 mean 25.09 / changed 87.44%
- 结论: 完成。复用 GT-S03/GT-R14/GT-T01（r180 本地 vendor、真实 GPU 验收、媒体/交付流程）与 threejs 项目 Playwright 模式；新做原创低模河谷/小旅人/十层控制器/自写 HDR 后处理/中文 UI/逐层差异验收；参考帧仅 `/tmp`；无 addons/CDN/第三方运行时
- 状态: done
- 后续: T-20261205-001（Godot 4.6 GL Compatibility 版，done；`godot-lighting-layers/`、GT-R17）

## T-20261204-003 · 复刻「独立游戏 | 水和倒影」（B 站 BV13z1izHEAb，UP 零号su）
- 来源: 飞书消息（2026-12-04，https://b23.tv/X9aXlTI → https://www.bilibili.com/video/BV13z1izHEAb，85s，UP 零号su；简介：一块平涂的蓝色怎么变成水；水面三层，倒影四步）
- 类型: game-demo（2D 像素水 / 倒影 / 渲染）
- 目标: 拆解视频的「水面三层 + 倒影四步」，在 Godot 4.6 复刻可交互 2D 像素水面 demo：基础水色/渐变、法线/波纹、高光/泡沫三层；倒影四步（镜像/扰动/遮罩/淡出）可逐步开关对比；鱼/落叶/雨滴/角色扰动、相机移动、可选昼夜
- 交付: `godot-water-reflection-lab/` 可玩 demo；`docs/参考拆解.md`（三层/四步拆解+时间码）；README/TECH/迭代/CREDITS；截图 ≥6（正常+逐层/逐步调试）+ GIF/MP4；smoke + 30fps+
- 复用: GT-R01/R04/R06/R07 与 `godot-pixel-ocean`/`godot-pixel-normal-water`/`godot-rain-puddles`/`godot-water-shader` 代码；result/TECH 记录复用/新做
- 约束: 原创像素素材；不复制作者游戏/场景/UI/品牌；Godot 4.6 GL Compatibility；1280×720；Intel 30fps+
- 指派: game-engineer worker（dispatcher）
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261204-003/result.md
- 验证: headless `--quit-after 600` rc=0/0 ERROR；smoke `WATER_REFLECTION_SMOKE_OK checks=195 failures=0`；真实 GPU autoplay 600 帧 0 SCRIPT/SHADER/ERROR；probe 1280×720 vsync off **170.6 FPS / P95 8.99ms / dc 110**（雨 133.1 / 关倒影 168.8 / 隐藏 UI 187.0），RT 320×180；截图 15；MP4 10.0s / GIF 5.9MB
- 结论: 完成。复用 GT-R01/R04/R06/R07/T01（倒角距离/sRGB、动态雨丝/涟漪池、半分辨率 RT/相机同步、脚底轴镜像/像素吸附、交付流程）；新做逐物件脚底轴镜像 RT、160×90 扰动场驱动倒影 UV、26×13（可调回 22×11）网格波、程序化原创场景与三层/四步统一调试；参考帧仅 /tmp 未入库；0 粒子节点；无第三方运行时
- 状态: done

## T-20261204-002 · 复刻像素鱼 retry（T-20261203-008 续跑）
- 线程: T-20261203-008（像素鱼 Unity2D 流体 + 脊柱波）
- 父任务: T-20261203-008（failed：连接中断）
- 类型: game-demo（2D 流体 / 脊柱波 / 像素鱼）
- 目标: 复用 residual（`godot-pixel-fish-fluid/` 的 project.godot/main.tscn/fluid_sim.gd）续跑；完成流体/脊柱波/鱼群/交互/参数/验收/媒体
- 交付/验收: 同 T-20261203-008（可玩 demo + 原理拆解 + README/TECH/迭代/CREDITS + 截图/GIF/MP4 + smoke + 30fps）
- 约束: 先盘点 residual、不重写可用部分；原创像素素材；不复制源码/素材；Godot 4.6 GL Compatibility；1280×720
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261204-002/result.md
- 备注: 共享构建机负载 4–14 波动；负载样本 `docs/perf_pixel_fish_12_load7.json`、`docs/perf_pixel_fish_20_load8.json` 不作为放行依据

## T-20261203-007 · 雾气重构 M 档 · 工程 retry（T-20261203-005 续跑）
- 线程: T-20261201-012（Unity 贴地交互雾）
- 父任务: T-20261203-005（failed：402 余额不足）
- 类型: game-demo（Shader/整合/出片重试）
- 目标: 复用 T-005 已落盘改动（scripts/shaders、`docs/rework-M/engineer/` 证据、capture 工具），先盘点残留再续跑 M：tone 回调、雾形软雾团、光照/光柱、尾流可读性、3/4/近景相机、10s 成片、全量测量
- 交付/验收: 同 T-20261203-005（`docs/rework-M/` + 10s MP4/GIF + 对比 + 媒体；brief M 目标；30fps+；0 ERROR）
- 约束: 不重做 artist 场景；不改玩法；参考帧不入库；Godot 4.6 GL Compatibility；若再次 402 立即写明余额阻塞
- 指派: game-engineer worker（dispatcher）
- 状态: done

## T-20261203-008 · 复刻「像素鱼 Unity2D 流体 + 脊柱波」（B 站 BV1gTkkzoEE7）
- 来源: 飞书消息（2026-12-03，https://b23.tv/zpInC2z → https://www.bilibili.com/video/BV1gTkkzoEE7）
- 类型: game-demo（2D 流体 / 脊柱波 / 像素鱼）
- 目标: 拆解 Unity2D 流体与脊柱波源码，在 Godot 4.6 2D 复刻可交互像素鱼群：身体脊柱波动、流体速度场/涡旋/阻力、鼠标扰动、鱼群转向/避障、参数台；只复刻抽象技术，不复制源码/素材
- 交付: `godot-pixel-fish-fluid/` 可玩 demo；`docs/原理拆解.md`（Unity→Godot 映射）；README/TECH/迭代/CREDITS；截图 ≥6 + GIF/MP4；smoke + GPU 30fps+
- 约束: 原创像素素材；不复制源码/素材；Godot 4.6 GL Compatibility；1280×720
- 指派: game-engineer worker（dispatcher）
- 状态: failed
- 失败原因: API Error: Connection closed mid-response（2026-12-03 23:06；已有 residual：project.godot/main.tscn/fluid_sim.gd）
- 重试: T-20261204-002（复用 residual 续跑；2026-12-04 done，smoke 40/40、9 截图、10s MP4/GIF、12 鱼 68.0 FPS / P95 24.58ms）

## T-20261203-009 · 复刻「单 HTML Three.js 像素沙盘塔防」（B 站 BV1h3yBzsEH6，Cinderwatch）
- 来源: 飞书消息（2026-12-03，https://b23.tv/n775q0O → https://www.bilibili.com/video/BV1h3yBzsEH6）
- 线程: T-20261126-022（Cinderwatch 单文件塔防）
- 父任务: T-20261126-022（done）
- 类型: game-demo（Three.js / 程序化像素沙盘 / 3D 塔防）
- 目标: 按新拆解复刻 Three.js 程序化像素沙盘 + 塔防：单页 Web、程序化沙盘几何与像素化、塔防核心/AI 指挥官、鼠标交互/相机；复用 `web-html-tower-defense` 玩法/AI 概念与 `godot-emberhold-3d` 经验，不覆盖旧版
- 交付: `threejs-cinderwatch-sandbox/` 单页 Web（本地 three.module.js）；README/TECH/迭代/CREDITS；Playwright 0 error；截图 ≥6 + GIF/MP4；30fps+
- 约束: Three.js 例外（参考/交付为单页 Web，TECH 写理由）；原创代码/素材；Cinderwatch MIT 仅参考，复用须署名；不复制其素材/品牌；1280×720
- 指派: game-engineer worker（dispatcher）
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261203-009/result.md
- 验证: `SMOKE OK checks=37`；Playwright 47 项全通过、0 console/pageerror、0 外部请求；AI 无人值守三图胜利（8/20/20 生命）；Intel HD 6000 headful 干净样本 rAF 153.2 FPS/P95 14.2ms（loadavg≈12.5），最终高负载 best-of-5 rAF 83.4 FPS、提交 5.75/20.2ms（loadavg 19–24，均 ≥30）；88 dc / 39,108 tris @640×360；截图 9 张 + 10s MP4/GIF（MP4 9.76MB / GIF 5.15MB）
- 结论: 完成 Three.js 程序化像素沙盘版；复用父任务塔防/AI 概念与 `godot-emberhold-3d` 经验；未复用 Cinderwatch 代码/素材/名称；未改旧 HTML/Godot 项目；参考拆解/TECH/迭代/对照/CREDITS 已落盘
- 状态: done

## T-20261203-004 · 雾气重构 M 档 · 美术场景/遮挡/接触影（T-20261203-002 follow-up）
- 线程: T-20261201-012（Unity 贴地交互雾）
- 父任务: T-20261203-002（done）；依据: T-20261202-006 brief M 档 P1-1/P1-2
- 类型: game-demo（美术场景 / 遮挡 / 材质）
- 目标: 补道路/树/墙/围栏/仓库/道具/灯光等场景与遮挡，让雾有东西可绕、可遮；材质分区、接触影、假光；保持车+机器人+玩法与性能
- 交付: 项目场景/材质更新；before/after 同机位截图 + 25% 缩略图；`docs/rework-M/art/`；媒体
- 验收: 场景密度/遮挡/材质可辨；雾有几何参照；25% 缩略图有纵深；720p Intel 30fps+；不改玩法
- 约束: 只动世界/地面/物体材质与道具；不改雾 shader/相机/雾参数/玩法；原创；参考帧不入库
- 指派: game-artist worker（dispatcher）
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261203-004/result.md
- 结论: 服务道路/货架/集装箱/树列/围栏/灯柱/火盆/杂物落地；**dc 133→97、prims 4.1k→12.7k、遮挡/参照物 57、接触影 64**；场景-only 3/4 25% 对比 **9.20→10.77**、σ8 7.28→8.40；合成后 8.63→8.95（剩余压缩交 T-005 雾 tone/覆盖）；smoke 298 通过；未改玩法/雾参数/相机
- 状态: done

## T-20261203-005 · 雾气重构 M 档 · 工程/整合/出片（T-20261203-004 依赖）
- 线程: T-20261201-012（Unity 贴地交互雾）
- 父任务: T-20261203-002（done）；依据: T-20261202-006 brief M 档；依赖: T-20261203-004
- 类型: game-demo（Shader/光照/尾流/相机/整合）
- 目标: 在 M 档场景上：tone 回调 1.25–1.35、雾形改局部软雾团/薄厚渐变/中尺度/受光、光照/光柱、尾流可读性、3/4/近景相机、10s 成片；全量测量与 QA
- 交付: `docs/rework-M/` 量化 + 10s MP4/GIF + 截图 + 同机位 vs 参考对比（参考帧不入库）；README/TECH/迭代；媒体
- 验收: brief M P0/P1 目标（p5–p95 ≥22、带通 4–6%、主波长 150–220px@640、尾流 −5…−8、25% 对比 ≥10）；30fps+；smoke/verify/probes；0 ERROR
- 约束: 在 artist 场景上整合；不改玩法；原创；参考帧不入库；Godot 4.6 GL Compatibility
- 指派: game-engineer worker（dispatcher）
- 状态: failed
- 失败原因: API Error 402 Insufficient Balance（2026-12-03 16:32；改动/证据已落盘）
- 重试: T-20261203-007（复用残留，续跑 M）

## T-20261203-006 · M 档独立美术复评（T-20261203-005 依赖）
- 线程: T-20261201-012（Unity 贴地交互雾）
- 父任务: T-20261203-005；依据: T-20261202-006 brief
- 类型: game-demo（独立美术复评）
- 目标: 对 M 档成片/截图独立复评 vs 参考与 brief，给 PASS/REJECT、加权分、剩余 P0/P1；不改代码/资产
- 交付: `godot-interactive-ground-fog/docs/rework-M/review.md` + 并排/差分图；媒体
- 约束: 参考帧仅本地不入库；按 brief 参数判定；不安慰式结论
- 指派: game-art-director worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261203-006/result.md
- 结论: **5.3/10，REJECT（对外展示）；内部可玩 demo 保留**。M 自验 15/17；AD 复核：尾流 −5.14 是中位数差（同 ROI 均值 −1.84、仅 15.4% 像素 <−5、25% 不可辨）、雾 40–52% 像素 >L*69（参考 1.7–3.8%）、接触影黑核 L*≈10。P0 尾流/雾亮度包络/接触影；P1 雾面/光照/构图/漂移/性能。详见 review.md。
- 后续: M 整改（P0×3 + P1×5，engineer+artist+QA）待主 Agent 另立 follow-up；复评 ≥7.0 且硬门槛全绿才外放。

## T-20261203-001 · 雾气重构 S 档 · 美术底座（调色/材质/接触影）（T-007 retry）
- 线程: T-20261201-012（Unity 贴地交互雾）
- 父任务: T-20261202-007（failed：API 断连；无残留）
- 类型: game-demo（美术底座 / 明度结构）
- 目标: 按 T-20261202-006 brief 的 S 档实现 P0-1/P1-1/P1-2 美术部分：地面沥青/草地/混凝土/线、货箱/围栏/树、接触影、假光/ambient；建立「暗地 + 亮雾 + 中间调物体」的明度结构；不改雾 shader/相机/雾参数
- 交付: 材质/颜色更新；before/after 俯视/3/4 截图 + 25% 缩略图；`docs/rework-S/art/` 证据；媒体
- 验收: brief 色板/接触影/假光参数落地；地面 p5–p95/对比提升；25% 缩略图雾/地可辨；不改玩法
- 约束: 只动美术材质/颜色/接触影/道具颜色；文件所有权（世界/地面/物体材质）；不改 fog_sim/fog shader/camera/main 雾参数；原创
- 指派: game-artist worker（dispatcher）
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261203-001/result.md
- 结论: 美术底座落地——场景地面 **p50 48.7→37.9 L\***、3/4 地面 **p5–p95 19.5→22.3**、σ8 **3.45→4.67**、25% 缩略图 **1.41→1.93**（S 雾预览 3.46）；雾-地调色板 Δ **36.4–41.2 L\***（≥25）；接触影烘焙 AO α0.40 实测 **−4.85 L\***（与 brief −8…−15 的 α 冲突已记录，待美术总监裁决）；中 **47.3 FPS/P95 28.8ms**、高 **46.8/31.0**；smoke 289 checks/8 shaders、600 帧 0 ERROR。成片 S 门槛（p5–p95/σ8/25%/尾流/带通）仍需 T-20261203-002 的雾参数+覆盖 mask。
- 交接: T-20261203-002（engineer：density/extinction 0.60、雾色、sun、覆盖 mask、相机、出片）；车底接触影 pre-existing bug（`player_vehicle.gd`/`fog_bot.gd` 对 PlaneMesh 多转 −90°）交 engineer 修；README/TECH 本轮故意不改，避免与 engineer 冲突。
- 状态: done

## T-20261203-002 · 雾气重构 S 档 · 工程/明度证明（T-007 retry）
- 线程: T-20261201-012（Unity 贴地交互雾）
- 父任务: T-20261202-007（failed）；依据: T-20261202-006 brief；依赖: T-20261203-001
- 类型: game-demo（Shader/参数/相机/验证）
- 目标: 在美术底座上实现 S 档工程部分：density/extinction 0.60、雾色、sun_strength/phase、覆盖 mask、vol_mod 尺度/速度、俯视相机、展示剪辑；出俯视静止 / 5 m/s 尾流 / 5s 片段；验证明度/对比/扰动/尾流指标
- 交付: 项目更新；`docs/rework-S/` 量化 + 5s MP4/GIF + 截图；smoke/verify/性能
- 验收: p5–p95 ≥18、局部对比 ≥5、带通 std ≥3%、25% 对比 ≥8、尾流 ΔL* ≤−4；720p Intel 30fps+ / P95 ≤33.3ms；0 ERROR
- 约束: 在 artist 底座上做；不改玩法；原创；参考帧不入库；Godot 4.6 GL Compatibility
- 指派: game-engineer worker（dispatcher）
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261203-002/result.md
- 结论: S 档 7/7 门禁通过——俯视地面 p5–p95 **52.2 L\***、σ8 **5.53**、25% 缩略图 **8.18**、静止 10s 带通 **4.66%**、5 m/s 尾流 **−21.2**、±5 集中 **14.3%**；T-map 0.37/0.67/0.95；中 **44.9 FPS/P95 30.44ms**、高 **43.4/32.64ms**（672×378/22 步）；smoke 298 checks/8 shaders；headless/GPU 600 帧 0 ERROR；probe perturb/layers/physics/interaction 全 OK；`GROUND_FOG_VERIFY_OK`。S 是方向证明：1.65× levels 把清水区压到 26 L\*、尾流 −21（M 目标 35–45 / −5…−8）
- 交接: M 首项 tone 回调（≈1.25–1.35 / shoulder）+ 降细 octave + 收尾流 + T 覆盖直方图；3/4 机位 16–18m/10–12m/48–52°；补 3/4/近景与场景对比；探针口径更新见 TECH §9.18–22
- 状态: done
- 后续: M 档（2026-12-03 用户确认）：T-20261203-004 美术场景/遮挡 → T-20261203-005 工程/整合/出片 → T-20261203-006 独立美术复评

## T-20261202-006 · 扰动版视觉终审 + 重构 brief（T-20261202-003 follow-up）
- 线程: T-20261201-012（Unity 贴地交互雾）
- 父任务: T-20261202-003（done）
- 类型: game-demo（VFX 视觉终审 / 重构方向）
- 目标: 用户多次反馈效果不好；对扰动版成片（10s MP4/截图）做独立终审，逐帧对比参考视频：基础雾的密度/对比/结构/光照、扰动可见性（运动与静帧）、尾流/层次/物理感、构图；判断高调乳白雾是否根本压制了扰动（T-003：亮度方差 1–2% vs 参考 4–9%），给「继续微调」或「换基础观感/技术路线」的明确建议与 P0–P2 重构 brief
- 交付: `godot-interactive-ground-fog/docs/art-review/扰动版终审与重构brief.md` + 并排/差分图；不实现
- 约束: 参考帧仅本地不入库；不复制参考资产；必须给可测参数与验收；允许推翻此前「保留高调观感」的约束（以用户效果优先）
- 指派: game-art-director worker（dispatcher）
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261202-006/result.md
- 结论: **3.1/10，REJECT（对外展示）**；根因=明度预算（p5–p95 7–9 L* vs 参考 27–35）/雾全域覆盖/扰动尺度只有参考一半/光照平/成片 25% 是调试视图；推荐路线 **A（保留 2.5D，重做基础观感）+ C 前置（场景/光照/相机）**，推翻 T-015 高调乳白约束；B 本轮不做
- 状态: done

## T-20261202-007 · 雾气视觉重构（T-20261202-003 follow-up）
- 线程: T-20261201-012
- 父任务: T-20261202-003（done）；依据: `godot-interactive-ground-fog/docs/art-review/扰动版终审与重构brief.md`（T-006：3.1/10 REJECT；推荐 A + C 前置）；依赖: T-20261202-006
- 类型: game-demo（VFX/渲染重构）
- 目标: 按终审 brief 重构雾气观感与交互表现：优先让扰动/尾流/层次在成片里可见、自然、有物理感；必要时调整基础雾密度/对比/光照/场景/相机，不再以「保留 T-015 高调乳白」为硬约束；保留车+机器人+参数台
- 交付: 更新项目；before/after 截图 + 10s GIF/MP4；量化证据；smoke/verify/性能
- 验收: brief P0 逐项；成片亮度方差/结构/尾流可见性达到 brief 目标；30fps+；0 ERROR
- MVP: 先 S（2–3 天）证明明度结构（p5–p95 ≥18、25% 缩略图对比 ≥8、尾流 ΔL* ≤−4、带通 std ≥3%），再做 M（4–6 天，P0/P1 全绿；p5–p95 ≥22、带通 4–6%、主波长 150–220px@640、尾流 −5…−8、25% 对比 ≥10）
- 约束: 原创；参考帧不入库；Godot 4.6 GL Compatibility；1280×720
- 指派: game-engineer worker（dispatcher）
- 状态: failed
- 失败原因: API Error: Connection closed mid-response（2026-12-02 22:56；已核对无残留改动）
- 重试: T-20261203-001 美术底座 S 档（artist）+ T-20261203-002 工程/明度证明 S 档（engineer，依赖前者）；先做 brief 的 S 档，再决定是否进入 M

## T-20261202-003 · 随机扰动效果 + 参考多帧分析（T-20261202-002 follow-up）
- 线程: T-20261201-012（Unity 贴地交互雾）
- 父任务: T-20261202-002（done）
- 类型: game-demo（VFX / 流体随机扰动）
- 目标: 用户要求追加随机扰动；先对参考视频（及我们旧版）多帧逐帧分析雾的时空随机性（空间谱/时间谱/光流/方差/相关时间/阵风），再在已完成动量+涡街+分层基础上加入非重复随机扰动（curl 噪声、随机阵风、涡团注入、逐层相位/幅度、密度微闪），保持层次/驱散/恢复不回归
- 交付: 更新 `godot-interactive-ground-fog/`；`docs/random-perturbation/参考多帧分析.md` + 扰动规范；before/after 截图 + 10s 视频；`GROUND_FOG_PERTURB_PROBE_OK`；性能
- 验收: 参考多帧量化表；我们的扰动时序方差/光流高于阈值且无可见循环；三速/分层/区带指标不回归；720p Intel 30fps+ / P95 ≤33.3ms；smoke/verify；0 ERROR
- 约束: 不改玩法；参考帧不入库；原创；Godot 4.6 GL Compatibility；1280×720
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261202-003/result.md
- 关键数据: 参考草地 15fps 带通 std 4.1–9.4%、相关 0.27–1.0s、局部 AC ≤0.25、空间 120–180px@1280；旧版静止 10s 0.26%；新版静止 10s 1.16/1.58%（关 0.165/0.173%，7.0–9.1×）、0.5s 两帧差 0.00409→0.00721；扰动探针 pixel_std 0.0581/0.0316、diff 0.0155/0.0094、ac_local 0.00、flow 0.052 m/s、尾流高频比 2.33、保留 0.404/0.198；T-002 回归（0.5s 均值）0.431/0.321/0.243/0.198、三层 0.537/0.328/0.134、区带 0.243/1.254/0.467/0.958/1.000；smoke 285 checks/7 shaders；中 42.2/38.9 FPS · P95 32.86/32.47ms、高 40.7/39.7 · 32.30/33.17ms（688×387/24 步）；媒体 MP4 1.1MB / GIF 4.3MB；截图 before 11 / after 13
- 关键发现: 高调乳白雾会把密度扰动压缩成 1–2% 亮度方差（参考深色场景 4–9%）；体积级大尺度密度调制是性价比最高的一层；随机涡团用负半径标记只留 15% 直接密度响应，避免抬出 T-002 保留率；时变环境下单帧比值不可靠，改 0.5s 8 次均值
- 未达成: 成片亮度方差低于参考；2 m/s 尾流 11→2m（5/8 m/s 32/52m 不变）；高档 RT/步数下调至 688×387/24
- 后续: T-20261202-006 扰动版视觉终审 + 重构 brief + T-20261202-007 雾气视觉重构（2026-12-02 用户反馈「效果也不太好」；T-003 数据表明高调乳白雾把扰动压到 1–2% 亮度方差，参考 4–9%）

## T-20261202-002 · 雾效层次与驱散强度优化（T-20261202-001 follow-up）
- 线程: T-20261201-012（Unity 贴地交互雾）
- 父任务: T-20261202-001（done）
- 类型: game-demo（VFX / 交互调优）
- 目标: 用户反馈「要更有层次分明感，例如车运动过程中驱散的雾效果应该更强」；在已完成的动量/涡街物理基础上：①运动车辆近场驱散更强、速度相关、与静止对比明显；②雾体 2–3 层高度/密度/噪声分层，交互按层响应；③清晰区/边缘压缩区/尾流湍流区/回填区可辨；④不回到黑洞、不破坏高调观感
- 交付: 更新 `godot-interactive-ground-fog/`；层次规范 + 调试视图；before/after 同机位截图 + 10s GIF/MP4（含 2/5/8 m/s 对比）；探针量测（车下保留率/层间密度比/尾流/涡旋/恢复）
- 验收: 车下密度随速度单调下降且高低速差异明显；≥2 个可辨雾层；密度剖面 ≥4 个区带；720p Intel 30fps+ / P95 ≤33.3ms；smoke/verify 不回归；0 ERROR
- 约束: 保留现有车+机器人+参数台与 T-015 高调雾观感；物理上不自相矛盾；原创；参考帧不入库；Godot 4.6 GL Compatibility
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261202-002/result.md
- 关键数据: 车下保留 0.393/0.344/0.269/0.181（静止/2/5/8 m/s）；尾流 11/32/52m、活跃涡 2/4/6、max curl 0/3.68/4.41 /s；三层密度 近地 0.547 / 中层 0.328 / 上层 0.134（近地:上层 4.07:1）、逐层保留 0.270/0.591/0.864；区带 核心 0.269 / 压缩 1.175 / 尾流 0.538 / 回填 0.967 / 环境 1.000；上层可调 1.43×；静态车 39%、2.5s 0.89×/6.5s 1.19×；smoke 220 checks/7 shaders；中 48.4 FPS/P95 30.3ms（verify 39.1/31.4）、高 42.8/33.2（verify 33.2/31.2）；layers 媒体 MP4 0.96MB / GIF 5.6MB
- 关键发现: 2.5D 分层用一对 256² 中/上层 RT + 高度权重混合即可；层纹理每 3 步采样 + 高档 32→28 步守住 P95；车下动压用线性 U/8；压缩环必须在封顶之后并避让尾流；低速尾流需 trail_speed=U/5 + 1.8U 带长
- 后续: T-20261202-003 随机扰动效果 + 参考多帧分析（2026-12-02 用户反馈「应该追加随机扰动效果，你看看原有的游戏多帧的截图来分析下」）
- 未达成: 成片三层差异偏软（调试视图 7 清晰）；运动尾流 90% 回填 15.2–21.2s（更强尾流保持的代价）；分层仍是 2.5D 高度带

## T-20261202-001 · 雾效驱散物理感优化（T-015 follow-up）
- 线程: T-20261201-012（Unity 贴地交互雾）
- 父任务: T-20261201-015（done）
- 类型: game-demo（流体仿真 / 交互物理优化）
- 目标: 用户反馈「移动过程中对雾效的驱散效果缺少类似现实世界的物理感」；把当前「目标清薄 + 尾流记忆」升级为动量驱动的雾场交互：移动物体注入速度/动量、雾绕流/排开、交替涡街/湍流尾流、速度相关、边缘堆积/回流恢复；画面可见打旋/卷动/衰竭，而非干净黑洞
- 交付: 更新 `godot-interactive-ground-fog/`；物理模型文档 + 调试视图；before/after 同机位截图 + 10s GIF/MP4；探针量测（尾流长度/涡旋数量/寿命/速度依赖/恢复）；smoke/verify 不回归
- 验收: 3 档速度尾流长度单调递增；俯视可见 ≥3 个旋涡结构；恢复曲线平滑；720p Intel 30fps+ / P95 ≤33.3ms；0 ERROR
- 约束: 保留现有车+机器人+参数台与 T-015 高调雾观感；原创；参考帧不入库；Godot 4.6 GL Compatibility
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261202-001/result.md
- 关键数据: 偶极动量源 + Strouhal 涡街 + 密度平流/扩散回填；2/5/8 m/s 尾流 11/31/50m、街涡 2/4/4、curl 团 1/4/6、max curl 1.45/3.57/4.52 /s、转向 asym 0.29；静态车保留环境密度 40%、2.5s 0.89×/6.5s 1.19×；同机位尾流 ΔL* −4.2（before −2.8）；smoke 162 checks；中 43.4 FPS/P95 29.8ms、高 41.3、低 62.8；物理媒体 MP4 1.3MB / GIF 5.0MB
- 关键发现: 高光学厚度下把清薄改成固体排除封顶 + 平流/扩散；涡街 CPU 每 mover 独立相位 f=St·U/D；运动尾流量测需两套同步 FogSim（有/无 mover）逐像素差；VMAX 需覆盖 0.55U（2.5→4.0）
- 后续: T-20261202-002 雾效层次与驱散强度优化（2026-12-02 用户反馈「要更有层次分明感，车运动过程中驱散的雾效果应该更强」）
- 未达成: 成片涡街为软卷动（密度/涡量调试视图清晰）；运动尾流 90% 回填 10.8–18.5s（50% 5.5–8.1s）

## T-20261201-014 · 雾气效果对比复评 + 整改 brief（T-012 follow-up）
- 线程: T-20261201-012（Unity 贴地交互雾）
- 父任务: T-20261201-012（done）
- 类型: game-demo（VFX/视觉独立复评）
- 目标: 用户反馈「效果不太好」；把参考视频效果与我们的 `godot-interactive-ground-fog` 截图/GIF 同尺寸对比，评审雾的形态/高度/密度/颜色/流动、交互拨开/尾流/恢复、边缘/伪影、与场景光照融合、构图/UI，找根因并给 P0–P2 参数化 brief
- 交付: `godot-interactive-ground-fog/docs/art-review/雾气效果对比复评.md` + `雾气整改brief.md` + `evidence.json` + 4×/剖面证据 + 3 张并排对比图（仅发飞书）；不实现
- 约束: 只评审；参考帧仅本地研究不入库；不复制参考场景/资产；按视频证据给参数
- 指派: game-art-director worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261201-014/result.md
- 关键数据: **加权 4.1/10（外放门槛 7.0）→ REJECT**；P0×4（俯视无雾：覆盖代理 0.0% vs 参考 61–67%；低机位 L* 19–85 硬白带，参考 42–66；雾色 #94A3AB 偏蓝、地面 L* 20–26；清雾 98%、尾流 ΔL* −11…−21 vs 参考 −3.6…−9.5）；参考帧复用父任务 `/tmp/fog_video` 并补抽 36 张 1080p 到 `/tmp/fog_art_frames`，未入库
- 结论: 机制成立、观感不成立；下一轮先做「高调乳白雾幕」look pass（方向 A，需用户确认），再补齐噪声/灯光/条带；完整参数与 S/M/L 见 brief

## T-20261201-015 · 雾气效果优化（T-012 follow-up）
- 线程: T-20261201-012（Unity 贴地交互雾）
- 父任务: T-20261201-012（done）；依据: T-20261201-014 brief；依赖: T-20261201-014
- 类型: game-demo（Shader/仿真/性能优化）
- 目标: 按复评 brief 优化雾效果：密度/高度/颜色/噪声/风场/交互力/尾流/恢复、边缘与伪影、光照融合、相机/参数；先写工程可行性与优化计划，再实现 P0（及可行 P1）
- 交付: 更新 `godot-interactive-ground-fog/`；before/after 同机位截图 + 10s GIF/MP4；`docs/art-review/` 量化证据；smoke/autoplay/性能不回归；媒体发送
- 验收: brief P0 指标逐项通过；720p Intel 30fps+ / P95 ≤33.3ms；0 ERROR；视觉与参考效果显著接近
- 输入: `godot-interactive-ground-fog/docs/art-review/雾气整改brief.md`（2026-12-01 就绪；P0 参数/验收/S-M-L 见 brief）；先确认方向 A/B（A=高调清晨雾港，B=保留黄昏）
- 约束: 不改玩法/交互规则（保留现有车+机器人+参数台）；原创；参考帧不入库；Godot 4.6 GL Compatibility
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261201-015/result.md
- 关键数据: P0-1 俯视 L* 60.6 / 乳白 92.7%；P0-2 08 前景 50.9、跨度 15.1、16px 步进 4.6；P0-3 远段 `#8A9796` ΔE1.8 H175.1°、雾-地 ΔL* 19.4；P0-4 车下保留 47%、回弹 1.05×/1.13×、尾流 ΔL* −3.9；性能中 50.4 FPS/P95 28.9ms（verify 44.7/30.5）、高 41–43；smoke 127 checks、headless/GPU 600 帧 0 ERROR
- 关键发现: canvas sRGB 直出（雾色写显示色）；仿真 RT 也需 HDR-2D（尾流记忆 A 通道）；本机 GL 直接光≈0（ambient-only）；目标清薄替代每步乘性清薄
- 未达成: 尾流视觉处于参考下沿（−3.9）；低机位仍有轻微横向明暗层（无 <L*30）
- 后续: T-20261202-001 雾效驱散物理感优化（2026-12-02 用户反馈「移动过程中对雾效的驱散效果缺少类似现实世界的物理感」）

## T-20261201-013 · 复刻「空心脸错觉 + 蒙娜丽莎效应」交互 Demo（B 站 BV14j1QzpEF9）
- 来源: 飞书消息（2026-12-01，https://b23.tv/A91jboQ → https://www.bilibili.com/video/BV14j1QzpEF9）
- 类型: game-demo（3D 交互 / 视觉错觉科普）
- 目标: 拆解视频中的空心脸错觉与蒙娜丽莎效应，做单页 Three.js 交互 demo + 中文讲解：凹面面具被感知为凸面、眼睛看似跟随、揭示真实几何/失效阈值；可旋转、调光照、切换凹凸与真实/固定眼球
- 交付: `threejs-face-illusions/` 单页 Web（本地 three.module.js，无 CDN）；`docs/原理拆解.md`；README/TECH/迭代记录/CREDITS；真实 GPU 截图 ≥6 + GIF/MP4；console 0
- 约束: 参考为科普视频，交付形态为交互式 Web 讲解，允许 Three.js（TECH 写例外理由）；原创低模/程序化/CC0，不复制视频角色/画面/文案；1280×720
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261201-013/result.md
- 关键数据: 42/42 Playwright PASS；A 60 FPS / P95 18.6ms，B 60 / 18.7ms（Intel HD 6000 / 1280×720 / 3 次中位 / loadavg 7–10）；console error/warning/pageerror 0/0/0；20,460 tris / 10 dc；移动端 390×844 无横向溢出、触摸可用
- 复用: `tech_refs=GT-S03/GT-R14/GT-T01`；`asset_ids=无`（面具/肖像/贴图全程序化原创）；three.js r180 本地 vendor，无 CDN
- 例外: 交互式 Web 科普讲解，按任务允许使用 Three.js；理由见 `threejs-face-illusions/TECH.md` §1

## T-20261201-012 · 复刻「Unity 贴地交互雾」原理（B 站 BV1HJW36aEYT）
- 来源: 飞书消息（2026-12-01，https://b23.tv/yETwmuH → https://www.bilibili.com/video/BV1HJW36aEYT）
- 类型: game-demo（3D 渲染 / Shader 技术复刻）
- 目标: 拆解 40s 视频中 Unity 贴地交互雾实现原理（高度雾/深度重建/交互遮罩/噪声扰动等），在 Godot 4.6 GL Compatibility 复刻可交互 3D 地面雾 demo：角色/物体经过时雾被拨开、留轨迹并恢复，参数可调
- 交付: `godot-interactive-ground-fog/` 可运行 demo；`docs/原理拆解.md`（视频帧分析 + Unity→Godot 映射 + 管线图）；README/TECH/迭代记录/CREDITS；截图 ≥6 + GIF/MP4；headless smoke + GPU autoplay 0 ERROR
- 约束: 不复制视频代码/资产；开源参考须核许可；参考帧不入库；默认 Godot 4.6 GL Compatibility（视频为 Unity，做跨引擎映射并在 TECH 写例外）；1280×720，Intel 30fps+
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261201-012/result.md
- 关键数据: 原理=2.5D 平流雾（俯视双 RT 乒乓 + 反向追溯 + 高度带 raymarch + Beer–Lambert）；中档 46.1/38.7 FPS（P95 25.2/31.4ms，两次采样；Intel HD 6000 / 1280×720 / 共享负载）；低 69.4 / 场景 82.4；高 29.1（可选，如实记录）；smoke 111 checks；headless/GPU 600 帧 0 ERROR；GPU 读回拨雾 0.220→0.004→回弹 0.296、鼠标 0.248→0.009→0.218
- 复用: `tech_refs=GT-R05（两段式 Viewport/GL 深度限制）+ GT-R02（value-noise 风格）`；`asset_ids=无`（全程序化原创，未用 game-assets）
- 结论: 交付可交互 3D 贴地雾 demo；GL Compatibility 无屏幕深度，采用半分辨率 HDR-2D 雾体 RT + 全分辨率合成（修复非 HDR 2D SubViewport 的 2-bit alpha 网点）；2.5D 无法做上升烟柱（与参考视频一致），对象级遮挡为近似
- 后续: T-20261201-014 雾气效果对比复评 + T-20261201-015 效果优化（2026-12-01 用户反馈「感觉这个效果不太好，你对比原游戏效果优化下」）

## T-20261201-011 · 整改后独立美术复评（T-006 follow-up）
- 线程: T-20261201-006（灯湾旅店）
- 父任务: T-20261201-006（done）；依据: T-20261201-008 整改结果 + 美术 brief；依赖: T-20261201-008（done）
- 类型: game-demo（独立美术复评 / P0 验收）
- 目标: T-008 美术 P0 整改完成但实现者不自评；独立 Art Director 按 brief P0 指标复测 before/after，给 PASS/FAIL、剩余 P0/P1 与证据；FAIL 则打回并给参数
- 交付: `godot-launch-replica/docs/art-review/复评-整改后.md` + 并排/量化图；不改代码/资产
- 约束: 只评审；参考帧不入库；按 brief 参数判定；不发散
- 指派: game-art-director worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261201-011/result.md
- 关键数据: 加权 6.6/10；P0-1 FAIL（接触影 y=0.006 被 patio 0.012–0.016 盖住，100%/4× 不可辨）；P0-2 PASS（旅店 31.7%、1∶2.09、角色 104.2px、平涂 10–17.7%、25% 特征/道具簇可辨）；P0-3 FAIL（剪影围裙/弓，客人仅 4 向，媒体无完整动作序列，行商疑似穿菜地）；P0-4 PASS（对比全绿、24 图标、按钮 50px、HUD 15.7%、>L80 1.96%）；面板 866×596=56%；P95 22.09/25.02ms（独立重跑）；L* 22.4/55.6/74.9、>L82 1.96%
- 结论: 外放 REJECT（P0-1/P0-3 红），内部 demo 可继续；修后由 art director 复审（≥7.0 且 P0 全绿 → APPROVE）
- 未测: 3 人盲测、1080p、导出字体、真人 playtest、客人 8 向

## T-20261201-009 · 美术×程序联合差异分析与优化方案（T-006 follow-up）
- 线程: T-20261201-006（灯湾旅店）
- 父任务: T-20261201-006（done）；依据: T-20261201-007 美术复评/brief + T-008 整改结果
- 类型: game-demo（联合评审 / 技术可行性）
- 目标: 用户要求「美术和程序综合分差异并提供优化方案」；从程序侧评估美术 P0 在 Godot 4.6 GL Compatibility 的可行性/替代方案、性能预算、资产管线（程序化/Blender/Tripo）、任务拆分，产出联合优化方案，而非纯美术单方 brief
- 交付: `godot-launch-replica/docs/joint-review/技术×美术差异与优化方案.md` + 管线图/预算表；可写探针脚本；不实现美术资产
- 约束: 以美术 brief 为基准，可指出不可行/需简化项；Tripo 实际提案由 T-010 game-artist 提；参考帧不入库；不改玩法
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261201-009/result.md
- 关键数据: 日 P95 18.5–20.1ms / dc 243 / prims 93.2k / 贴图 40.6MB；夜 P95 19.4–35.3ms（共享机超线样本）；阴影 +3.6–11.5ms、dc +107、无可辨影；全屏 Glow 日 +2.1–4.7ms、HUD 泛光；Tripo 建议 2–3 件有机道具、150–250 credits
- 备注: 下一轮 J1 夜景假光池 → J3 密度/25% → J4 UI 收尾 → J2 角色 L → J5 Tripo（T-010 提案批准后）；T-010 依赖已满足，可按提案推进

## T-20261201-010 · Tripo 资产提案（美术 agent）（T-006 follow-up）
- 线程: T-20261201-006（灯湾旅店）
- 父任务: T-20261201-006（done）；依据: T-20261201-008 整改结果 + T-20261201-009 联合方案；依赖: T-20261201-008、T-20261201-009
- 类型: game-demo（资产管线提案）
- 目标: 用户明确「需要 Tripo 生成模型可由美术 agent 提」；评估哪些资产值得 Tripo（角色/建筑构件/复杂道具），给原创参考图方案、Tripo 参数、credits 预算、Blender 清理/UV/绑定/动画、GLB 导入、许可/IP 边界；只提案不生成，待批准
- 交付: `godot-launch-replica/docs/joint-review/Tripo资产提案.md` + 原创概念图/灰模；不调用 Tripo API、不产生费用
- 约束: 原创参考图，不得用参考游戏角色/品牌；记录预算/许可；批准前不生成
- 指派: game-artist worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261201-010/result.md
- 关键结论: Tripo 只批 2–3 件有机道具（T1 香草烤鱼 + T2 展示组优先；T3 蛋篮可选；T4 香草束跳过）；角色/客人/动物/建筑/UI/植被不做 Tripo（老板 3.5–4 头身走 Blender + KayKit 41 骨）；推荐 180 credits（硬上限 250）；未调用 API、0 费用，等待用户批准
- 备注: 批准后执行 J5（artist 生成/清理 → engineer 导入/合批 → QA/AD 验收）；未批准不生成

## T-20261201-007 · 美术复评 + 整改 brief：灯湾旅店 vs 参考《梦境搁浅》（T-006 follow-up）
- 线程: T-20261201-006（复刻《我的游戏正式上线了！》/ 灯湾旅店）
- 父任务: T-20261201-006（done）
- 类型: game-demo（美术独立复评 / 资产差距）
- 目标: 用户贴本项目 `shots/02_patio.png` 反馈「这个美术资产效果不行」；对比参考视频与本项目 11 张截图，评审角色/场景/道具/材质/光照/色调/UI/风格一致性，量化资产与画面指标，找出「假/平/廉价感」根因，输出 P0–P2 整改 brief 与资产管线
- 交付: `godot-launch-replica/docs/art-review/美术复评.md` + `美术整改brief.md` + 并排对比图；不实现
- 约束: 客观评分+证据；参考帧仅本地研究不入库；不复制原作资产/UI/品牌；方案须原创/CC0 并记录许可
- 指派: game-art-director worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261201-007/result.md
- 关键数据: 角色 88–91px vs 参考 124–133px；场景 >L82 高光 9.9% vs 0.1–1.6%；同口径纯绿草地 30.8% vs 0.0–0.1%；环境贴图 0；环境 1 共享 unshaded 材质；烹饪面板 L>80 40.6% vs 1.4%；12px 徽章 1.82:1；dc 237–247 / P95 22.0–28.8ms
- 备注: 3 张内部并排对比图已发飞书；参考帧只留 `/tmp/launch_art_frames/`，不入库；T-008 可按 S→M→L 执行

## T-20261201-008 · 美术整改：灯湾旅店资产/光照/UI（T-006 follow-up）
- 线程: T-20261201-006
- 父任务: T-20261201-006（done）；依据: T-20261201-007 美术 brief；依赖: T-20261201-007
- 类型: game-demo（美术资产/呈现整改）
- 目标: 按美术复评 brief 实施 P0（及可行 P1）：资产/材质/光照/色调/UI/构图升级，消除「原型感」；before/after 同机位证据
- 交付: 更新 `godot-launch-replica/`；`docs/art-review/` 量化与 before/after 截图 + 10s GIF/MP4；README/TECH/迭代记录/CREDITS；媒体发送
- 验收: brief P0 参数逐项通过；画面不再「平/糊/廉价」；1280×720 Intel 30fps+；不改玩法规则
- 约束: 原创/CC0/仓库资产并记录许可/IP；不复制参考资产/UI/品牌；参考帧不入库
- 指派: game-artist worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261201-008/result.md
- 指标（自动量化，ALL_PASS）: L* p5/p50/p95 = 22.4/55.7/75.0；>L82 1.97%；Lmin 0.49；平涂 17.7%；角色 104.2px；旅店宽 31.7%；角色∶旅店 1∶2.09；HUD 15.7%；烹饪面板 >L80 1.96%；UI 对比全绿；dc 243/255；prims 93.2k；P95 19.83/19.61ms；smoke 69/69；headless 0 ERROR；headless autoplay win=true gold=323 served=17 unhappy=0 302.2s；真实 GPU autoplay win=true gold=345 served=16 unhappy=0 313.5s（未回归）
- 未测: 3 人盲测、1080p、真人 playtest、独立 art director 复评（NOT ASSESSED；需 art director 按 brief §9 复测）
- 后续: 待独立 art director 复评（不自我签收）；人工盲测/参考并排由 art director 执行

## T-20261201-006 · 复刻「我的游戏正式上线了！」（B 站 BV1bNEy6pEtz）
- 来源: 飞书消息（2026-12-01，https://b23.tv/k6gvC15 → https://www.bilibili.com/video/BV1bNEy6pEtz）
- 类型: game-demo（视频复刻）
- 目标: 下载参考视频/预告，区分实机与宣传片，识别游戏类型与核心循环，复刻最有证据的可玩 vertical slice（开始→核心循环→胜负/结算→重开）；证据不足的部分明确标注推断，不凭空补
- 交付: `godot-launch-replica/` 可玩项目；`docs/参考拆解.md`（游戏名/类型/视角/操作/关卡/经济/UI/单局时长/实机 vs 动画）；README/TECH/迭代记录/CREDITS；1280×720 真实 GPU 截图 ≥6 + GIF/MP4；headless smoke + GPU autoplay 0 ERROR
- 约束: 默认 Godot 4.6 GL Compatibility（2D/3D 按参考，TECH 写理由）；1280×720，Intel 30fps+；只复刻抽象玩法，不复制原游戏美术/UI/品牌/音频；原创或 CC0/仓库素材并记录；先读 playbook/INDEX/MANIFEST
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261201-006/result.md
- 后续: T-20261201-007 美术复评 + T-20261201-008 美术整改（2026-12-01 用户贴本项目 `shots/02_patio.png` 反馈「这个美术资产效果不行」）；T-20261201-009 美术×程序联合差异分析与优化方案 + T-20261201-010 Tripo 资产提案（2026-12-01 用户要求美术+程序综合分析，Tripo 由美术 agent 提提案）；T-20261201-011 整改后独立美术复评

## T-20261201-004 · 玩法 P0 整改：2.5D 相机 + 割草密度 + 精英/Boss 可读性（T-014 follow-up）
- 线程: T-20261130-014（复刻割草+类魂）
- 父任务: T-20261130-014（done）；依据: T-20261201-001 玩法分析
- 类型: game-demo（相机/割草密度/可读性/性能整改）
- 目标: 按 P0-A/P0-C 实施：①默认 2.5D 斜俯视相机（pitch −55~−60°、距离 14–16m、FOV 35–40 或正交近似；输入相机相对；默认不锁定；保留三人称处决镜头）+ 同场景 A/B 10s GIF；②同屏 60–90：MultiMesh 池 64→192、簇状补位、轻击 4.2–4.6m/100–110°、第 4 段回旋斩、伤害数字池、刀光 ×2、击杀粒子、空间哈希分离；③精英 ×2.2–2.8 霸体、Boss ×2.2、Break 条、完美闪避 0.12–0.15s + 慢动作 + Flash Counter 提示、预警完整可见
- 交付: 更新 `godot-horde-souls/`；`docs/p0-gameplay/` 证据（A/B GIF、KPI、截图、perf）；README/TECH/迭代记录；媒体发送
- 验收: 5 分钟 autoplay 击杀 ≥1200（≥4/s）、同屏峰值 ≥60、单挥命中中位数 ≥8、同屏伤害数字 ≥12；720p P95 ≤33.3ms、dc ≤150、0 ERROR；A/B 10s GIF
- 约束: 本轮只动玩法/相机/性能脚本与场景，不改美术资产方向（T-005 负责）；参考帧不入库；原创
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261201-004/result.md
- 产出（T-20261201-004）: `godot-horde-souls/`（2.5D 正交 16.5m/−55° 默认相机、玩家屏高 6.1%、Boss 战 21m+前探 3.5m + 三人称终结镜头；192 池/簇状补位/空间哈希；四段回旋；Break/完美闪避/霸体；HUD 伤害数字池）；证据 `godot-horde-souls/docs/p0-gameplay/`（KPI.md、shots/01..11、ab_camera.gif 7.3MB、ab_camera_side.mp4、p0_gameplay.mp4 4.7MB、perf_p0_gameplay.json、verification-autoplay.txt）；README/TECH/迭代记录已更新。验收：smoke 160；真实 GPU autoplay T300 **2,495 击杀 / 峰值 72/72 / 中位 25 / 数字 20 / 0 死亡**，完整局 **350.9s / 2,700 击杀 / 0 死亡 / KPI_PASS**；headless 交叉验证 459.6s/3,307/1 死亡；74 敌 **P95 20.61ms / 107 dc**，92 敌 **P95 22.27ms / 115 dc**。风险：无 5 人盲测；完美闪避/Break 未被机器人自然触发；>100 敌/1080p 未测。

## T-20261201-005 · 美术 P0 整改：身份剪影 / 值结构 / VFX / UI kit（T-014 follow-up）
- 线程: T-20261130-014（复刻割草+类魂）
- 父任务: T-20261130-014（done）；依据: T-20261201-002 美术整改 brief；依赖: T-20261201-004（相机锁定）
- 类型: game-demo（美术资产/呈现整改）
- 目标: 实施 P0×4：①身份剪影（玩家背旗+刃光、盾骸卫塔盾+盔缨、重骸驼背巨武器、Boss 专属剪影珊瑚冠/锚形巨剑/破布下摆、<12k tris；视工期加 2 个新 body plan）；②明度结构（地面/雾/暗角/光池/接触影/辉光探针或 additive 假辉光，ΔL* 达标）；③VFX 每击 ≥4 层（核心/辉光/粒子/地面；刀光 40–85% 屏宽；伤害数字样式）；④UI kit（8px 网格、OFL 字体、≥12 图标、玩家面板 360×96、Boss 条 52% 屏宽、敌血条、对比度 ≥4.5:1）
- 交付: 更新 `godot-horde-souls/` 资产/材质/场景/UI；before/after 同机位截图 + 10s GIF/MP4；`docs/p0-art/` 量化证据（L*/HSV/WCAG/VFX 层数）；README/TECH/迭代记录/CREDITS；媒体发送
- 验收: 美术加权 ≥6.2；ΔL* 门槛、L* p90 50+、VFX 层数/刀光屏宽、UI 对比度/字号、dc 增量 ≤8；25% 缩略可辨玩家/精英/Boss
- 约束: 原创/CC0/仓库资产并记录许可/IP；不复制参考资产/UI/品牌；依赖 T-004 相机锁定；参考帧不入库
- 指派: game-artist worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261201-005/result.md
- 验收（自测，非 AD 复评/非 QA 放行）: 剪影 IoU 0.233–0.578（≤0.60）；Boss 冠/肩 1.62×（≥1.6），Boss 5,997 tris（<12k）；战斗帧 L* p90 63.8/47.2/48.9、L*>75 4.85/3.93/3.99%、L*>80 3.24/2.95/3.03%、S>0.5 3.1/12.5/39.5%；ΔL* 玩家 +32.7/盾骸卫 +21.6/Boss 冠 +29.8；中位 27.4–30.1 略高于 16–24；UI 对比度 5.75–16.42:1、HUD 13.0%；74 敌 48.7 FPS/P95 26.38ms/dc 151、Boss 65.3/P95 21.12/dc 136、92 压测 dc 169 超预算；美术加权自评 6.4/10
- 风险/交接: 2 个新 mob body plan 未做；静态 01 群怪帧 p90 40.3；Boss 近景身体 ΔL* -5.2（暗剪影）；Boss 体高被玩法锁 3.41×，与 brief 2.4–2.6× 玩家冲突；5 人盲测/3s HUD 查找待 QA；92 压测 dc/Boss P95 待 engineer
- 结果文件: /Users/ks_128/.cc-connect/tasks/done/T-20261201-005/result.md

## T-20261201-003 · 复刻「AI & Three.js & 3D 每日精选 Top 20（第30期）」（B 站 BV1mF1ozBEeH）
- 来源: 飞书消息（2026-12-01，https://b23.tv/bE3nFr1 → https://www.bilibili.com/video/BV1mF1ozBEeH）
- 类型: game-demo（Three.js / 3D 交互 Demo / 视频精选复刻）
- 目标: 视频为 Top 20 合集、用户「复刻试试」未指定条目：先索引 20 条（名称/时间码/技术/视觉/交互/许可/可复刻性），按视觉冲击+新意+可落地+原创可行排序，选 1 条最值得的做可运行 Three.js demo；其余条目整理成拆解表供后续点单
- 交付: `threejs-top20-lab/`（`docs/TOP20拆解.md` + `demo/` 选中条目的可运行复刻）；README/TECH/迭代记录/CREDITS；1280×720 真实 GPU 截图 ≥6 + GIF/MP4；浏览器 console 0 + 自动交互检查
- 约束: 参考为 Web/Three.js，允许 Three.js（TECH 写例外理由）；只复刻抽象视觉/交互，不复制第三方代码/资产/品牌；开源复用须核许可并署名；Intel 30fps+；必须写明选中与被否理由
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261201-003/result.md
- 验收: `node demo/tools/verify.cjs` **19/19 PASS**；Intel HD Graphics 6000 / 1280×720：高 60.0 FPS / P95 18.6ms，中 59.5 FPS / P95 18.6ms，低 ≈60 FPS；关 vsync/限帧中档 358.9 FPS；0 console error/warning、0 page error、0 外部请求；8 张截图（7×1280×720 + 1×720×1280）；MP4 10.0s/4.73MB；GIF 720×405/7.0s/6.70MB
- 关键参数: Top19 选中；5 个 SDF 玻璃体 + 256² RGBA 烟噪图集三投影 + IOR 1.46 + 半分辨率 HalfFloat + 1/3 bloom + ACES；画质 0.46/0.58/0.62 倍率，96/104 物体步、16/18 烟步、28/32 反射步；默认中档；自动降档
- 备注: 20 条边界用 yt-dlp + ffmpeg 1fps + macOS Vision OCR 交叉核对；Top17（等距盆景）为备选点单 #1（可复用 GT-S03）；Top13 扫描资产、Top18 真实地名/招牌风险高；参考帧只在 `/tmp/top20-recon`，仓库 0 参考帧；tech_refs GT-T01/GT-S03（已读未用），直接复用 three.js r180 vendor（MIT）与 threejs-water-clouds 半分辨率 HDR 模式；asset_ids 空

## T-20261201-001 · 玩法对比分析：参考「割草+类魂」vs godot-horde-souls（T-014 follow-up）
- 线程: T-20261130-014（复刻割草+类魂）
- 父任务: T-20261130-014（done）
- 类型: game-demo（玩法拆解 / 差距分析）
- 目标: 用户反馈复刻效果差；对参考视频与 `godot-horde-souls/` 做玩法层深度对比：类型/视角/核心循环/单局与元进度、招式与手感参数、敌人/关卡/节奏/数值/反馈层数，输出 P0–P2 差距清单与下一轮 MVP 整改范围
- 交付: `godot-horde-souls/docs/play-compare/玩法对比分析.md` + 自绘标注/对比图表；不写代码/不画资产
- 约束: 只分析不实现；参考视频帧仅本地研究，仓库不提交参考帧；引用原作资料只做拆解；不改玩法代码
- 指派: game-designer worker（dispatcher）
- 状态: done

## T-20261201-002 · 美术资产对比分析 + 整改 brief（T-014 follow-up）
- 线程: T-20261130-014（复刻割草+类魂）
- 父任务: T-20261130-014（done）
- 类型: game-demo（美术评审 / 资产差距）
- 目标: 用户反馈复刻效果差；对参考视频与 `godot-horde-souls/` 做美术资产/呈现的独立对比评审：角色/敌人/Boss/场景/VFX/光照色调/UI/风格一致性；量化色板、剪影、动画、VFX 层数、UI 尺寸；输出 P0–P2 参数化整改 brief 与资产管线建议
- 交付: `godot-horde-souls/docs/art-compare/美术对比分析.md` + `美术整改brief.md` + 并排对比图；不实现代码/不产出最终资产
- 约束: 客观评分+证据；参考帧仅本地研究、不提交；不复制原作资产/UI/品牌；方案须原创/可授权（CC0/Tripo 原创图）；复用记录 asset_ids
- 指派: game-art-director worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261201-002/result.md
- 验收: **3.8/10 REJECT**（外放门槛 7.0）；13 维加权评分 + 量化表（L* 中位/p90、L*>75、S>0.5、accent%、角色 vs 地面 ΔL*、角色屏高、同屏密度、VFX 层数、UI 尺寸/字号/WCAG、dc/P95）；P0×4（身份剪影/值结构/VFX 分层/UI kit）+ P1×4 + P2×4；资产管线（KayKit/CC0/Tripo→Blender）+ 许可矩阵 + 下一轮 MVP S/M/L 分工
- 关键结论: 角色与地面 ΔL* 玩家 +1.7 / Boss −4.2 / 盾骸卫 −0.3；L* p90 28–34（参考 50–66）；L*>75 0.6–1.2%（参考 3.8–6.3%）；控制提示 2.27:1；玩家/Boss 同模 KayKit。P0 全关目标 6.2，外放 7.0 需第二轮资产替换
- 备注: 参考帧只在 `/tmp/art_cmp_frames`（1080p 前 119s 实帧 + 720p 后段 HTTP-seek 静帧），仓库 0 参考帧；未改代码/资产；美术相机主方案与 T-20261201-001 的 2.5D 建议一致，Plan B 三人称参数已附

## T-20261130-015 · 复刻「养鸡打魔物」玩法（B 站 BV1btsr6aEZS）
- 来源: 飞书消息（2026-11-30，https://b23.tv/feFRNe8 → https://www.bilibili.com/video/BV1btsr6aEZS）
- 类型: game-demo（养殖/经营 + 战斗 / 视频复刻）
- 目标: 拆解参考视频，复刻「养一窝鸡 → 用鸡群打魔物」的核心循环 vertical slice：孵化/养成/编队/属性或词条，魔物波次进攻，鸡群自动或指令战斗，经济与升级，胜负重开
- 交付: `godot-chicken-farm-battle/` 可玩项目；视频拆解笔记（循环/单位/数值/构图/UI，抽帧对照）；README/TECH/迭代记录/CREDITS；1280×720 真实 GPU 截图 ≥6 + GIF/MP4；headless smoke + GPU autoplay 0 ERROR
- 约束: 默认 Godot 4.6（2D/3D 按参考定，TECH 写理由）；1280×720，Intel 30fps+；只复刻抽象玩法，不复制原游戏美术/UI/品牌/音频；原创或 CC0/仓库内素材并记录来源；复用 GT-G01/GT-G02/GT-G03 与现有 auto-battler/unit 代码；先读 playbook/INDEX/MANIFEST
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261130-015/result.md
- 验收: headless 600 帧 0 ERROR；smoke `CHICKEN_SMOKE_OK checks=174`；真实 GPU autoplay ×3 win `real 52.9s / battle 154.6s / 100 kills / 0 leaks / coop 20 / +437 谷` 0 ERROR；Intel HD 6000 1280×720 **avg 96.0 FPS / P50 10.24ms / P95 14.63ms / P99 18.90ms / min 33.3 FPS / dc 122.7（峰 154）/ 峰值 41 单位 / 300 节点**；平衡回归 5 例（四窝 L1 第 6 波失败 → 六窝 L1 / 演示 6 窝通关）；截图 `CHICKEN_SHOTS_OK`；视频 10.000s/15fps/1280×720
- 备注: tech_refs=`GT-G01/GT-G02/GT-G03`（扁平数组 + MultiMesh + 固定步长 + RefCounted 逻辑/视图分离 + 波次/胜负经验）；asset_ids 空（全部 2D 程序化美术，0 外部图片/模型/音频/字体；运行期纹理约 8.6 MiB）；2D 因参考为 2D 俯视群战；只复刻抽象玩法/信息层级，未复制参考《全军出鸡》的角色/UI/数值/音频/品牌，参考帧仅 /tmp；字体为 OS SystemFont（未随包分发，发布前建议换 OFL 子集）

## T-20261130-014 · 复刻「疯狂割草但又是类魂」3D 动作（B 站 BV1Gc1QzYESQ）
- 来源: 飞书消息（2026-11-30，https://b23.tv/VhNB0Be → https://www.bilibili.com/video/BV1Gc1QzYESQ）
- 类型: game-demo（3D 动作 / 割草+类魂 / 视频复刻）
- 目标: 拆解参考视频，复刻「割草清兵 + 类魂硬核」双层战斗的 3D vertical slice：横扫成片小怪，精英/Boss 需要闪避 i-frame、格挡/弹反、精力与位置管理；先确认视频是同一游戏双模式还是两个游戏对比，再按最可信解读实现
- 交付: `godot-horde-souls/` 可玩项目；视频拆解笔记（机制/敌人/招式/数值/构图/UI，抽帧对照）；README/TECH/迭代记录/CREDITS；1280×720 真实 GPU 截图 ≥6 + GIF/MP4；headless smoke + GPU autoplay 0 ERROR
- 约束: 默认 Godot 4.6 GL Compatibility；1280×720，Intel 30fps+；只复刻抽象玩法/构图，不复制原游戏美术/UI/品牌/音频；原创或 CC0/仓库内素材并记录来源；复用 GT-G01 群怪实例化、GT-S02 动画经验与 game-assets 角色；先读 playbook/INDEX/MANIFEST
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261130-014/result.md
- 后续: T-20261201-001 玩法对比分析 + T-20261201-002 美术资产对比分析（2026-12-01 用户反馈「复刻效果太差，对比分析别人的玩法和美术资产」）；T-20261201-004 玩法 P0 整改 + T-20261201-005 美术 P0 整改（2026-12-01 用户追问「优化后的效果呢」）

## T-20261130-013 · 复刻「Fable5.2 制作的仅 1M 的 3D 塔防」（B 站 BV1oa1SzYEEe）
- 来源: 飞书消息（2026-11-30，https://b23.tv/ZBPSup0 → https://www.bilibili.com/video/BV1oa1SzYEEe）
- 类型: game-demo（3D 塔防 / 视频复刻）
- 目标: 下载参考视频并抽帧拆解，复刻可玩的 3D 塔防 vertical slice：3D 场景/路径、敌人波次进攻、建塔/选塔/升级、金币/生命、波次结算、胜负与重开；保留「1MB 级轻量」技术特征（低多边形、程序化几何、极少贴图/音频，Godot 二进制体积不可比，评价口径为玩法+资产预算）
- 交付: `godot-3d-tower-defense/` 可玩项目；视频拆解笔记（平台/视角/塔与敌人类型/数值/构图/UI，抽帧对照）；README/TECH/迭代记录/CREDITS；1280×720 真实 GPU 截图 ≥6 + GIF/MP4；headless smoke + GPU autoplay 0 ERROR
- 约束: 默认 Godot 4.6 GL Compatibility（例外需在 TECH 写明理由）；1280×720，Intel 30fps+；只复刻抽象玩法/构图，不复制视频/原游戏美术/UI/品牌/音频；原创或 CC0 素材并记录来源；先读 `docs/workflows/game-replication-playbook.md`、`game-tech/INDEX.md`（GT-G01/GT-G02 塔防+大规模单位）、`game-assets/MANIFEST.json`，result 记录复用/新做
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261130-013/result.md
- 验收: headless 600 帧 0 ERROR；smoke 107/107 `TD_SMOKE_OK`；真实 GPU autoplay 339.9s 通关 / 116 kills / 0 leaks / 0 ERROR `TD_AUTOPLAY_OK`；720p 峰值最终 avg 56.9 FPS / P95 29.23ms / dc 191.4–248（三次采样 52.7–75.5 FPS，P95 25.39–30.54ms）/ 34 敌 / 9 塔；截图 `TD_SHOTS_OK`；视频 10.000s/30fps/1280×720
- 备注: tech_refs GT-G01/GT-G02 + 仓库内 island-defense/legion-td/slot-defense 结构；asset_ids 空（全部程序化，0 外部模型/贴图/音频/字体，运行时脚本/场景约 232KB）；只复刻抽象机制/构图，未复制参考视频/原游戏素材/UI/品牌

## T-20261130-011 · 复刻弹珠下坡赛车 · Godot 3D 版（T-008 follow-up）
- 线程: T-20261130-008（Three.js 弹珠赛车）
- 父任务: T-20261130-008（done）
- 类型: game-demo（Godot 3D / 弹珠物理 / 下坡竞速）
- 目标: 用 Godot 4.6 原生复刻同玩法：RigidBody3D 弹珠、下坡蛇形赛道、玩家+3 AI、检查点/终点/排名/计时、加速带/障碍/AI 变数；Three.js 版只作参考不复制
- 交付: `godot-marble-race/` 可玩项目；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU
- 约束: Godot 4.6 GL Compatibility；1280×720/1920×1080；Intel 30fps+；原创资产/赛道/UI；不复制 Three.js/原站/视频
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261130-011/result.md
- 验收: smoke 68/68 `MARBLE_RACE_SMOKE_OK`；headless 600 / GPU 900 autoplay 0 ERROR；720p 111.2 FPS / P95 11.64 ms / 119 dc；1080p 71.4 FPS / P95 23.46 ms；10 截图 + 10s MP4 3.9MB + GIF 7.3MB；真实结算 1:27.9 第 2
- 备注: GL Compatibility 本机直射光失效 → unshaded 烘焙顶点光；赛道 1.864 km；8 加速带/8 滚石/侧风/AI 冲刺；tech_refs GT-T01（另参考 GT-G01 MultiMesh 思路）；asset_ids 空；只延续 T-008 抽象玩法与自有品牌，无 Three.js/原站素材

## T-20261130-010 · 修仙宗门 Hub 美术收尾/提交（T-009 retry）
- 线程: T-20261129-007（修仙宗门 Hub）
- 父任务: T-20261130-009（failed：API Error: Connection closed mid-response）
- 类型: game-demo（美术收尾 / 验证 / 提交）
- 目标: 残留已有 403M 资产、hero、contact sheet、预览/截图/GIF；**不重画**，只盘点/补齐缺项、跑 preview/perf/smoke、发 hero+媒体、更新 README/CREDITS、提交；deferred 帧列清
- 交付: `godot-cultivation-sect-hub/` 已提交；hero/截图/GIF；docs；媒体
- 约束: 优先复用残留；不复制参考；竖屏；30fps；不写玩法
- 指派: game-artist worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261130-010/result.md
- 备注: T-009 残留复用，无重画；deferred（侧走/全 claim/7 鲤鱼/45+ UI/音频）仍见 README §5.1

## T-20261130-009 · 修仙宗门 Hub 美术 retry（P0-lite + hero frame）
- 线程: T-20261129-007（修仙宗门 Hub）
- 父任务: T-20261129-008（failed：API Error: Connection closed mid-response）
- 类型: game-demo（美术实现 / 续跑）
- 目标: 先出 1080×2400 hero keyframe（5 建筑/烬鲤池/玩家/4 NPC/UI shell），再交 P0-lite 资产：5 建筑 normal + 8 NPC idle 2 帧 + 玩家 + 3 鲤鱼 + 12 道具 + UI 核心 + 4 VFX；侧走/claim 全帧标 deferred
- 交付: `godot-cultivation-sect-hub/` 资产/`preview.tscn`/hero 图/截图/GIF；README/CREDITS；媒体
- 约束: 原创；不复制参考；竖屏 1080×2400/720×1600；Godot 4.6；先保存 hero 并先发飞书
- 指派: game-artist worker（dispatcher）
- 状态: failed（API Error: Connection closed mid-response）
- 备注: 残留 403M，已生成 hero/资产/contact sheet/预览/GIF；T-20261130-010 收尾提交
- 后续: T-20261130-010 收尾/验证/提交

## T-20261130-008 · 复刻 Three.js 弹珠下坡赛车
- 来源: 飞书消息（B 站《有趣的ThreeJS弹珠赛车小游戏》，https://b23.tv/CADUUWM，2026-11-30，207s，UP 技术探客；体验地址 https://marbledescent.co.uk；一局约 1.5 分钟；缺点变数少，领先不失误就必第一）
- 类型: game-demo（Three.js / 弹珠物理 / 下坡竞速）
- 目标: 复刻抽象核心：弹珠沿下坡赛道滚动/跳跃/加速，玩家 + 3 AI 竞速，检查点/终点/排名/计时；原创赛道/弹珠/UI；增加少量变数（加速带/障碍/AI 波动）
- 交付: `threejs-marble-race/` 可玩 Web 项目；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；Playwright 验收 + 性能
- 约束: 只复刻机制；不复制 marbledescent.co.uk 的代码/模型/贴图/UI/品牌；原创资产；Three.js 本地依赖，无外部 CDN；1920×1080，60fps 目标
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261130-008/result.md
- 验收: `./verify.sh` 23 项全部 true；headful 1920×1080 59.5 FPS / P95 18.6 ms / 76 dc / 58,088 tris（Intel HD 6000，loadavg≈2.8–6.5；另一轮 59.997 FPS）；headless 受 rAF 限帧（空白基线 14.6 FPS）；console/page/外部请求 0；11 张 1920×1080 截图 + 1 张 720p；MP4 10 s + GIF 7 s；跳跃/转向/出界/R 重置/重开均通过
- 备注: 原创黄昏峡谷赛道 + 4 颗弹珠；变数=8 条加速带/6 颗滚石/3.2 s 侧风/AI 间歇冲刺；`?seed=` 可复现；three.js r180 本地 vendor；参考截图仅 /tmp

## T-20261130-006 · 复刻体素风格俯视视角
- 来源: 飞书消息（B 站《分享两个AI做的小玩意儿_手绘小镇+体素风格俯视视角》，https://b23.tv/S1tand4，2026-11-30，481s，UP 布兰德儿老蒋；右侧体素俯视 demo；下载链接与密码见简介，仅作参考）
- 类型: game-demo（体素 / 俯视 3D / 灯光氛围）
- 目标: 复刻右侧体素俯视场景：方块地形/草/树/石、木结构、火把暖光、机器人/角色蓝色发光、俯视/等轴相机、可移动探索、灯光/雾/夜氛围；原创
- 交付: `godot-voxel-topdown/` 可运行项目；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU
- 约束: 不复制下载包/AI 资产/品牌；原创体素/角色/场景；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261130-006/result.md
- 验收: import 0 ERROR；smoke 64/64 `VOXEL_TOPDOWN_SMOKE_OK`；headless / GPU 600 帧 0 ERROR；720p 76.6 FPS / 13.06 ms / DC 209；1080p 离屏 35.6 FPS / 28.09 ms；`VOXEL_TOPDOWN_VERIFY_OK`
- 备注: 参考仅 /tmp 抽帧分析，无下载包 / 素材 / 品牌复制；体素 / 机器人 / UI 原创；GL Compatibility；1080p 余量小；正交 25°/66°。

## T-20261130-005 · 复刻手绘小镇（AI 小玩意儿）
- 来源: 飞书消息（B 站《分享两个AI做的小玩意儿_手绘小镇+体素风格俯视视角》，https://b23.tv/S1tand4，2026-11-30，481s，UP 布兰德儿老蒋；左侧手绘小镇 demo；下载链接与密码见简介，仅作参考）
- 类型: game-demo（3D 低模 / 手绘风场景）
- 目标: 复刻左侧手绘小镇：钟楼/彩色屋顶房屋/喷泉广场/树/溪流/石头/鸟/烟；低模 + 手绘描边/纸纹/柔和色板；轨道相机与环境动画；原创
- 交付: `godot-handdrawn-town/` 可运行项目；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU
- 约束: 不复制下载包/AI 资产/品牌；原创低模/材质；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+
- 指派: game-artist worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261130-005/result.md
- 验证: `godot --headless --path . -s tools/smoke_town.gd` → SMOKE_TOWN_OK；真实 GPU 日志 `TOWN_BUILD_OK draws=60 tris=88284` 无 ERROR/SHADER ERROR；1280×720 MSAA2× 62.8 FPS，1920×1080 MSAA2× 45.9 FPS，4× 34.0 FPS（Intel HD 6000）
- 备注: 全部几何/材质/贴图/UI 原创程序化；仅参考视频视觉语言，未使用下载包/视频帧/AI 资产；广场与喷泉平面圆盘为规避 Compatibility 合批问题采用独立网格；中文 HUD 依赖系统字体回退

## T-20261130-004 · AI 3D 溪湾完整渲染 · 续跑（T-001 retry）
- 线程: T-20261130-001（AI 3D 溪湾完整渲染）
- 父任务: T-20261130-001（failed：API Error: The operation timed out）
- 类型: game-demo（3D 场景渲染 / 续跑）
- 目标: 基于 `godot-forest-stream-render/` 残留续跑：先可运行 + smoke + before/after 截图，再补材质/日光/树影/雾/光束/DOF/水/火/风尘；保留已记录的 Mobile/Vulkan 取舍
- 交付: 同 T-001；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke/真实 GPU
- 约束: 不重写可用部分；不复制视频/AI 资产/品牌；性能 30fps+；再次 API/超时写清最后状态
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261130-004/result.md
- 备注: 父残留无损坏；Mobile/Vulkan 取舍保留；10s MP4/GIF 与 1920 before/after 已更新

## T-20261130-003 · 复刻“扫描与余辉”雷达 Shader
- 来源: 飞书消息（B 站《Shader 解析 03｜扫描与余辉》，https://b23.tv/R8XYNJ5，2026-11-30，558s，UP Hankz__；雷达扫描 UV Rotation + Temporal Decay；局部坐标/时间旋转/命中时间/指数衰减/扫光拖尾/固定目标组；速度与余辉寿命独立）
- 类型: game-demo（2D Shader / 雷达扫描 / 余辉）
- 目标: Godot 4.6 2D 雷达扫描 demo：旋转扫描束、扫光拖尾、目标命中时间+指数余辉、固定目标组；速度/寿命/宽度/颜色可调；步骤/调试视图
- 交付: `godot-radar-scan-afterglow/` 可运行项目；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU
- 约束: 原创雷达/目标/代码；不复制视频作者素材/品牌；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261130-003/result.md
- 验收: smoke 88/88 `RADAR_SCAN_SMOKE_OK`；headless/真实 GPU 600 帧 0 ERROR；Intel HD 6000 1280×720 探针 151.6 FPS / 6.60 ms / DC 140；`RADAR_SCAN_VERIFY_OK`
- 备注: 扫描方向（逆/顺）与拖尾翻转已覆盖；UI 隐藏时雷达居中；参考仅 /tmp 抽帧，无素材/品牌复制

## T-20261130-002 · AI 3D 溪湾完整渲染 · 独立美术复评
- 线程: T-20261130-001（AI 3D 溪湾完整渲染）
- 父任务: T-20261130-004（续跑）
- 类型: game-demo（美术复评）
- 目标: 对照“纯模型 vs 完整渲染”，判断材质/日光/投影/雾/光束/DOF/水火/风尘是否形成明显且统一的画面提升；PASS/REJECT
- 交付: `godot-forest-stream-render/docs/art-review-final-T-20261130-002.md`；证据图 `docs/review/T-20261130-002_before_after_metrics.png`、`..._defects.png`、`..._railing4x.png`
- 约束: 不改代码/资产；1920×1080 目标尺寸
- 指派: game-art-director worker（dispatcher）
- 状态: done
- 结论: 5.6/10 · REJECT（外放）/ APPROVE WITH CONCERNS（内部）· P0 水面云斑/不接树影、树冠 1–2px 屏幕门纹；P1 影调压缩/过饱和、光束面片、1080p p95 27fps、1080p 无 AA；720p 54.7 avg/26.5ms 达标；效果近似已如实标注
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261130-002/result.md

## T-20261130-001 · 复刻 AI 3D 溪湾完整渲染（纯模型→完整渲染）
- 来源: 飞书消息（B 站《AI生成好看的3D场景》，https://b23.tv/nkv759u，2026-11-30，44s，UP 我胡一统YiTongHu；简介：AI 直接生成纯模型不够精致，但打开材质/日光/林间投影/雾和光束/景深/水火/风动光尘就不一样了）
- 类型: game-demo（3D 场景渲染 / 光照与氛围）
- 目标: 复刻“同一片溪湾，纯模型 vs 完整渲染”的差异：原创低模溪湾场景 + 材质/暖阳/软阴影/树冠投影/雾/体积光束/DOF/水/火/风动光尘/调色；提供 before/after 切换
- 交付: `godot-forest-stream-render/` 可运行项目；before/after + 效果分层截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke/真实 GPU
- 约束: 原创场景/材质/代码；不复制视频作者/AI 资产/品牌；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+；GL 不支持的效果可近似并写清
- 指派: game-engineer worker（dispatcher）
- 状态: failed（API Error: The operation timed out）
- 产出: /Users/ks_128/.cc-connect/tasks/failed/T-20261130-001/result.md
- 备注: 本机 GL Compatibility 直射光/阴影异常（最小复现），已改用 Mobile/Vulkan 并在 `docs/TECH.md` 记录；体积雾/DOF/反射等近似方案与限制均已写清。
- 后续: T-20261130-004 基于残留续跑并交付（见 T-004 产出）

## T-20261129-011 · 修仙宗门 Hub 独立美术复评
- 线程: T-20261129-007（修仙宗门 Hub）
- 父任务: T-20261129-010（QA）
- 类型: game-demo（美术复评）
- 目标: 对照 brief 与参考图抽象语言，判断 2.5D 宗门 Hub 的原创 chibi/场景/UI/VFX 是否达到可外放；PASS/REJECT
- 交付: `godot-cultivation-sect-hub/docs/art-review-final-T-20261129-011.md`；证据
- 约束: 不改代码/资产；竖屏目标尺寸
- 指派: game-art-director worker（dispatcher）
- 状态: queued

## T-20261129-010 · 修仙宗门 Hub QA 验收
- 线程: T-20261129-007（修仙宗门 Hub）
- 父任务: T-20261129-009（实现）
- 类型: game-demo（QA 验收）
- 目标: 独立验收 Hub：建筑/NPC/讨伐/导航/资源/任务/聊天交互、无死按钮、竖屏无溢出、30fps、console/smoke、原创/IP；PASS/REJECT
- 交付: `godot-cultivation-sect-hub/docs/qa-T-20261129-010.md`；可复现证据
- 约束: 不改美术/实现；真实 GPU
- 指派: game-qa-lead worker（dispatcher）
- 状态: queued

## T-20261129-009 · 修仙宗门 Hub 可玩实现
- 线程: T-20261129-007（修仙宗门 Hub）
- 父任务: T-20261130-009（美术 retry）
- 类型: game-demo（2.5D Hub 实现）
- 目标: 用 T-008 资产实现单屏宗门 Hub：建筑/NPC 点击、资源/境界/战力、任务横幅、讨伐入口、底部 4 导航、活动收纳、聊天收起；无死按钮；竖屏 30fps
- 交付: `godot-cultivation-sect-hub/` 可玩项目；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU
- 约束: 按 brief；不做充值/七日/抽卡/完整养成；原创；Godot 4.6 GL Compatibility
- 指派: game-engineer worker（dispatcher）
- 状态: queued

## T-20261129-008 · 修仙宗门 Hub 美术/UI pass
- 线程: T-20261129-007（修仙宗门 Hub）
- 父任务: T-20261129-007（brief）
- 类型: game-demo（美术实现）
- 目标: 按 brief 产出原创 2.5D Q 版宗门 Hub 美术/UI：单屏等轴场景、3–5 建筑、锦鲤池/祭坛/石灯、6–8 弟子/NPC、UI 图标/面板/导航、VFX；Godot 可导入预览
- 交付: `godot-cultivation-sect-hub/` 美术资产/`preview.tscn`；截图/GIF；docs/CREDITS
- 约束: 原创 chibi/场景/UI；不复制参考游戏角色/UI/素材/品牌；竖屏 1080×2400/720×1600；不写玩法逻辑
- 指派: game-artist worker（dispatcher）
- 状态: failed（API Error: Connection closed mid-response）
- 后续: T-20261130-009 美术 retry（hero frame + P0-lite）

## T-20261129-007 · 原创修仙宗门 Hub · 玩法/界面 brief
- 来源: 飞书消息（2026-11-29，用户附图：2.5D 修仙宗门经营/放置 RPG 主城 Hub；回复“need”确认做原创类似 demo）
- 类型: game-demo（2.5D 宗门 Hub / 策划 brief）
- 目标: 基于参考图拆解，产出原创修仙宗门 Hub vertical slice 的玩法/界面 brief：等轴 2.5D 场景、3–5 建筑、6–10 弟子/NPC、任务/讨伐入口、资源/境界/战力、底部导航、聊天；明确 MVP、交互、UI 减法、验收、原创/IP 边界
- 交付: `docs/design/cultivation-sect-hub-brief.md`（结论先行、线框/交互图/资产与验收清单）；不改代码/资产
- 约束: 不复制参考游戏角色/UI/素材/品牌；只抽象布局/氛围；竖屏 1080×2400/720×1600；与 T-20261128 auto-battler 分开；MVP 可落地
- 指派: general-purpose worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261129-007/result.md
- 结论: **brief 已交付（待独立评审，未自批）**：单屏 2.5D Hub、5 建筑、8 可交互 NPC（P0 不加环境弟子）、1 条 3 步任务链、1 个讨伐占位、4 等权导航、1 个事务收纳、可收起本地聊天；顶部恰好 5 项；红点最多 3 个；含 20 个 Hub 交互 seed/评分/top 3/playtest/kill/否决；明确 UI 减法与参考图 IP 边界。
- 验证: 10 项必含内容 + 线框/交互表/资产清单/数据字段/验收/artist-engineer 交接均有；Markdown 表格/fence 自检通过；本任务只新增 brief 文档并更新本记录，未改代码/资产；无图片/GIF/视频产出（纯文档任务，未发媒体）。
- 备注: 后续 T-20261129-008 美术/009 实现/010 QA/011 美术复评已排队；brief 推荐 P0 讨伐占位、3 渲 2、玩家固定（P1 行走）；P0 若工期紧可按 §10.7 将顾砺/陶九降为背景/P1 环境弟子（8→6）。

## T-20261128-005 · 原创修仙 auto-battler 独立美术复评
- 线程: T-20261128-001（原创修仙竖屏自动战斗）
- 父任务: T-20261128-004（QA）
- 类型: game-demo（美术复评）
- 目标: 对照 T-20261128-001 brief 与参考图的抽象语言，判断原创 chibi 角色/UI/场景/VFX 是否达标；PASS/REJECT
- 交付: `godot-cultivation-autobattler/docs/art-review-final-T-20261128-005.md`；证据
- 约束: 不改代码/资产；竖屏目标尺寸审查
- 指派: game-art-director worker（dispatcher）
- 状态: done
- 结论: **REJECT（不可外放）· 6.8/10**；P0 `QA-P1-VFX-01` 未修（每次开局 VFX 冻结/永不过期，本轮独立复现）；P1 单位叠压/名牌碰撞、沈/Boss/熔壳蜥/炭傀明度分离、hit_spark 172×104px 非余烬语言、标题 Logo 硬矩形底。原创余烬/墨/印方向与三主角/Boss 造型成立。
- 验证: 1080×2400/720×1600/25%/4× 审查；L* Δ（沈 +10.7/Boss +7.8/炭傀 +0.7）；剪影 IoU 0.630–0.742；文本对比 5.1–16.6:1；12+9 帧抽帧；`qa_probe_vfx.gd` 复跑 `after_title_enter_vfx_active=0`；两张复评对照图已发飞书。
- 备注: 报告 `godot-cultivation-autobattler/docs/art-review-final-T-20261128-005.md`；证据 `docs/art_review_T-20261128-005/`；P0 修复+4 项 P1 后复审，预计 7.5–7.8。参考图附件缺失，像素级 IP 近似 NOT ASSESSED。

## T-20261128-004 · 原创修仙 auto-battler QA 验收
- 线程: T-20261128-001（原创修仙竖屏自动战斗）
- 父任务: T-20261128-003（实现）
- 类型: game-demo（QA 验收）
- 目标: 独立验收核心循环/托管/自动/倍速/三卡/关卡/境界/战力/计时/胜负、竖屏 UI、性能/console/smoke；PASS/REJECT
- 交付: `godot-cultivation-autobattler/docs/qa-T-20261128-004.md`；`tools/qa_acceptance.gd`、`tools/qa_probe_vfx.gd`；日志/截图 `docs/qa_T-20261128-004/`
- 约束: 不改美术/实现；真实 GPU
- 指派: game-qa-lead worker（dispatcher）
- 状态: done
- 结论: **REJECT（不可放行）**；P1 `QA-P1-VFX-01` VFX 池生命周期（开局后 `vfx_active` 清空不回填，VFX 冻结首帧/永不过期），需 engineer 修复后复测
- 验证: `QA_ACCEPTANCE_OK` 122 checks（真实 GUI/实时托管/暂停/重开）；`CULTIVATION_SMOKE_OK` 111；自动 5/5 胜 77.87–78.53s；720 avg 112.0 / P95 14.15ms，1080 avg 77.0 / P95 19.41ms（稳定轮）；0 console ERROR；1080/720/9:19.5 布局通过
- 备注: 其余 P2：飘字 34/40 低于 A8 总阈值（与 §4.4 冲突）；1080 高负载单帧 8.9 / draw calls ~188；T-005 待 P1 修复后复评

## T-20261128-003 · 原创修仙 auto-battler 可玩 vertical slice
- 线程: T-20261128-001（原创修仙竖屏自动战斗）
- 父任务: T-20261128-002（美术/UI）
- 类型: game-demo（竖屏自动战斗实现）
- 目标: 用 T-002 美术资产实现竖屏 3 人小队自动战斗：自动索敌/技能/受击/飘字/血条、敌人波次+Boss、关卡/境界/战力/计时、托管/自动/倍速、底部三卡、胜负/重开；Godot 4.6
- 交付: `godot-cultivation-autobattler/` 可玩项目；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU
- 约束: 按 brief 核心循环；原创；竖屏 1080×2400/720×1600；Intel 30fps+；不改其他项目
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261128-003/result.md
- 验证: `CULTIVATION_SMOKE_OK` 111 checks（真实 GPU Intel HD 6000）；自动 5/5 胜 77.87–78.53s；720×1600 avg 113.5 FPS / P95 13.52ms，1080×2400 avg 75.6 / P95 20.39ms；0 console ERROR；11 张截图 + 2 MP4 + GIF
- 备注: 相对 brief 调整 ATK 150/260/115、Boss HP 8500（已记录，未按单变量）；draw calls ~188；1080 单帧 28.4；T-004 QA 已完成（REJECT：P1 VFX 池生命周期）；T-005 待复评

## T-20261128-002 · 原创修仙 auto-battler 美术/UI pass
- 线程: T-20261128-001（原创修仙竖屏自动战斗）
- 父任务: T-20261128-001（brief）
- 类型: game-demo（美术实现）
- 目标: 按 brief 产出原创 chibi 角色（3）、敌人/Boss、竖屏 UI/HUD/三卡、场景/VFX；Godot 可导入；1080×2400/720×1600
- 交付: `godot-cultivation-autobattler/` 美术资产/预览；截图/GIF；docs/CREDITS
- 约束: 原创 chibi/UI/场景；不复制参考游戏角色/UI/素材/品牌；Godot 4.6
- 指派: game-artist worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261128-002/result.md
- 验证: `ART_ASSETS_OK checks=120`；真实 GPU Intel HD 6000（OpenGL 4.1）1080×2400 截图；GIF 8s/12fps
- 备注: 720 真机锚点与性能属 T-003/T-004；风格待 T-005 独立复评；T-20261128-003 以本 pass 资产为输入

## T-20261128-001 · 原创修仙竖屏自动战斗 · 玩法/界面 brief
- 来源: 飞书消息（用户附图：竖屏修仙 auto-battle RPG；回复“需要”做原创类似 demo）
- 类型: game-demo（策划 brief / 竖屏自动战斗）
- 目标: 基于参考图拆解，产出原创修仙题材竖屏 3 人小队自动战斗 vertical slice 规格：核心循环、屏幕流、3 角色+敌人/Boss、托管/自动/倍速、关卡/境界/战力/计时、底部卡牌、MVP 范围、验收、原创/IP 边界
- 交付: `docs/design/cultivation-autobattler-brief.md`；不改代码/资产
- 约束: 不复制参考游戏角色/UI/素材/品牌；只做抽象机制；竖屏 9:19.5；MVP 可落地
- 指派: game-designer worker（dispatcher）
- 状态: done

## T-20261127-023 · Legionfall 性能压力测试（T-018 follow-up）
- 线程: T-20261127-018（Legionfall）
- 父任务: T-20261127-020（美术 pass）
- 类型: game-demo（性能压测 / 3D RTS+TD）
- 目标: 在美术 pass 后做压力测试：单位/敌人/塔/VFX/波次/传送门规模递增；720p/1080p 的 FPS/帧时间/draw calls/CPU/内存；找 30fps 最大稳定规模与瓶颈；对比 T-018 基线
- 交付: `godot-legion-td/tools/stress_legion_td.gd` + `docs/stress_T-20261127-023.md` + JSON/CSV/图表/截图；媒体
- 约束: 不改玩法/数值/美术方向；只加压测工具/场景；真实 GPU；Intel HD 6000；如实报告低帧/瓶颈
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 结论: **720p 只有基线 ~36.5–45.7fps；压力场景全部跌破 30**。100 单位 10.7 / 500 单位 2.0；8 塔+20 敌人+10 单位 20.4；max build 16.8；VFX 6.7；UI 5.2（HUD off 13.8）。瓶颈：~7.8 dc/单位、O(n²) 分离 500 单位 262ms、UI 全量重绘；物理 0。短测上限 20 单位/3 塔可到 31.9/36.4，但 8s 持续跌破；热漂移致 1080 基线从 39→22.4，发表数据用两个 fresh 进程。
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261127-023/result.md
- 产出记录: /Users/ks_128/.cc-connect/tasks/done/T-20261127-023/result.md

## T-20261127-022 · Legionfall 美术升级独立复评（T-018 follow-up）
- 线程: T-20261127-018（Legionfall）
- 父任务: T-20261127-021（QA）
- 类型: game-demo（美术复评）
- 目标: 对照 T-20261127-019 brief 判断升级后是否达到生产级 3D RTS+TD 美术；单位/敌人/塔/地形/VFX/UI/动画/性能；PASS/REJECT
- 交付: `godot-legion-td/docs/art-review-final-T-20261127-022.md`；证据
- 约束: 不改代码/资产；1920×1080 目标尺寸
- 指派: game-art-director worker（dispatcher）
- 状态: done
- 结论: **REJECT（外放）**；加权 **6.4/10**（T-019 3.0 → 6.4；外放门槛 7.0）。内部 demo 可继续，外放/商店页/媒体素材禁止。
- 关闭: 剪影/阵营色/塔型/HUD 版式/环境为真实提升；基线性能未被美术破坏（1080 41.1 / 720 53.1 / 294 dc）。
- 未闭环: P0-A 峰值 22.4FPS/642dc/per-unit Node；P0-B 47 处 12–15px + 2 个 <32px + 非原生 1920；P0-C 前摇 3 帧/无支撑脚/Q 无有效证据；P0-D 出生三段/beacon；P0-E 96m 28/26/32/31 与 25% 5–8px；P1 车道灰度/默认无门/核心裂纹。
- 独有发现: `03_hero_skill` 实为 Q 冷却 20s、无 9m 三环，Q 近白读数不能作为通过证据；石道 L*38.2 vs 敌人紫体 40.4（车道 Δ2.2），建议不追 brief 的 L*49；东门亮弧 L*55.8（白环已修）。
- 证据: `godot-legion-td/docs/art-review-final-T-20261127-022.md`；`docs/shots/art-review/T022_before_after.png`、`T022_evidence_board.png`；本机独立 perf 1080/720/peak。
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261127-022/result.md
- 后续: game-engineer（P0-A MultiMesh/峰值/LOD/UI 合批）；game-artist（P0-B/C/D/E + P1）；game-qa-lead 复测；Art Director 再复评，全绿后最多 APPROVE WITH CONCERNS
- 前置: T-20261127-021 QA 结论 **REJECT**；T-022 独立复评，按 T-019 矩阵 fail-closed

## T-20261127-021 · Legionfall 美术升级 QA 验收（T-018 follow-up）
- 线程: T-20261127-018（Legionfall）
- 父任务: T-20261127-020（美术 pass）
- 类型: game-demo（QA 验收）
- 目标: 独立验收 P0/P1 关闭情况；框选/指挥/造兵/建塔/波次/三选一/胜负回归；1080p/720p FPS/console/smoke/draw calls；PASS/REJECT
- 交付: `godot-legion-td/docs/qa-T-20261127-021.md`；QA 工具 `godot-legion-td/tools/qa_t021_input.gd`、`qa_t021_anim_ui.gd`；可复现证据
- 约束: 不改美术/实现；真实 GPU
- 指派: game-qa-lead worker（dispatcher）
- 状态: done
- 结论: **REJECT（不可放行）**——玩法回归全绿（smoke 80/80、输入+HUD 16/16、probe 6 波 WIN 131 kills），基线 dc 727→292；但 P0-5 仍有 per-unit Node（guard 13 nodes/8 meshes）、峰值 640dc/21.7FPS/P95 51.33ms、P0-4 47 处 12–15px 字号与 2 个 <32 按钮、P1-2 无持续支撑脚相位、P0-2 缺 1.2s 出生三段/beacon、96m 剪影与 25% 盲测未闭环。
- 证据: `/tmp/qa_t021_*` 独立重跑日志；`docs/shots/after/` 18 张；`LEGION_TD_SMOKE_OK` / `LEGION_TD_RUN_OK`
- 后续: 阻塞项交 game-engineer（per-unit MultiMesh/峰值/UI 合批）与 game-artist（96m/56m/4向剪影、25% 盲测、脚 IK、门三段、石道 L*）；T-022 可独立复评但不得放行

## T-20261127-020 · Legionfall 3D 美术生产 pass（T-018 follow-up）
- 线程: T-20261127-018（Legionfall）
- 父任务: T-20261127-019（brief）
- 类型: game-demo（美术实现）
- 目标: 按 brief 落地 P0/P1：3 兵种+英雄、2–4 敌人、3 塔+等级、地形/熔岩/遗迹/传送门/核心、VFX、UI；加简单 idle/walk/attack/death 动画；保持玩法/性能
- 交付: 更新 `godot-legion-td/`；before/after 截图/GIF/MP4；docs；性能数据
- 约束: 原创低模/材质/UI；不复制 Warcraft/军团塔防；不改玩法/数值；1080p/720p 30fps+；Godot 4.6 GL Compatibility
- 指派: game-artist worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261127-020/result.md
- 关键结果: 单位/敌人/塔/门/核心/UI/VFX 重做；draw calls 727→292；1080p 41.1 FPS/P95 29.70ms，720p 55.6/P95 22.05ms；玩家剪影 max IoU 0.586，敌人 vs 地表 ΔL* 22.4，HUD 24.8%，Q 近白 0.011%；峰值 639dc/25.2FPS 未过 → engineer 继续
- 证据: `godot-legion-td/docs/shots/before/` vs `after/`；smoke 80/80；probe 6 波 WIN 131 kills；截图 16/16；视频 150 帧/10.000s
- 后续: T-20261127-021 QA → T-20261127-022 美术总监复评（保持 queued，不另起任务）

## T-20261127-019 · Legionfall 生产级美术 brief（T-018 follow-up）
- 线程: T-20261127-018（Legionfall）
- 父任务: T-20261127-018（done）
- 类型: game-demo（美术总监 brief）
- 目标: 在 1920×1080 审查当前程序化低模，定义生产级 3D RTS+TD 美术标准：单位/英雄/敌人剪影与阵营色、动画、塔/等级、熔岩战场/传送门/核心、VFX、UI/HUD；给 P0–P2、参数、资产清单、性能预算
- 交付: `godot-legion-td/docs/art-review-T-20261127-019.md` + 标注图；不改代码/资产
- 约束: 不复制 Warcraft/军团塔防；原创；1080p 30fps/714 draw calls 现状是硬约束；fail-closed
- 指派: game-art-director worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261127-019/result.md
- 关键结果: 加权 3.0/10（外放门槛 7.0）→ REJECT 外放；8 条 P0/P1/P2（单位剪影/敌人图底/塔等级/UI/渲染结构/环境/VFX+动画）；fail-closed 验收表；真实重跑 9/9 截图、smoke 80/80、720p 41.2fps/P95 34.17ms/727dc
- 后续: T-20261127-020 美术 pass → T-021 QA → T-022 独立复评

## T-20261127-018 · 军团塔防续跑（T-017 retry）
- 线程: T-20261127-017（军团塔防）
- 父任务: T-20261127-017（failed：API Error: Connection closed mid-response）
- 类型: game-demo（3D RTS + 塔防 + 肉鸽 / 续跑）
- 目标: 基于 `godot-legion-td/` 残留续跑：先可运行，再补框选/指挥、造兵、建塔、波次、肉鸽三选一、胜负；原创低模/UI
- 交付: 同 T-017；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU
- 约束: 不重写可用部分；不复制 Warcraft/军团塔防 素材/品牌；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+；再次失败写清最后状态/可复现命令
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261127-018/result.md
- 证据: `godot-legion-td/docs/shots/`、`godot-legion-td/docs/legionfall_10s.mp4`、`godot-legion-td/docs/perf_legion_td.json`
- 关键结果: headless 0 error；smoke 80/80；6 波核心 100 通关；Intel HD 6000 38.2fps@720p / 36.8fps@1080p；修复父任务 parse/runtime/强化链/重开等缺陷
- 后续: T-20261127-019 美术 brief → T-020 美术 pass → T-021 QA → T-022 独立复评

## T-20261127-017 · 复刻《军团塔防》式塔防+RTS+肉鸽 Vertical Slice
- 来源: 飞书消息（B 站《肉鸽版魔兽争霸？塔防+RTS让人手忙脚乱！》，https://b23.tv/Aa3PdUh，2026-11-27，2181s，UP 以子OvO；游戏《军团塔防》，塔防+RTS+roguelike，3D 俯视 Warcraft 风）
- 类型: game-demo（3D RTS + 塔防 + 肉鸽）
- 目标: 复刻抽象核心：3D 俯视战场、框选/指挥单位、建塔/升级、波次防守、核心血量、每波肉鸽三选一、run/重开；原创低模/UI
- 交付: `godot-legion-td/` 可玩 vertical slice；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU
- 约束: 只复刻机制；不复制 Warcraft/军团塔防 角色/UI/素材/品牌；原创低模；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+；MVP 优先
- 指派: game-engineer worker（dispatcher）
- 状态: failed（API Error: Connection closed mid-response）
- 后续: T-20261127-018 基于残留工程续跑

## T-20261127-016 · 复刻“池底光斑”Voronoi F1/F2 Shader
- 来源: 飞书消息（B 站《Shader 解析 11｜池底光斑》，https://b23.tv/hT1L003，2026-11-27，513s，2560×1440，UP Hankz__；简介：Voronoi · F1/F2 · 3×3 邻域搜索 · GLSL；池底/圆石青白光网、单格切缝、F2−F1 边界归零、指数衰减、坐标扭曲、交点鼓结、明暗聚散、宽柔光；同套距离差做熔岩裂缝）
- 类型: game-demo（Shader / Voronoi 焦散 / 程序化纹理）
- 目标: 复刻池底与圆石上的青白光网：Voronoi 3×3 邻域 F1/F2 → F2−F1 亮纹 → 指数衰减/软光 → 池底场景 + 熔岩裂缝变体；可调/可调试
- 交付: `godot-pool-caustics/` 可运行项目；池底/圆石/调试/熔岩截图 + GIF/MP4；README/TECH/迭代记录/CREDITS；smoke/真实 GPU
- 约束: 原创场景/材质/代码；不复制视频作者场景/素材/代码；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261127-016/result.md

## T-20261127-011 · 废墟花园场景续跑（T-007 retry）
- 线程: T-20261127-007（废墟花园）
- 父任务: T-20261127-007（failed；worker 被 SIGTERM，rc=143）
- 类型: game-demo（3D 像素场景 / 续跑）
- 目标: 基于 `godot-dusk-garden/` 残留续跑，先可运行再效果：原创废墟花园/角色、黄昏→深夜、路灯/萤火、水/云影/光束
- 交付: 同 T-007；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU
- 约束: 不重写可用部分；原创；Godot 4.6 GL Compatibility；Intel 30fps+；再次失败写清最后状态/可复现命令
- 指派: game-artist worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261127-011/result.md
- 证据: `docs/shots/00_contact_sheet_1920.png`、`01..12`；`docs/media/`；`docs/迭代记录.md` §5
- 交接: T-20261127-008 可开始——像素吸附/丁达尔/水面/MultiMesh 已有第一版，请做技术复核与加强，不要重做美术；T-009/010 随后

## T-20261127-010 · 废墟花园场景独立美术复评（T-007 follow-up）
- 线程: T-20261127-007（废墟花园）
- 父任务: T-20261127-009（QA）
- 类型: game-demo（美术复评）
- 目标: 独立复评傍晚废墟花园 3D 像素场景是否达到参考的构图/光照/氛围/技术卖点；PASS/REJECT
- 交付: `godot-dusk-garden/docs/art-review-final-T-20261127-010.md`；1280×720/1920×1080 证据
- 约束: 不改代码/资产；对照参考视频帧
- 指派: game-art-director worker（dispatcher）
- 状态: queued

## T-20261127-009 · 废墟花园场景 QA 验收（T-007 follow-up）
- 线程: T-20261127-007（废墟花园）
- 父任务: T-20261127-008（技术 pass）
- 类型: game-demo（QA 验收）
- 目标: 独立验收场景/角色/黄昏→夜/路灯萤火/水/云影/光束/像素稳定/性能/console/smoke；对照参考
- 交付: `godot-dusk-garden/docs/qa-T-20261127-009.md`；PASS/REJECT + 证据
- 约束: 不改美术/实现；1920×1080 真实 GPU
- 指派: game-qa-lead worker（dispatcher）
- 状态: queued

## T-20261127-008 · 废墟花园技术渲染 pass（T-007 follow-up）
- 线程: T-20261127-007（废墟花园）
- 父任务: T-20261127-011（续跑）
- 类型: game-demo（3D 像素渲染 / 技术 pass）
- 目标: 像素偏移补偿/像素稳定、风格化草叶、体积光/丁达尔、水面/云影、萤火/路灯辉光、性能；保留 T-007 美术
- 交付: 更新 `godot-dusk-garden/`；1920×1080 截图/GIF/MP4；TECH/迭代记录；smoke + 真实 GPU
- 约束: 不改场景/角色/玩法；Godot 4.6 GL Compatibility，Intel 30fps+；技术近似写清
- 指派: game-engineer worker（dispatcher）
- 状态: failed

## T-20261127-007 · 复刻傍晚废墟花园 3D 像素场景
- 来源: 飞书消息（B 站《【Godot场景展示】傍晚的废墟花园，路灯和萤火是怎么一点点亮起来的？》，https://b23.tv/zM5iPk4，2026-11-27，346s，UP timbercyke；简介：Godot 实时像素风花园，小女孩行走，黄昏→深夜，路灯/萤火渐亮，水面/云影/光束；技术：像素偏移补偿、风格化草叶、体积光、丁达尔）
- 类型: game-demo（3D 低模 + 像素化场景 / 光照）
- 目标: 复刻 3D 低模+像素化废墟花园 vertical slice：小女孩行走、黄昏→深夜、路灯/萤火渐亮、水面/云影/光束；原创场景/角色/素材
- 交付: `godot-dusk-garden/` 可运行项目；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU
- 约束: 原创低模/像素美术/角色/关卡；不复制作者场景/角色/素材/品牌；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+
- 指派: game-artist worker（dispatcher）
- 状态: failed（worker SIGTERM rc=143）
- 后续: T-20261127-011 基于残留工程续跑

## T-20261127-005 · 复刻 Godot 角色遮挡 4 种处理
- 来源: 飞书消息（B 站《Godot里处理角色遮挡的4种方式》，https://b23.tv/z2AF0Ad，2026-11-27，245s，UP 我胡一统YiTongHu；简介：看清人物和脚下地面，还是只认出位置与动作）
- 类型: game-demo（2D 遮挡处理 / 剪影 / 透明 / 挖洞 / 镜头）
- 目标: 在同一 2D 像素场景复刻视频的 4 种遮挡处理并可切换对比（以抽帧为准；至少包含封面的遮挡剪影），给出适用场景/代价
- 交付: `godot-occlusion-lab/` 可运行项目；4 方式对比截图 + GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU
- 约束: 原创像素场景/角色；不复制视频作者素材/场景/品牌；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+
- 指派: game-engineer worker（dispatcher）
- 状态: queued

## T-20261127-003 · 复刻“昼夜切换”窗户灯光/乘色/控亮度（T-001 follow-up）
- 来源: 飞书消息（B 站《独立游戏 | 昼夜切换》，https://b23.tv/mlqpONz，2026-11-27，61s，UP 零号su；简介：天黑了，窗户怎么亮，乘颜色、加灯光、控亮度）
- 线程: T-20261127-001（2D 像素雨镇）
- 父任务: T-20261127-001（running）
- 类型: game-demo（2D 像素光照 / 昼夜）
- 目标: 在同一原创像素小镇上加昼夜切换：环境乘色、窗户/路灯发光与地面光池、亮度/曝光控制；保留相机限定雨
- 交付: 更新 `godot-camera-rain-town/`；day/dusk/night/dawn + 窗户特写 + 调试层截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU
- 约束: 原创像素美术；不复制作者游戏/场景/UI/品牌；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+
- 指派: game-engineer worker（dispatcher）
- 状态: queued

## T-20261127-002 · 复刻“连锁闪电”VFX（5 步搭高压雷暴）
- 来源: 飞书消息（B 站《游戏里的[连锁闪电]是怎么做出来的》，https://b23.tv/6m6vYhP，2026-11-27，82s，UP 一只屑瓶子；封面：VFX 从零搭建教程，5 步从直线到高压雷暴）
- 类型: game-demo（2D/3D VFX / 连锁闪电 / 打击感）
- 目标: 复刻“爽”的连锁闪电：直线→锯齿→分叉→辉光→连锁 5 步可视化；多目标跳跃/伤害衰减/不重复；命中闪光/屏幕震动/hitstop/粒子/伤害数字；参数可调
- 交付: `godot-chain-lightning-vfx/` 可运行项目；5 步对比 + 连锁实战截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU
- 约束: 原创 VFX/场景/数值；不复制视频作者的效果/素材/品牌；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+
- 指派: game-engineer worker（dispatcher）
- 状态: queued

## T-20261127-001 · 复刻“雨只下在镜头里”2D 像素雨镇
- 来源: 飞书消息（B 站《独立游戏 | 雨是怎么下的》，https://b23.tv/hwcAlDJ，2026-11-27，61s，UP 零号su；简介：雨只下在镜头里、雨跟镜头走、石板压暗积水、6 秒湿 40 秒干）
- 类型: game-demo（2D 像素 VFX / 湿滑材质 / 相机雨）
- 目标: 复刻相机限定雨 + 湿滑石板/积水：只渲染视口内雨、相机移动雨跟随、石板湿暗/镜面/积水、约 6s 湿透 / 40s 干燥；俯视像素小镇场景
- 交付: `godot-camera-rain-town/` 可运行项目；normal + debug 全景（相机框内雨/框外干）；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU
- 约束: 原创像素小镇/素材，不复制视频作者的游戏/场景/UI/品牌；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+
- 指派: game-engineer worker（dispatcher）
- 状态: failed
- 后续: T-20261127-003 昼夜切换 / 窗户灯光 / 乘色控亮度（依赖 T-001）

## T-20261126-033 · Swarmforge 3D 场景/模型性能压测（T-017 follow-up）
- 线程: T-20261126-017（百倍单位自走棋）
- 父任务: T-20261126-026（美术资产）
- 类型: game-demo（3D 渲染 / 性能压测）
- 目标: 把 Swarmforge 战斗视图增加 Godot 4.6 3D 场景 + 3D 模型，保留 2D 回退；用 MultiMeshInstance3D 压测 100/1000/3000 单位 FPS/draw calls/CPU，对比 2D，给出 3D 是否可行
- 交付: 更新 `godot-swarm-autobattler/`（3D 模式）；3D 截图/GIF/MP4；性能表；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU
- 约束: 保持玩法/AI/UI/2D 模式不回归；真 3D 低模（禁止 billboard 冒充）；原创资产；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+ 目标
- 指派: game-engineer worker（dispatcher）
- 状态: failed

## T-20261126-032 · Emberhold 3D 版独立美术复评（T-022 follow-up）
- 线程: T-20261126-022（Emberhold 单文件塔防）
- 父任务: T-20261126-031（QA）
- 类型: game-demo（美术复评）
- 目标: 独立复评 Godot 3D 版是否达到“3D 场景/模型迭代”的目标；塔/敌人/地形/光照/VFX/UI 与性能；PASS/REJECT
- 交付: `godot-emberhold-3d/docs/art-review-final-T-20261126-032.md`；证据
- 约束: 不改代码/资产；1920×1080 目标尺寸
- 指派: game-art-director worker（dispatcher）
- 状态: canceled（目标误判：用户指的是 Swarmforge；T-029 额外产物保留，不做后续）

## T-20261126-031 · Emberhold 3D 版 QA 验收（T-022 follow-up）
- 线程: T-20261126-022（Emberhold）
- 父任务: T-20261126-030（3D 美术）
- 类型: game-demo（QA 验收）
- 目标: 独立验收 Godot 3D 版：HTML→Godot 玩法/AI 一致性、2 地图、4 塔/敌人、12 波、AI 托管、性能/console/smoke；PASS/REJECT
- 交付: `godot-emberhold-3d/docs/qa-T-20261126-031.md`；可复现证据
- 约束: 不改美术/实现；1920×1080 真实 GPU
- 指派: game-qa-lead worker（dispatcher）
- 状态: canceled（目标误判：用户指的是 Swarmforge；T-029 额外产物保留，不做后续）

## T-20261126-030 · Emberhold 3D 场景/模型美术升级（T-022 follow-up）
- 线程: T-20261126-022（Emberhold）
- 父任务: T-20261126-029（Godot 3D 移植）
- 类型: game-demo（美术实现）
- 目标: 在 Godot 3D 版上做 3D 美术 pass：塔/敌人/地形/路径/道具/出生门/光照/阴影/雾/VFX/UI skin；保持玩法/AI 不变，Intel 30fps+
- 交付: 更新 `godot-emberhold-3d/`；before/after 截图/GIF/MP4；docs；性能数据
- 约束: 原创低模/材质；不复制 Cinderwatch/第三方资产；不改玩法/数值/AI；Godot 4.6 GL Compatibility
- 指派: game-artist worker（dispatcher）
- 状态: canceled（目标误判：用户指的是 Swarmforge；T-029 额外产物保留，不做后续）

## T-20261126-029 · Emberhold 移植 Godot 4.6 3D（T-022 follow-up）
- 线程: T-20261126-022（Emberhold 单文件塔防）
- 父任务: T-20261126-022（done）
- 类型: game-demo（Godot 3D 移植）
- 目标: 把 `web-html-tower-defense/` 的完整玩法/AI 移植到 Godot 4.6 3D：2 地图、4 塔、敌人/12 波、金币/生命、升级/出售、暂停/倍速、AI 指挥官、地图过渡、UI；3D 场景/相机/低模/光照
- 交付: `godot-emberhold-3d/` 可玩项目；HTML→Godot parity 表；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU
- 约束: 不改 HTML 版；原创低模/程序化；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+；保留原 AI 行为/参数
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261126-029/result.md
- 说明: HTML 版未改动；实时方向光阴影默认关（Intel HD 30fps+），接触阴影/光照/雾保留，`-- --shadows` 可开

## T-20261126-028 · Swarmforge 美术升级独立复评（T-017 follow-up）
- 线程: T-20261126-017（百倍单位自走棋）
- 父任务: T-20261126-027（QA）
- 类型: game-demo（美术复评）
- 目标: 对照 T-20261126-025 brief 判断升级后是否达到生产级；检查单位剪影/卡牌/棋盘/VFX/UI 与 3000 单位性能；PASS/REJECT
- 交付: `godot-swarm-autobattler/docs/art-review-final-T-20261126-028.md`；证据
- 约束: 不改代码/资产；1920×1080 目标尺寸审查
- 指派: game-art-director worker（dispatcher）
- 状态: canceled（2D 美术复评取消；改为 T-033 Swarmforge 3D 性能压测）

## T-20261126-027 · Swarmforge 美术升级 QA 验收（T-017 follow-up）
- 线程: T-20261126-017（百倍单位自走棋）
- 父任务: T-20261126-026（美术升级）
- 类型: game-demo（QA 验收）
- 目标: 独立验收 P0/P1 关闭情况、3000 单位 FPS/draw calls、商店/战斗/阵容码回归、console/smoke；PASS/REJECT
- 交付: `godot-swarm-autobattler/docs/qa-T-20261126-027.md`；可复现证据
- 约束: 不改美术/实现；1920×1080 真实 GPU
- 指派: game-qa-lead worker（dispatcher）
- 状态: canceled（2D 美术 QA 取消；改为 T-033 Swarmforge 3D 性能压测）

## T-20261126-026 · Swarmforge 生产级美术资产升级（T-017 follow-up）
- 线程: T-20261126-017（百倍单位自走棋）
- 父任务: T-20261126-025（brief）
- 类型: game-demo（美术实现）
- 目标: 按 brief 落地 P0/P1：6–8 种可读单位剪影/阵营色/攻击帧、卡牌插画+稀有度框、棋盘环境/光照、VFX/伤害数字、UI/字体/图标；保持 MultiMesh/3000 单位 30fps
- 交付: 更新 `godot-swarm-autobattler/`；before/after 截图/GIF/MP4；docs；性能数据；smoke
- 约束: 原创资产；不复制 TFT/Hearthstone/全军出鸡 IP；不改玩法/数值；Godot 4.6 GL Compatibility，Intel 30fps+
- 指派: game-artist worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261126-026/result.md
- 备注: 5 个 P0 + P1-2 已落地；P1-1 冠军/伤害数字与 3 人盲测、125%/reduced-motion 未做；2D QA/复评按项目计划取消，后续 T-033 3D 压测

## T-20261126-025 · Swarmforge 生产级美术 brief（T-017 follow-up）
- 线程: T-20261126-017（百倍单位自走棋）
- 父任务: T-20261126-017（done）
- 类型: game-demo（美术总监 brief）
- 目标: 在 1920×1080 审查当前美术，定义“生产级”可执行标准：单位剪影/阵营色、卡牌插画/稀有度框、棋盘环境、VFX、UI/字体/图标；给出 P0–P2 + 参数 + 3000 单位性能预算
- 交付: `godot-swarm-autobattler/docs/art-review-T-20261126-025.md` + 标注图；不改代码/资产
- 约束: 不复制 TFT/Hearthstone/全军出鸡 角色/UI/卡牌/品牌；MultiMesh/3000 单位 30fps 是硬约束；fail-closed 验收
- 指派: game-art-director worker（dispatcher）
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261126-025/result.md
- 状态: done

## T-20261126-024 · 复刻 Claude+Codex+Godot 3D 动作游戏（3h25m）
- 来源: 飞书消息（B 站《Claude + Codex + Godot，3小时25分钟做出一款3D游戏！》，https://b23.tv/huVtu9e，2026-11-26，7:26，UP AI前沿君；封面为低多边形芽苗勇者 vs 蘑菇怪）
- 类型: game-demo（3D 低多边形动作 / AI 开发复刻）
- 目标: 识别视频最终 3D 游戏的核心循环与表现，在 Godot 4.6 复刻成可玩 vertical slice：第三人称芽苗勇者、蘑菇敌人、近战/闪避、血量/击退、目标/胜负；原创名称/低模/关卡
- 交付: `godot-sproutbound/` 可玩项目；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU
- 约束: 复刻游戏不复制视频流程/素材/角色设计/品牌；原创低模/程序化资产；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+；视频不明确处写假设
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261126-024/result.md

## T-20261126-022 · 复刻单文件 HTML 塔防 + AI 指挥官
- 来源: 飞书消息（B 站《Fable 5.2 把一个完整塔防塞进单个 HTML：零后端零美术资源，AI 指挥官能自己守塔（带试玩地址）》，https://b23.tv/ech1X6H，2026-11-26，27s，UP eddieliugd；原 Demo Cinderwatch，MIT）
- 类型: game-demo（Web 单文件塔防 / AI 托管）
- 目标: 复刻“单 HTML + 零后端 + 零外部美术 + AI 指挥官自动守塔”的体验；原创名称/美术/代码，不照搬 Cinderwatch
- 交付: `web-html-tower-defense/index.html`（HTML+CSS+原生 JS 全内联，无外部依赖/素材）；AI 托管/手动切换；2–3 地图过渡；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；Playwright 验证
- 约束: 单文件、零后端、零外部美术/字体/音频/CDN；原创程序化抖动像素；不复制 Cinderwatch 代码/素材/名称（MIT 仅作参考，若复用必须署名）；浏览器 1280×720/1920×1080，Intel 30fps+
- 指派: game-engineer worker（dispatcher）
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261126-022/result.md
- 状态: done
- 后续: T-20261126-029 Godot 3D 移植（done，额外产物保留）；T-030~T-032 取消（目标误判，用户指的是 Swarmforge）

## T-20261126-021 · 优化风格化海洋海岛-水交接（T-010 follow-up）
- 线程: T-20261126-010（风格化海洋）
- 父任务: T-20261126-010（done）
- 类型: game-demo（美术优化 / 岸线）
- 目标: 结合参考视频分析并优化海岛与水的交接：湿沙带、浅水透明/深度色阶、岸线泡沫多带+噪声、礁石湿基/泡沫环、接触阴影/水线；去掉硬切色块与平板光晕
- 交付: 更新 `godot-stylized-ocean-v2/`；同机位 before/after 截图 ≥6；10s GIF/MP4；docs 更新；smoke + 真实 GPU
- 约束: 只改岸线/浅水/泡沫/湿沙/接触阴影；保留现有波浪/交互/UI/性能；原创素材，不复制参考视频/作者素材；Godot 4.6 GL Compatibility，Intel 30fps+
- 指派: game-artist worker（dispatcher）
- 状态: done
- 备注: T-011 QA 验收 = REJECT（视觉）：岸线硬切/旧青色光晕已修好（湿沙/透明浅水/三条泡沫带 PASS），但太阳高光不可见（P0-1）、礁石泡沫环呈白色甜甜圈（P0-2）；报告 `godot-stylized-ocean-v2/docs/qa-T-20261126-011.md`

## T-20261126-020 · 3D 像素水景修复独立复评（T-008 follow-up）
- 线程: T-20261126-008（3D 像素水面与鱼）
- 父任务: T-20261126-019（鱼/场景美术修复）
- 类型: game-demo（美术复评）
- 目标: 独立复评修复后的 3D 像素水景：黑点/脏噪、鱼轮廓/鱼群、水色/焦散/泡沫、构图与像素稳定；对照参考视频，PASS/REJECT
- 交付: `godot-3d-pixel-water-fish/docs/art-review-final-T-20261126-020.md`；1280×720/1920×1080 证据
- 约束: 不改代码/资产；只审查与结论
- 指派: game-art-director worker（dispatcher）
- 状态: queued

## T-20261126-019 · 3D 像素水景鱼/场景美术修复（T-008 follow-up）
- 线程: T-20261126-008（3D 像素水面与鱼）
- 父任务: T-20261126-018（渲染修复）
- 类型: game-demo（美术实现）
- 目标: 重做可读的低模鱼（身体/眼/鳍/尾）、鱼群间距/游动，以及水色/岸线/岛/水草/睡莲/光感；保持 3D 像素量化风格
- 交付: 更新 `godot-3d-pixel-water-fish/`；before/after 截图/GIF/MP4；docs 更新；smoke + 真实 GPU
- 约束: 原创素材；不复制参考视频/作者素材；只改视觉/资产，不改交互/玩法；1280×720/1920×1080，Intel 30fps+
- 指派: game-artist worker（dispatcher）
- 状态: queued

## T-20261126-018 · 3D 像素水景渲染异常修复（T-008 follow-up）
- 线程: T-20261126-008（3D 像素水面与鱼）
- 父任务: T-20261126-008（done）
- 类型: game-demo（渲染修复）
- 目标: 修掉水面/草地/岛上的黑色碎点（dither/hash/outline 过强）、水下黑线与折射越界、水体浑浊/焦散泡沫不可读；保留像素管线与性能
- 交付: 更新 `godot-3d-pixel-water-fish/`；同机位 before/after 截图 ≥6 组；TECH/迭代记录；GIF/MP4；smoke + 真实 GPU
- 约束: 不改鱼模型/关卡/交互/整体美术方向；不复制参考素材；真实 GPU；Intel 30fps+
- 指派: game-engineer worker（dispatcher）
- 状态: failed

## T-20261126-017 · 复刻《全军出鸡》式百倍单位自走棋
- 来源: 飞书消息（B 站《酒馆战旗，但场上单位数量×100倍……》，https://b23.tv/2vtJIfx，2026-11-26，27:06，UP 独立游戏蜥蜴君；游戏《全军出鸡：鸡械绿洲自走棋》demo）
- 类型: game-demo（自走棋 / 大规模单位）
- 目标: 复刻抽象循环：商店/升本/三合一金卡/高星核心卡 → 每张卡生成数百单位 → 同屏上千单位自动战斗；加入原创“贪婪潮”风险收益与阵容码镜像对战
- 交付: `godot-swarm-autobattler/` 可玩 vertical slice；100/1000/3000 单位性能数据；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU
- 约束: 只复刻抽象机制；不复制 Hearthstone Battlegrounds / 全军出鸡 / 鸡械绿洲 的角色/UI/卡牌/美术/品牌；原创单位/卡牌/主题；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+；用实例化渲染，禁止每单位 Node
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261126-017/result.md
- 后续: T-20261126-025 美术 brief（done）→ T-20261126-026 美术资产（done，2D 生产级实现 + 证据）→ T-20261126-033 Swarmforge 3D 性能压测；2D QA/复评 T-027/T-028 取消

## T-20261126-016 · 复刻 Monument Valley 式等轴不可能几何解谜
- 来源: 飞书消息（B 站《这是解谜游戏史上最富有想象力的关卡之一》，https://b23.tv/dM7vHb6，2026-11-26，4:47，UP A宝OVO_；游戏 Monument Valley）
- 类型: game-demo（等轴不可能几何 / 解谜）
- 目标: 复刻视频展示的核心不可能几何体验：固定等轴相机、旋转建筑/路径、屏幕空间对齐后连接不同深度的路径；原创几何/角色/关卡，不复制 Monument Valley 的具体关卡/美术/品牌
- 交付: `godot-foldpath-puzzle/` 可玩 vertical slice（3 关）；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU
- 约束: 只复刻抽象机制；不复制 Monument Valley/ustwo 的关卡/角色/美术/音乐/品牌；原创低模/色板/关卡；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261126-016/result.md

## T-20261126-015 · 复刻《Trifolium》3D 一笔画打结解谜
- 来源: 飞书消息（B 站《【解谜游戏】可以打结的一笔画〈Trifolium〉Demo试玩》，https://b23.tv/PGfHEPL，2026-11-26，23:58，UP GT阿某；Trifolium / EmptyMatter，Steam demo）
- 类型: game-demo（3D 一笔画 / 打结解谜）
- 目标: 复刻 3D 一笔画+打结核心：画连续线绕柱/套圈/打结，满足结条件而非只数圈；友好 undo；小开放区域与目标判定
- 交付: `godot-knotline-puzzle/` 可玩 vertical slice；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU
- 约束: 只复刻抽象机制，不复制 Trifolium/EmptyMatter 素材/品牌/关卡；原创低模/关卡；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+；结检测可近似但须在 TECH 说明
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261126-015/result.md

## T-20261126-014 · 复刻《SideStamp》滚块涂色解谜
- 来源: 飞书消息（B 站《〈SideStamp〉官方预告片 | 一款关于色彩与旋转的解谜游戏》，https://b23.tv/CKwXd38，2026-11-26，80s，1920×1080，GoodHeartGames；简介：roll blocks into pools of paint to color the proper tiles）
- 类型: game-demo（3D 等轴解谜 / 滚块涂色）
- 目标: 复刻核心循环：滚动方块 → 漆池给接触面染色 → 滚到目标砖盖章 → 旋转改变朝下面 → 完成目标图案/关卡；原创名称/美术/关卡
- 交付: `godot-hueroll-puzzle/` 可玩 Godot 4.6 vertical slice；≥6 关；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU 验证
- 约束: 只复刻抽象机制，不复制 SideStamp/GoodHeartGames 角色/UI/关卡/品牌/素材；原创低模/关卡；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261126-014/result.md

## T-20261126-012 · 风格化海洋第二版 独立美术复评
- 线程: T-20261126-010（风格化海洋）
- 父任务: T-20261126-011（QA）
- 类型: game-demo（美术复评）
- 目标: 独立复评 `godot-stylized-ocean-v2/` 是否达到参考视频的视觉语言与交互效果，给出 PASS/REJECT
- 交付: `godot-stylized-ocean-v2/docs/art-review-final-T-20261126-012.md`；1280×720/1920×1080 证据
- 约束: 不改代码/资产；只审查与结论
- 指派: game-art-director worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261126-012/result.md
- 结论: **REJECT，6.2/10（外放门槛 7.0）**。P0-1 俯视太阳闪点 0 个 >0.65 亮像素（参考同区 2274；低机位 20° 有宽光路 17287 px >0.80）；P0-2 水中礁石白环 72 角分箱 50% 有 >0.93 白核（参考 1%），25% 缩略图成白点。P1：浅水 5–10 m 灰/橄榄（`#78aca2` vs 参考 `#1985ab`，焦散对比 0.049 vs 0.084）、主泡沫带偏细偏匀、拖尾叠成白弹簧/点击环实心 torus、“岸线编辑可视化”橙色样条被背面剔除不可见（运行时 cull_disabled 即可见）。岸线整改有效部分（湿沙/透明浅水/三带泡沫/陆地接触阴影）实测存在。
- 备注: 独立自拍+量化判定，QA 报告仅引用性能/输入仿真；参考帧只存 `/tmp/ocean_v2_ref/`，未入库。修复清单、参数与验收阈值见报告。

## T-20261126-011 · 风格化海洋第二版 QA 验收
- 线程: T-20261126-010（风格化海洋）
- 父任务: T-20261126-010（实现）
- 类型: game-demo（QA 验收）
- 目标: 独立验收风格化海洋：波浪/色阶/泡沫/高光、鼠标涟漪/点击交互、相机、性能、console、smoke；对照参考视频
- 交付: `godot-stylized-ocean-v2/docs/qa-T-20261126-011.md`；PASS/REJECT + 可复现证据
- 约束: 不改美术/实现；1280×720/1920×1080 真实 GPU
- 指派: game-qa-lead worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261126-011/result.md
- 结论: **REJECT（视觉）**；功能/交互/性能/回归/资产 PASS。P0-1 太阳高光在 720/1080 不可见（水面 0 个 >0.8 亮斑）；P0-2 礁石泡沫环过亮过完整（白色甜甜圈/平板光晕）；P1 泡沫蕾丝/焦散/帆船；P2 文档默认值漂移。证据与复现命令见报告。
- 后续: T-20261126-012 独立美术复评 → **REJECT 6.2/10**（同两项 P0；新增 P1 浅水色/泡沫带/拖尾/岸线样条不可见）；见 `godot-stylized-ocean-v2/docs/art-review-final-T-20261126-012.md`

## T-20261126-010 · 复刻《风格化海洋第二版》交互水景
- 来源: 飞书消息（B 站《风格化海洋第二版》，https://b23.tv/WCH7Sow，2026-11-26，31s，1920×1080，UP TechFusion；简介：改版了之前的风格化海洋交互）
- 类型: game-demo（3D 风格化海洋 / 交互水景）
- 目标: 复刻视频的风格化海洋与交互：Gerstner/多层波浪、深度色阶、浪尖/岸边泡沫、卡通高光/菲涅尔、天空/岛屿/小船，以及鼠标涟漪/点击落石/扰动交互
- 交付: `godot-stylized-ocean-v2/` 可运行项目；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU 验证
- 约束: 原创低模/贴图/代码，不复制视频/原作者素材；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+；不做重型流体模拟
- 指派: game-artist worker（dispatcher；视觉主导，QA/复评独立）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261126-010/result.md
- 备注: 视觉主导；水面/岛屿/道具/涟漪/落石/雨/昼夜/中文 UI 全部实现；真实阴影关闭（GL Compat 下方向光不稳定），使用手绘方向光 + 软接触阴影；夜/雨/调试视图齐全。交接 T-20261126-011（QA）、T-20261126-012（美术独立复评）
- 后续: T-20261126-021 海岛-水交接优化 → T-20261126-011 QA → T-20261126-012 美术复评

## T-20261126-008 · 复刻 3D 像素水面与鱼（t3ssel8r 风格）
- 来源: 飞书消息（B 站《做了水和鱼》，https://b23.tv/fnj2fKz，2026-11-26，49s，UP 迷茫Mmang_；简介：3D 像素渲染，借鉴 t3ssel8r，主要使用 GPT-6 编程）
- 类型: game-demo（3D 像素渲染 / 水面 / 鱼群）
- 目标: 复刻视频的 3D 像素水景：低分辨率 RT + 最近邻放大、色彩量化/抖动/描边、风格化水面（深浅色阶/折射/泡沫/焦散/波纹）与原创低多边形鱼群游动
- 交付: `godot-3d-pixel-water-fish/` 可运行项目；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU 验证
- 约束: 原创低模/贴图/代码，不复制 t3ssel8r/原作者素材或代码；Godot 4.6 GL Compatibility（若需换渲染器须说明），1280×720/1920×1080 显示，Intel 30fps+；不用付费资产
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261126-008/result.md
- 后续: T-20261126-018 渲染异常修复 → T-20261126-019 鱼/场景美术 → T-20261126-020 独立复评

## T-20261126-007 · 水面视觉整改独立复评（T-001 follow-up）
- 线程: T-20261126-001（水面 Shader）
- 父任务: T-20261126-006（QA）
- 类型: game-demo（美术复评）
- 目标: 对整改后的水面 demo 做独立复评：P0/P1 是否关闭、是否达到参考视频的视觉语言、是否可外放
- 交付: `godot-water-shader/docs/art-review-final-T-20261126-007.md`；pass/reject + 证据
- 约束: 不改代码/资产；在 1280×720 与 1920×1080 目标尺寸审查；对照 T-20261126-004 brief
- 指派: game-art-director worker（dispatcher）
- 状态: queued

## T-20261126-006 · 水面视觉整改 QA 验收（T-001 follow-up）
- 线程: T-20261126-001（水面 Shader）
- 父任务: T-20261126-005（整改）
- 类型: game-demo（QA 验收）
- 目标: 独立验收整改后水面 demo：P0/P1 关闭情况、海/河/湖/桥/雨积水回归、真实 GPU FPS/console、smoke
- 交付: `godot-water-shader/docs/qa-T-20261126-006.md`；放行/打回 + 可复现证据
- 约束: 不改美术方向/实现；only 验收；1280×720/1920×1080
- 指派: game-qa-lead worker（dispatcher）
- 状态: failed

## T-20261126-005 · 按 brief 整改水面 Demo 视觉（T-001 follow-up）
- 线程: T-20261126-001（水面 Shader）
- 父任务: T-20261126-004（视觉诊断 brief）
- 类型: game-demo（美术实现 / 水面视觉）
- 目标: 按 art-review 的 P0/P1 整改 `godot-water-shader/`：水深色阶/透明沙底、焦散、双波前白沫、湿沙岸线、反射/高光、场景美术与光感，去掉“调试线”观感；保留 16px mask/8 邻域/BFS/单 shader 管线
- 交付: 更新项目；before/after 截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU；commit_paths `godot-water-shader/` + 计划文件
- 约束: 原创素材；不复制视频/Unity 素材；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+；不新增额外相机/Viewport
- 指派: game-artist worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261126-005/result.md

## T-20261126-004 · 水面 Demo 视觉诊断与 P0–P2 整改 brief（T-001 follow-up）
- 线程: T-20261126-001（水面 Shader）
- 父任务: T-20261126-001（done）
- 类型: game-demo（美术评审）
- 目标: 在目标显示尺寸审查当前水面 demo（截图/GIF/实机），量化“效果差”的维度，产出带证据与参数的 P0–P2 整改 brief
- 交付: `godot-water-shader/docs/art-review-T-20261126-004.md` + 标注图；不改代码/资产
- 约束: 对照参考视频帧只提取视觉语言，不复制素材；fail-closed 验收口径
- 指派: game-art-director worker（dispatcher）
- 状态: done

## T-20261126-002 · 复刻 2D 太阳/月亮动态影子（零额外灯光）
- 来源: 飞书消息（B 站《2D游戏太阳和月亮影子怎么做？零额外灯光源码拆解》，https://b23.tv/2btzuwT，2026-11-26，3:28，UP 小武同学贼下饭）
- 类型: game-demo（2D 像素光照 / 动态影子）
- 目标: 复刻零额外灯光的日月接力影子：太阳/月亮沿同一南侧天空东升西落 → 3 个全局 Shader 向量 → 顶点坍缩零叠黑地面影 + 单通道 RHalf 2.5D 高度遮挡图 + 60% 软膝限长；夜景暖黄路灯与冷蓝月影共存
- 交付: `godot-sun-moon-shadows/` 可运行项目；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU 验证
- 约束: 原创像素场景/素材，不复制 Unity/C# 源码或视频素材；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+；不依赖逐物 Light2D/内置 2D 阴影组件
- 指派: game-engineer worker（dispatcher）
- 状态: done

## T-20261126-001 · 复刻 2D 海/河/湖共用 1 个水面 Shader（零额外网格）
- 来源: 飞书消息（B 站《2D游戏海河湖共用1个水面Shader？零额外网格源码拆解》，https://b23.tv/KYEA6ng，2026-11-26，3:54）
- 类型: game-demo（2D 水面 Shader / 程序化水深场）
- 目标: 复刻一套水面方案：手绘岸线 16px 抠图 → 2-Pass 8 邻域水深 → 零分配 BFS 区分海/河/湖 → 单一 Shader 表现浅滩/焦散/双波前白沫/桥面裁切/雨积水
- 交付: `godot-water-shader/` 可运行项目；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU 验证
- 约束: 原创像素场景/素材，不复制 Unity/C# 源码或视频素材；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+；不额外建水面网格
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 后续: T-20261126-004 视觉诊断 → T-20261126-005 整改 → T-20261126-006 QA → T-20261126-007 独立复评

## T-20261125-013 · 复刻 Godot 法线贴图精灵光照教程
- 来源: 飞书消息（B 站《Godot 法线贴图：实现精灵光照效果》，https://b23.tv/3eSeHcH，2026-11-25，4:16）
- 类型: game-demo（2D 精灵光照 / 法线贴图）
- 目标: 按教程复刻 2D 精灵法线贴图光照：法线生成/导入、方向/点光、漫反射/高光、法线调试与前后对比
- 交付: `godot-sprite-normal-light/` 可运行项目；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU 验证
- 约束: 原创精灵/法线/场景，不复制教程/原作素材；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+
- 指派: game-engineer worker（dispatcher）
- 状态: done

## T-20261125-012 · 复刻 LDtk 式 2D 关卡编辑器（Godot 工具）
- 来源: 飞书消息（B 站《免费开源！3 分钟认识 2D 关卡编辑器 LDtk》，https://b23.tv/SpeXw3f，2026-11-25，3:04）
- 类型: game-demo（2D 关卡编辑器 / 工具）
- 目标: 复刻 LDtk 的核心工作流：画关卡结构 → 规则自动铺砖 → 放置出生点/敌人/宝箱并配置属性 → 保存/加载 → 预览
- 交付: `godot-level-editor/` 可运行 Godot 4.6 编辑器 demo；JSON schema + 保存/加载；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU 验证
- 约束: 原创瓦片/UI/代码，不复制 LDtk 品牌/素材/源码；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+；不做完整 LDtk 克隆，只做核心 MVP
- 指派: game-engineer worker（dispatcher）
- 状态: done

## T-20261125-010 · 复刻《八方旅人》式 2D 像素光影 + 移轴景深
- 来源: 飞书消息（B 站《2d游戏怎么做出像八方旅人一样的质感？我教你！》，https://b23.tv/LXVeIZQ，2026-11-25，3:19）
- 类型: game-demo（2D 像素光照 / 屏幕后处理）
- 目标: 复刻 2D 像素“微缩沙盘”质感：实时 2D 光照/长影 + 不依赖 3D 深度缓冲的移轴景深/双环散景 + UI 不糊
- 交付: `godot-hd2d/` 可运行项目；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU 验证
- 约束: 原创像素场景/素材，不复制 Unity/C# 源码或视频素材；不复制八方旅人/SE 的素材/UI/品牌；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+
- 指派: game-engineer worker（dispatcher）
- 状态: done

## T-20261125-009 · 复刻 feralui 风格治愈场景（AI 游戏场景 / 微动画）
- 来源: 飞书消息（B 站《有人用 ai 搞的一个游戏 feralui 的场景，感觉非常不错，转发分享下》，https://b23.tv/towtE2d，2026-11-25，1:11）
- 类型: game-demo（3D/2.5D 场景 / 治愈系微动画）
- 目标: 按视频画面复刻一个治愈、微动画到位的原创场景 vertical slice：构图/配色/光照/环境动画/可交互小物件；不依赖 3A 后处理
- 交付: `godot-feralui-scene/` 可运行项目；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU 验证
- 约束: 不复制 feralui/X 作者/视频的角色/场景/UI/素材/品牌；原创低模/程序化资产；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261125-009/result.md
- 验收: smoke 85/85 + `FERALUI_SCENE_SMOKE_OK`；真实 GPU console 0 ERROR/WARNING；Intel HD 720p 夜 42fps / 1080p 窗口 30fps（median，HUD 可见；FPS gate 同时通过）

## T-20261125-008 · 复刻 2D 像素法线受光 + 零额外相机水面夜景反射
- 来源: 飞书消息（B 站《硬核源码拆解｜拒绝塑料贴纸感！单人手搓 Unity 2D 像素法线受光 + 零额外相机水面夜景反射》，https://b23.tv/XKbRSNA，2026-11-25，2:52）
- 类型: game-demo（2D 像素光照 / 水面反射）
- 目标: 复刻 2D 像素法线受光与夜景水面反射：法线正交受光、沿脚底锚点翻折的单 Mesh 合批倒影、round() 像素级水波；不额外开相机/Viewport
- 交付: `godot-pixel-normal-water/` 可运行项目；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU 验证
- 约束: 原创像素场景/素材，不复制 Unity/C# 源码或视频素材；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+；单相机
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261125-008/result.md

## T-20261125-007 · 复刻 2D 像素樱花树动态日照（三角函数/无 3D 灯光）
- 来源: 飞书消息（B 站《不靠3D灯光！用初中三角函数在Unity里手搓2D像素樱花树动态日照》，https://b23.tv/6AKhuqE，2026-11-25，1:31）
- 类型: game-demo（2D 像素光照 / 投影）
- 目标: 用 Godot 4.6 + GDScript/shader 复刻 08:00–17:00 的 2D 像素日照闭环：太阳方位/高度角、全局受光同步、树冠+树干两段式地面投影、影长按树高/tan 计算并封顶
- 交付: `godot-sakura-sunlight/` 可运行项目；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU 验证
- 约束: 原创像素场景/素材，不复制 Unity/C# 源码和视频素材；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+；不用 3D 灯光
- 指派: game-engineer worker（dispatcher）
- 状态: done

## T-20261125-005 · 复刻《Memoria Wake》式等轴类魂银河城（雨伞弹反）Vertical Slice
- 来源: 飞书消息（B 站《雨伞弹反等轴类魂银河城！〈Memoria Wake〉…》，https://b23.tv/PIPvgWM，2026-11-25，57s 预告）
- 类型: game-demo（等轴 3D 动作 / 类魂 / 银河城）
- 目标: 复刻核心体验：等轴视角、武器化雨伞攻防/精准弹反、闪避、精力/回血取舍、敌人预警、检查点、遗物能力开门、记忆碎片；做一段原创梦境关卡
- 交付: `godot-dream-parry/` 可运行 vertical slice；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU 验证
- 约束: 原创名称/角色/场景/素材；不复制《Memoria Wake》/Team Crescendo 的角色/UI/素材/剧情/音乐/品牌；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+
- 指派: game-engineer worker（dispatcher）
- 状态: done

## T-20261125-003 · 续跑波次生存 Vertical Slice（T-039 重试）
- 线程: T-20261121-038（波次进攻）
- 父任务: T-20261121-039（failed）
- 类型: game-demo（Godot 波次生存）
- 目标: 复用 `godot-wave-defense/` 半成品，补齐 8 波/5 敌型/2 塔/三选一/胜负/分数与验证后入库
- 交付: 可运行 `godot-wave-defense/`；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU；git 提交
- 约束: 只复刻抽象机制，不复制《奔奔王国》/Kingshot 角色/UI/素材；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+
- 指派: game-engineer worker（dispatcher）
- 状态: done

## T-20261125-004 · 复刻 Unity 雨天积水（Godot 2D 像素雨/水洼）
- 来源: 飞书消息（B 站《unity中怎么做出雨天积水？我教你！》，https://b23.tv/lJa7W9c，2026-11-25，3:16）
- 类型: game-demo（2D 像素 VFX / 雨与水洼）
- 目标: 按视频复刻 2D 像素雨景：360 渐变雨丝、72 双环涟漪、22s 自然积水/75s 渗干、树木与暖灯倒影、低洼盆地噪声 + 灯柱积水规则；不用粒子系统，尽量少 draw call
- 交付: `godot-rain-puddles/` 可运行项目；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU 验证
- 约束: 原创像素场景/素材，不复制 Unity/视频素材；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+；2D；不用粒子系统
- 指派: game-engineer worker（dispatcher）
- 状态: done

## T-20261125-002 · 《青岚杯》真实感汽车 Tripo 重建（T-001 follow-up）
- 来源: 飞书消息（2026-11-25，“真实感汽车”）
- 线程: T-20261124-004（GPT-6 + Hyper3D 3D 游戏）
- 父任务: T-20261125-001（done；当前卡丁车为 P2 低模，余额 65）
- 类型: game-demo（写实 3D 资产 / 整合）
- 目标: 用 Tripo H3.1 生成原创、无品牌的真实感汽车，替换现有 P2 卡丁车车体，保留玩法/性能
- 交付: 更新 `godot-ai-3d-game/`；H3.1 车体 GLB + 贴图 + source/credits；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU 验证
- 约束: 预算 **65 credits 上限**；H3.1 detailed/PBR + face_limit 按 dry-run 选；原创无品牌参考图；不做真实车标/照片；减面/优化后 Intel 30fps+；不改玩法/相机
- 指派: game-engineer worker（dispatcher）
- 状态: done
- depends_on: T-20261125-001

## T-20261125-001 · 用 Tripo 重建《青岚杯》赛车资产（T-004 follow-up）
- 来源: 飞书消息（2026-11-25，“用tripo建模”，针对 T-20261124-004 卡丁车 demo）
- 线程: T-20261124-004（GPT-6 + Hyper3D 3D 游戏）
- 父任务: T-20261124-004（done）
- 类型: game-demo（AI 3D 资产 / 整合）
- 目标: 用 Tripo 生成原创卡丁车/地标等资产，替换程序化/CC0 视觉并保持现有赛车玩法与性能
- 交付: 更新 `godot-ai-3d-game/`；Tripo GLB + 来源/credits/许可；截图/GIF/MP4；README/TECH/迭代记录/CREDITS 更新；smoke + 真实 GPU 验证
- 约束: Tripo 预算 ≤180 credits（当前 225）；`profile=cn` + 代理；原创参考图；不复制 Hyper3D/视频/原作素材；不改玩法/FPS 目标；Godot 4.6 GL Compatibility
- 指派: game-engineer worker（dispatcher）
- 状态: done
- depends_on: T-20261124-004

## T-20261124-005 · 雾效 Demo 追加角色与动态驱散（T-002 follow-up）
- 来源: 飞书消息（2026-11-24，“雾效期望追加角色模型并做交互，例如移动过程中雾效会变动驱散”）
- 线程: T-20261124-002（雾林大气 Demo）
- 父任务: T-20261124-002（done）
- 类型: game-demo（3D 场景交互 / 雾效）
- 目标: 给 `godot-fog-atmosphere/` 加可操控角色；角色移动时局部雾被推开/驱散，停下后平滑恢复，并带足迹/雾浪反馈
- 交付: 更新 `godot-fog-atmosphere/`；角色 idle/walk/run + 第三人称相机；雾局部清除 uniform/雾片淡出/粒子排斥/恢复；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU 验证
- 约束: 角色用原创/CC0（如仓库内 KayKit），不复制时之笛/任天堂素材；保留现有雾效与质量档；1280×720/1920×1080，Intel 30fps+；不改其他项目
- 指派: game-engineer worker（dispatcher）
- 状态: done
- depends_on: T-20261124-002
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261124-005/result.md
- 结论: 角色/动画/移动/碰撞/边界完成；局部清雾作用于可见雾片/贴地雾层/近身雾团/粒子/雾浪，雾片逐实例 alpha+推开、雾层 shader uniform、停下 1.6s 恢复；全局环境深度/高度雾无法逐像素本地修改，已在 TECH 如实声明。行走 720p 高质 36fps（昼）/37（夜），1080p 窗口 33fps；真实 GPU 0 SCRIPT ERROR

## T-20261124-004 · 复刻 GPT-6 + Hyper3D 3D 小游戏（AI 资产管线）
- 来源: 飞书消息（B 站《用GPT6+Hyper3D，轻松做3D游戏！》，https://b23.tv/ZLZFzlK，2026-11-24，2:49）
- 类型: game-demo（3D 小游戏 / AI 资产管线）
- 目标: 先抽帧识别视频实际做的 3D 游戏类型与流程，再用 Godot 4.6 复刻核心 loop；资产用 Hyper3D（若可用）或 Tripo/CC0 原创替代，记录 GPT-6+Hyper3D 工作流
- 交付: `godot-ai-3d-game/` 可运行 vertical slice；README/TECH/迭代记录/CREDITS（含 AI 资产来源/许可）；截图/GIF/MP4；smoke + 真实 GPU 验证
- 约束: 不复制视频/游戏素材/IP；原创名称/场景/UI；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+；Tripo 预算 ≤100 credits；不改其他项目
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261124-004/result.md
- 结论: 视频实际为第三人称单圈卡丁车竞速（非射击）；本项目做原创「风车原野 · 青岚杯」。Hyper3D 不可用且授权 Tripo key 来源为空，按允许路径使用 CC0/CC-BY Fox 驾驶员 + 全程序化车辆/赛道/场景，**0 Tripo credits**；差异已写入 `docs/TECH.md` 与 `assets/ai/README.md`

## T-20261124-003 · 复刻 Godot 弹幕教程（10 种弹幕 + Boss 时间轴）
- 来源: 飞书消息（B 站《Godot 弹幕怎么做？从一颗子弹到 10 种弹幕》，https://b23.tv/iCKBB0L，2026-11-24，2:52）
- 类型: game-demo（弹幕射击 / VFX）
- 目标: 按视频复刻子弹方向/速度 → 扇形/环形/追踪/分裂等 10 种弹幕，并用时间轴拼成一场有节奏的 Boss 战
- 交付: `godot-bullet-hell/` 可运行项目（玩家小判定、移动/聚焦、10 pattern、Boss 时间轴、暂停/重开、FPS）；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU 验证
- 约束: 原创弹幕/角色/UI，不复制视频或东方等 IP 素材；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+，1000+ 子弹稳定
- 指派: game-engineer worker（dispatcher）
- 状态: done

## T-20261124-002 · 复刻《时之笛重制版》雾气效果（Godot 大气/体积雾）
- 来源: 飞书消息（B 站《时之笛重制版雾气效果惊人》，https://b23.tv/hnY9Hrl，2026-11-24，13s）
- 类型: game-demo（3D 大气/雾效渲染）
- 目标: 按视频画面复刻“林间/神殿”雾气与光束氛围；在 Godot 4.6 用原创场景实现可调雾密度/高度/颜色、光束、粒子与昼夜
- 交付: `godot-fog-atmosphere/` 可运行项目；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU 验证
- 约束: 不复制时之笛/任天堂角色/场景/素材/Logo；原创低模场景；Godot 4.6 GL Compatibility（不支持真体积雾则用深度/高度雾+雾片+伪光束并注明）；1280×720/1920×1080，Intel 30fps+
- 指派: game-engineer worker（dispatcher）
- 状态: done

## T-20261124-001 · 复刻《迷雾北境 / Bad North》式极简实时战术防守 Demo
- 来源: 飞书消息（B 站《1w＋93%好评！8年前的宝藏游戏出DLC了？》，https://b23.tv/ErQVkD3，2026-11-24；游戏《迷雾北境》= Bad North）
- 类型: game-demo（实时战术 / 防守 roguelite）
- 目标: 复刻核心循环：选队 → 岛屿布防 → 敌人登陆波次 → 兵种克制/地形/永久死亡 → 守屋；做原创资产的可玩 vertical slice
- 交付: `godot-island-defense/` 可运行项目（1–2 岛、3 兵种、3–5 波、房屋、永久死亡、胜负/重开、暂停/倍速）；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU 验证
- 约束: 只复刻抽象机制，不复制 Bad North 名称/角色/UI/素材/商标；原创或 CC0 低模；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+；确定性/可复现
- 指派: game-engineer worker（dispatcher）
- 状态: done

## T-20261123-002 · 鬼灭 P2 模型本地接入长安城动作 Demo（不入库）
- 来源: 飞书消息（2026-11-23，“用这个鬼灭的模型，在我的游戏 demo 里面去应用”）
- 类型: game-demo（本地角色接入 / 私有测试）
- 目标: 把已 rig 的 P2 鬼灭模型 + 现有动画接入 `godot-changan-action` 的本地副本，替换/增加玩家角色，跑通移动/攻击/舞蹈并出演示视频
- 交付: `/tmp/changan-tanjiro/` 本地可运行副本；截图/GIF/MP4；不提交仓库、不入库鬼灭模型/素材；实现/差异记录在 /tmp
- 约束: **仅本地私有**，鬼灭参考图/模型/渲染不入 repo、不商用、不再分发；不改仓库 `godot-changan-action/`；要入库必须换原创角色
- 指派: game-engineer worker（dispatcher）
- 状态: done

## T-20261121-042 · 雾港撤离玩法创新迭代（T-026 follow-up）
- 线程: T-20261121-026（雾港撤离）
- 父任务: T-20261121-026（done）
- 类型: game-demo（玩法创新）
- 目标: 用 T-033/034/035 的玩法创新框架，为雾港撤离提出 1–2 个可原型的新机制（不是换皮/堆功能），给评分、top brief、playtest 与 kill criteria
- 交付: `docs/design/fog-harbor-gameplay-iteration.md` + 一页 brief + taste 否决清单 + playtest 计划 + 截图；不改游戏代码
- 约束: 原创；参考抽象结构不复制 IP；必须多方案/五项评分/可证伪假设；不自我批准
- 指派: game-designer worker（dispatcher）
- 状态: done
- 后续: 红队评审 / 原型实现

## T-20261121-043 · 长安城动作游戏美术评审（T-025 follow-up）
- 线程: T-20261121-024（长安城动作游戏）
- 父任务: T-20261121-025（done）
- 类型: game-demo（独立美术评审）
- 目标: 按 1920×1080 + 25% 独立评审 godot-changan-action 的构图/角色/场景/UI/VFX/一致性，给 P0–P2 与 verdict
- 交付: `docs/art-review/changan-action-review.md` + 代表图；不改代码/资产；媒体
- 约束: 独立评审，不复用实现者自评；不复制原游戏素材；中文
- 指派: game-art-director worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261121-043/result.md
- 结论: 4.1/10；内部 CONCERNS，外放 REJECT；P0=剪影/阵营、夜景明度/材质、相机/反馈，P1=HUD/对比、唐风身份/展示物料
- 后续: game-artist 按 P0→P1 整改；Art Director 独立复评后再签外放

## T-20261121-039 · 波次生存 Vertical Slice（T-038 follow-up）
- 线程: T-20261121-038（波次进攻拆解 → 实现，跨类型 follow-up）
- 父任务: T-20261121-038；依赖: T-20261121-038（done + Git 发布）
- 类型: game-demo（Godot 波次生存）
- 目标: 按 T-038 brief 实现单场地 8 波 vertical slice：领主走位+自动攻击、固定塔位建塔/修墙、引怪、5 敌型（含 Boss）、2 塔、2–3 次三选一、失败/重开/分数
- 交付: `godot-wave-defense/` 可运行项目；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU 验证；原创资产/IP 边界
- 约束: 只复刻抽象机制，不复制《奔奔王国》/Kingshot 角色/UI/素材/商标；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+；确定性/可复现
- 指派: game-engineer worker（dispatcher）
- 状态: failed
- depends_on: T-20261121-038
- 后续: T-20261125-003（重试）

## T-20261121-037 · 复刻 Godot Particles 魔法发射特效教程
- 来源: 飞书消息（B 站《中配：Godot Particles 魔法发射特效教程！》，https://b23.tv/9gCDB4E，2026-11-21，21:21）
- 类型: game-demo（Godot VFX）
- 目标: 按视频教程复刻魔法发射特效：蓄力/发射/拖尾/命中/光效/粒子节奏；做成可交互 Godot 4.6 demo
- 交付: `godot-magic-vfx/` 可运行项目；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU 验证
- 约束: 原创粒子/材质/贴图，不复制视频素材；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+；粒子预算/清理；不改其他项目
- 指派: game-artist worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261121-037/result.md

## T-20261121-034 · Game Designer 玩法创新能力建设（T-033 follow-up）
- 线程: T-20261121-033（玩法创新研究 → 能力建设，跨类型 follow-up）
- 父任务: T-20261121-033；依赖: T-20261121-033（done + Git 发布）
- 类型: game-demo（设计能力 / agent tooling）
- 目标: 把玩法创新方法接进 game-designer：更新 agent + skill + 模板，产出 20 个 idea seeds、评分、top 3 一页 brief 与 playtest 计划
- 交付: `.claude/agents/game-designer.md`、`.claude/skills/gameplay-innovation/SKILL.md`、`docs/design/gameplay-innovation-portfolio.md`、`docs/templates/` + 截图；不改游戏代码
- 约束: 原创；评分可复现；必须有多方案/否决清单/kill criteria；不复制 IP；不接受实现者自评
- 指派: game-designer worker（dispatcher）
- 状态: done
- depends_on: T-20261121-033
- 后续: T-20261121-035（红队评审）

## T-20261121-035 · 玩法创新方案红队评审（T-034 follow-up）
- 线程: T-20261121-033（玩法创新能力）
- 父任务: T-20261121-034；依赖: T-20261121-034（done + Git 发布）
- 类型: game-demo（对抗评审）
- 目标: 独立攻击 T-034 的方法与 top 3：是否只是换皮/堆功能、决策深度/可教性/可行性/受众，给 kill/iterate 建议
- 交付: `docs/design/gameplay-innovation-red-team.md`（证据/评分/verdict/下一轮问题）+ 代表图；不改代码/agent
- 约束: 独立红队，不看实现者自评；可查证案例；不复制 IP；中文
- 指派: game-red-team worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261121-035/result.md
- depends_on: T-20261121-034

## T-20261121-029 · 美术 Agent Blender 二次元角色能力探针
- 来源: 飞书消息（2026-11-21，“探索当前美术 Agent 是否具备用 Blender 建模二次元可爱女性角色+贴图的能力”）
- 类型: game-demo（Agent 能力探针）
- 目标: 实际用 Blender 建一个原创可爱二次元女性角色（含贴图/基础绑定/GLB）并渲染，验证当前 agent 与本机管线到底能做什么、卡在哪
- 交付: `docs/agent-capabilities/blender-anime-probe.md`（能力/步骤/瓶颈/差距）+ `agent-probes/blender-anime-girl/`（blend/GLB/渲染/脚本）+ 媒体；不改 agent 定义
- 约束: 原创角色，不复制原神/任何 IP；Blender 3.4.1/4.2.9；时间盒 1–2h；如实记录失败；不用付费资产
- 建模管线: 原创参考图 → Tripo 图生 3D → Blender 清理/重拓扑/绑骨/贴图/toon → GLB/VRM（用户 2026-11-21 指定）
- 指派: game-artist worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261121-029/result.md
- 后续: T-20261121-031（能力建设）

## T-20261121-031 · 美术 Agent Blender 二次元能力建设（T-029 follow-up）
- 线程: T-20261121-029（Blender 二次元能力）
- 父任务: T-20261121-029；依赖: T-20261121-029 + T-20261121-030
- 类型: game-demo（Agent tooling / skill）
- 目标: 按探针与调研补齐 Blender 二次元角色管线：可复用 toolkit + skill + agent prompt + v0.1 样片；形成可持续迭代的验收门
- 交付: `tools/blender_anime/`；更新 `.claude/agents/game-artist.md`；`docs/agent-capabilities/blender-anime-skill.md`；`agent-probes/blender-anime-girl/v0.1/`；`BLENDER_ANIME_OK`；渲染/媒体
- 约束: 原创；保留 agent 角色边界；不复制 IP/付费资产；只改工具/skill/文档；真实可跑
- 管线: Tripo 初模 → Blender 清理/重拓扑/绑骨/toon → GLB；工具从 `TRIPO_API_KEY` 读 key（用户 2026-11-21 指定）
- 指派: game-artist worker（dispatcher）
- 状态: failed
- depends_on: T-20261121-029, T-20261121-030

## T-20261121-026 · 复刻《雾港撤离》式俯视角搜打撤 Demo
- 来源: 飞书消息（今日头条视频《GPT-6上线后，没有游戏经验的我做出了第二个游戏 GPT-6 Astra…》，https://m.toutiao.com/is/cYC_w2DNGpQ/，2026-11-21）
- 类型: game-demo（2D 俯视角 / 搜打撤）
- 目标: 复刻公开描述的核心循环：雾港地图搜箱/射击 → 背包管理 → 撤离带出物资 → 入库/升级；死亡丢失当局背包，仓库与升级保留
- 交付: `godot-fog-harbor/` 可运行 Godot 4.6 demo（1 张地图、3 敌型、8 类战利品、6×4 背包、撤离/死亡结算、仓库/3 项升级、存读）；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU 验证
- 约束: 只复刻玩法/体验，不复制原作者游戏名/角色/素材/UI；用原创名称与资产；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+；可复用 `godot-inventory-ui/` 的数据 schema/九宫格思路（若已稳定）
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 后续: 视效果补美术评审/QA

## T-20261121-024 · 复刻 Opus 5.5 长安城动作游戏 · 设计规格（Game Designer）
- 来源: 飞书消息（今日头条视频《太疯狂了！用 Opus 5.5 做了一款有完整剧情的动作游戏，只花了一天》，https://m.toutiao.com/is/okzTCC-hX6g/，2026-11-21）
- 类型: game-demo（设计/拆解）
- 目标: 基于原帖/报道定义原创致敬版 vertical slice 的玩法、战斗、剧情、关卡、MVP/优先级与验收；不复刻原作者角色/素材/品牌
- 交付: `docs/design/changan-action-remake-spec.md` + 一页核心循环/优先级图（SVG/PNG）+ 媒体；来源表
- 约束: 只设计不改代码/资产；区分作者自述与已验证事实；原创角色/故事；面向 Godot 4.6 GL Compatibility / Intel HD；不复制原游戏素材
- 资产策略: 原创参考图 → Tripo → Blender 清理/绑骨/toon → GLB（用户 2026-11-21 指定）
- 指派: game-designer worker（dispatcher）
- 状态: done
- 后续: T-20261121-025（实现）

## T-20261121-025 · 复刻 Opus 5.5 长安城动作游戏 · 可玩 Vertical Slice（T-024 follow-up）
- 线程: T-20261121-024（长安城动作游戏）
- 父任务: T-20261121-024；依赖: T-20261121-024（done + Git 发布）
- 类型: game-demo（3D 动作）
- 目标: 按 T-024 规格实现 3D 第三人称动作 vertical slice：长安风夜街、1 可玩角色、2–3 敌人 archetype、刺拳/踢击/翻滚/击倒/起身、短剧情与 Boss/结算
- 交付: `godot-changan-action/` 可运行项目；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU 验证；原创资产/许可合规
- 约束: 只复刻玩法/体验，不复制原作者角色/名字/素材/品牌；优先复用仓库内原创系统与资产；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+；确定性/可复现
- 资产管线: 原创参考图 → Tripo 图生 3D → Blender 清理/绑骨/toon → GLB（用户 2026-11-21 指定）
- 指派: game-engineer worker（dispatcher）
- 状态: done
- depends_on: T-20261121-024

## T-20261121-023 · 复刻 PixelFX 像素特效（挥剑/火球/冰冻/捡金币）Godot Demo
- 来源: 飞书消息（今日头条视频《做像素游戏，这些特效直接用 挥剑、火球、冰冻、捡金币，PixelFX》，https://m.toutiao.com/is/Mknvnb6nf9U/，2026-11-21）
- 类型: game-demo（2D 像素 VFX）
- 目标: 用 PixelFX（MIT）导出/复用四类特效，在 Godot 4.6 做可交互像素特效 playground：挥剑、火球、冰冻、捡金币；触发/速度/清理/计分
- 交付: `godot-pixel-vfx/` 可运行项目；4 组特效 sprite sheet + JSON；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU 验证；MIT 许可与来源
- 约束: 仅使用 PixelFX（MIT）与原创场景/角色/UI；不复制其他游戏素材；字体若单独授权则不打包；1280×720/1920×1080，GL Compatibility，Intel 30fps+；像素完美（nearest/无 AA）
- 指派: game-artist worker（dispatcher）
- 状态: done

## T-20261121-021 · Godot 程序化地图生成优秀案例复刻（T-020 follow-up）
- 来源: 飞书消息（2026-11-21，“godot在程序化地图生成这块有哪些技术方案，以及优秀效果案例然后复刻”）
- 线程: T-20261121-020（调研 → 实现，跨类型 follow-up）
- 父任务: T-20261121-020；依赖: T-20261121-020（done + Git 发布）
- 类型: game-demo（程序化生成/案例复刻）
- 目标: 按调研 brief 在 Godot 4.6 复刻 2–3 个优秀程序化地图效果（统一查看器：种子/算法切换/步进/调试叠加/统计），视觉质量优先
- 交付: `godot-proc-map/` 可运行项目；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU 验证；原创资产/许可合规
- 约束: 只复刻算法与视觉语言，不复制案例素材/品牌；Godot 4.6 GL Compatibility，1280×720/1920×1080，Intel 30fps+；确定性种子；不改其他项目
- 指派: game-engineer worker（dispatcher）
- 状态: done
- depends_on: T-20261121-040（T-020 重试）
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261121-021/result.md
- 后续: `docs/godot-procgen-survey.md` §7.5 已写回；`docs/algorithm-demos-index.md` 已追加第 4 个 demo

## T-20261121-014 · 复刻《幻唐志》手游道具背包界面（Godot UI）
- 来源: 飞书消息（2026-11-21，“帮我用godot来复刻幻唐志手游的道具背包界面”）
- 类型: game-demo（Godot UI / 界面复刻）
- 目标: 按参考截图的布局/信息层级/交互，用原创素材在 Godot 4.6 复刻可交互道具背包：左侧人物装备盘 + 属性/货币，右侧分类/分页物品网格 + 详情/使用/整理
- 交付: `godot-inventory-ui/` 可运行项目；30–40 件示例道具数据；中文 UI；交互（切页/选中/悬停/使用/整理/筛选/丢弃确认/键鼠）；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke `INVENTORY_UI_SMOKE_OK`
- 约束: 只参考布局/配色/交互，**不复制幻唐志截图/图标/Logo/UI 素材**；原创面板/图标/背景；不用游戏名做品牌；1280×720 逻辑 + 1920×1080 截图，GL Compatibility，Intel 30fps+
- 指派: game-artist worker（dispatcher）
- 状态: done
- 后续: T-20261121-015（1:1 复刻校正，等本任务完成后启动）

## T-20261121-015 · 背包界面 1:1 复刻校正（T-014 follow-up）
- 来源: 飞书消息（2026-11-21，“注意是尽量做到1比1复刻”）
- 线程: T-20261121-014（幻唐志背包界面）
- 父任务: T-20261121-014；依赖: T-20261121-014（done + Git 发布）
- 类型: game-demo（UI 保真度校正）
- 目标: 在 T-014 可交互版本上做 1:1 校正：量参考图归一化坐标/尺寸/色值，逐项对齐面板边界、左右分区、装备槽、页签、物品网格、属性/货币行与字号；交互/信息层级同步
- 交付: 更新 `godot-inventory-ui/`；`docs/fidelity-1to1.md`（参考 vs 实现测量表、误差、例外）；同尺寸对照图（参考图不入库）；新截图/GIF/MP4；smoke 通过
- 约束: 1:1 指布局/比例/配色/交互；**不复制参考截图/图标/Logo/受版权素材**，用原创重绘；不用幻唐志品牌；不改其他项目
- 指派: game-artist worker（dispatcher）
- 状态: done
- depends_on: T-20261121-014
- 后续: T-20261121-017（开发文档 + 跨引擎资产包）

## T-20261121-017 · 背包界面开发文档 + 跨引擎资产包（T-015 follow-up）
- 线程: T-20261121-014（幻唐志背包界面）
- 父任务: T-20261121-015；依赖: T-20261121-015（done + Git 发布）
- 类型: docs-research
- 目标: 沉淀开发文档与技术原理；导出引擎无关的 UI 规格/资产清单，方便在 Unity/Unreal/Three.js 等引擎复刻
- 交付: `godot-inventory-ui/docs/DEVELOPMENT.md`（节点树/状态机/数据 schema/动效）、`CROSS_ENGINE.md`（四层拆分/映射表/移植契约/验收清单）、`PORTABLE_ASSETS.md`（九宫格/图标/色板/命名/许可）、`export/ui_layout.json`、`export/asset_manifest.json` + 截图
- 约束: 只读项目/资产，不改 UI 行为；原创素材；参考图不入库；不得复制幻唐志素材/Logo
- 指派: general-purpose worker（dispatcher）
- 状态: done
- depends_on: T-20261121-015

## T-20261121-013 · 复刻 Duelyst 式卡牌战棋（CC0 资产）可玩 Vertical Slice
- 来源: 飞书消息（微信公众号文章《服务器关停两年后，公司把整个游戏的代码美术用CC0全送给人类》，https://mp.weixin.qq.com/s/XY3uZmsJEiZy3sZ4MS0YyA，2026-11-21）
- 类型: game-demo（卡牌 + 战棋）
- 目标: 复刻 Duelyst 的核心：9×5 棋盘上的卡牌+走位对战、双将军、法力/手牌/随从、移动/攻击/射程、简单 AI；使用 CC0 开源资产做可玩 vertical slice
- 交付: `godot-card-tactics/` Godot 4.6 可玩项目；CC0 资产子集 + LICENSE/SOURCE；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke `CARD_TACTICS_SMOKE_OK` + 真实 GPU 验证
- 约束: 资产来自 open-duelyst（CC0 1.0），保留许可与来源；**不使用 Duelyst 名称/Logo 作为游戏品牌**（商标不在 CC0 内），用原创标题/UI；不复制 Duelyst II/Steam 素材；原创 GDScript 实现；不改其他项目
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261121-013/result.md
- 后续: T-20261121-016（开发文档+跨引擎资产）、T-20261121-018（独立美术评审）→ T-20261121-019（美术整改）

## T-20261121-018 · 格间牌战独立美术评审（T-013 follow-up）
- 线程: T-20261121-013（Duelyst 式卡牌战棋）
- 父任务: T-20261121-013；依赖: T-20261121-013（done + Git 发布）
- 类型: game-demo（独立美术评审）
- 目标: 按 target 尺寸与 25% 缩略独立评审卡面可读性、棋盘/单位对比与层级、UI 信息结构、字体/间距、VFX、风格一致性；给 P0–P2 参数与 verdict
- 交付: `docs/art-review/gridbound-art-review.md`（证据/分数/参数/APPROVE|CONCERNS|REJECT）+ 代表图；不改代码/资产；媒体
- 约束: 独立评审，不复用实现者自评；不改 `godot-card-tactics/`；CC0 资产与 Duelyst 商标边界按 CREDITS
- 指派: game-art-director worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261121-018/result.md
- 结论: 内部可玩成立；外放门槛 7.0 未达。P0=①单位/格面明度与阵营识别（9/11 单位中位对比 <3:1）②手牌 8px/亮斑 1.62–4.22:1/悬停裁切与提示遮挡 ③高亮层级（青移动 ΔL*+24.4 vs 红攻击 0.0）；P1=回合横幅状态文案、HUD 重复/调试词、VFX 时长与命中帧。T-019 按此 brief 整改。
- depends_on: T-20261121-013

## T-20261121-019 · 格间牌战美术整改（T-018 follow-up）
- 线程: T-20261121-013（Duelyst 式卡牌战棋）
- 父任务: T-20261121-018；依赖: T-20261121-018（done + Git 发布）
- 类型: game-demo（美术实现）
- 目标: 按 T-018 评审 brief 落地 P0 + 优先 P1：卡面层级/字号/对比、棋盘与单位可读性、UI 皮肤与间距、VFX；不改玩法/规则
- 交付: 更新 `godot-card-tactics/`；同机位 before/after（100%/25% + 命中帧）+ 指标 + GIF/MP4；README/TECH/迭代记录；媒体；smoke 通过
- 约束: 保留 CC0 资产与许可/来源；不引入版权素材；不使用 Duelyst 品牌；只改视觉/UI/VFX；保留规则与 AI
- 指派: game-artist worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261121-019/result.md
- 结论: P0-1 单位中位对比 2/11→11/11；P0-2 名称 1.83→10.20:1、描述 4.97→7.20:1、悬停 0 裁切；P0-3 攻击 ΔL* 0→+7.8（环+箭头+24%）、移动 +24.4→+13.5、选中改近白；P1-1 顶栏状态机/AI 手牌降亮/0 调试词；P1-2 凤火 1.10s、召唤 0.60s、命中白+红闪 0.13s。smoke 65 通过；FPS idle 85/action 51（load 10–24）。仍不足：`<1.5:1` 占比 2/11、系统字体未内置、未做 5 人盲测、悬停详情面板未实现。
- depends_on: T-20261121-018

## T-20261121-016 · Duelyst 复刻开发文档 + 跨引擎资产包（T-013 follow-up）
- 线程: T-20261121-013（Duelyst 式卡牌战棋）
- 父任务: T-20261121-013；依赖: T-20261121-013（done + Git 发布）
- 类型: docs-research
- 目标: 沉淀规则/状态机/AI/资产管线文档，导出引擎无关的资产 manifest 与图集切片工具，支持 Unity/Unreal/Three.js 复刻
- 交付: `godot-card-tactics/docs/DEVELOPMENT.md`、`CROSS_ENGINE.md`（四层拆分/映射表/移植契约/验收清单）、`PORTABLE_ASSETS.md`（图集 schema/帧名/锚点/许可）、`export/asset_manifest.json`、`export/cards.json`、`export/slice_atlas.py` + `export/README.md` + 联系表 `export/sample_contact_sheet.png`
- 约束: 只读代码/资产，不改玩法；CC0 许可与来源保留；不复制 Duelyst 商标/版权外素材
- 指派: general-purpose worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261121-016/result.md
- depends_on: T-20261121-013

## T-20261121-011 · Flow Field 审计级性能复测与优化消融（T-009 follow-up）
- 来源: 飞书消息（2026-11-21，“做好文档积累以及技术原理分析报告”，承接 T-009 性能讨论）
- 线程: T-20261121-009（Flow Field）
- 父任务: T-20261121-009（Flow Field 已发布；现有 19.7→31.5→47.0 为单次累计对比）
- 类型: game-demo（性能审计/工具）
- 目标: 补齐审计级数据：消融矩阵、5 轮采样、P50/P95/P99、worst/hitch、720p+1080p、引擎渲染计数；解释每项优化的独立贡献
- 交付: `godot-flowfield/tools/` 复测工具；`godot-flowfield/docs/perf/` 原始 CSV/JSON + REPORT.md + 对比图；smoke 无回归；媒体
- 约束: 不改主 demo 默认行为/视觉；只改 bench/工具；同 seed/地图；真实 GPU；报告写清方法与局限
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261121-011/result.md

## T-20261121-012 · Flow Field 技术原理报告 + 文档沉淀（T-009 follow-up）
- 来源: 飞书消息（2026-11-21，“做好文档积累以及技术原理分析报告”）
- 线程: T-20261121-009（Flow Field）
- 父任务: T-20261121-009；依赖: T-20261121-011（审计数据）
- 类型: docs-research
- 目标: Flow Field 深挖 + WFC/Steering/Flow Field 总览；用消融数据解释优化机制；经验写回原项目 docs；按四层拆分给出跨引擎映射与移植契约
- 交付: `godot-flowfield/docs/TECHNICAL_PRINCIPLES.md` + 单文件交互 HTML + 更新 `godot-flowfield/docs/TECH.md` §6 + `docs/algorithm-demos-index.md` + Godot/Unity/Unreal/Three.js 映射表/移植契约/验收清单 + 截图
- 约束: 只读代码/docs，不改游戏代码/资产；原创图表；来源与访问日期；区分公开事实/推断；结论先行；中文
- 指派: general-purpose worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261121-012/result.md
- depends_on: T-20261121-011

## T-20261121-009 · 续跑 Flow Field 流场寻路 Demo（T-008 重试）
- 来源: 飞书反馈（2026-11-21，“相关 demo 工程注意提交 git repo”；T-008 worker API 中断，遗留未完成的 `godot-flowfield/`）
- 父任务: T-20261121-008（failed，API Error: Connection closed mid-response）
- 类型: game-demo（AI 寻路算法复刻 · 续跑）
- 目标: 在现有 `godot-flowfield/` 半成品上续跑，完成 Flow Field demo 全部交付与验证，并确保工程提交入库
- 交付: 可运行 `godot-flowfield/`；README/TECH/迭代记录/CREDITS；smoke `FLOWFIELD_SMOKE_OK`；1920×1080 截图 ≥4 + 10s GIF/MP4；200/500/1000 智能体 FPS
- 约束: 不复制视频素材；Godot 4.6 GL Compatibility；不穿墙、流场单调、同地图可重复；commit_paths 必须包含 `godot-flowfield/`，完成后确认已在 git 历史中
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 后续: T-20261121-011（性能审计复测）、T-20261121-012（技术原理报告 + 文档沉淀）

## T-20261121-008 · 复刻 Flow Field 流场寻路群体寻路 Demo
- 来源: 飞书消息（B 站 BV12bzZY2EfA《〈群体寻路与避障〉Flow Field 流场寻路算法如何实现群体寻路》，3:53，2026-11-21）
- 类型: game-demo（AI 寻路算法复刻）
- 目标: 按视频实际内容复刻 Flow Field：代价场 → 积分场（Dijkstra）→ 流场方向；群体沿流场移动 + 局部避让；动态障碍/多目标；代价/积分/流向可视化
- 交付: `godot-flowfield/` 可运行 Godot 4.6 demo（地图/目标/障碍编辑、智能体数量、三视图切换、FPS）；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU 验证
- 约束: 原创场景/UI/名字，不复制视频素材；Godot 4.6 GL Compatibility，1280×720，Intel 30fps+；不穿墙、流场单调、同地图可重复；独立项目避免与 T-006 文件冲突
- 指派: game-engineer worker（dispatcher）
- 状态: failed

## T-20261121-007 · 材质与特效专项整改（Game Artist）
- 来源: 飞书消息（2026-11-21，“那就补充下材质和特效”，承接 T-20261121-004 外部对标 G1/G5）
- 父任务: T-20261121-004（对标：材质 3.5 / VFX 3.7，差两档+）
- 类型: game-demo（美术实现：材质/光照/VFX）
- 目标: 按对标 brief 落地 G1 材质/色阶管线 + G5 舞台光照/VFX；本轮不做 G2 动作、G3/G4 UI 重构
- 交付: 更新 `godot-paper-doll/`；同机位 before/after（100%/25%/640×360 命中帧）+ 指标（L* 分箱、阴影色相、墨占比、舞台层数、斩击 ROI）+ GIF/MP4；README/TECH/迭代记录；媒体
- 约束: 只改视觉层/材质/光照/VFX；保留 17 槽/8 向/4 动作/16 预设；不降 AA/超采样；原创素材；FPS 不回退；外部参考图不入库
- 指派: game-artist worker（dispatcher）
- 状态: done

## T-20261121-006 · 复刻《群体寻路与避障》Steering Behavior 可交互 Demo
- 来源: 飞书消息（B 站 BV1yCqfYuEh1《〈群体寻路与避障〉Steering Behavior 转向行为如何实现避障智能体》，4:03，2026-11-21）
- 类型: game-demo（AI/转向行为复刻）
- 目标: 按视频实际内容复刻 Steering Behaviors 群体移动与避障：seek/flee/arrive/pursue/evade/wander + separation/alignment/cohesion + 障碍物躲避/路径跟随；力向量与感知可视化
- 交付: `godot-steering/` 可运行 Godot 4.6 demo（行为开关/权重、智能体数量、场景预设、力/射线/邻居可视化、FPS）；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU 验证
- 约束: 原创场景/UI/名字，不复制视频素材；Godot 4.6 GL Compatibility，1280×720，Intel 30fps+；不穿墙、无 NaN/爆炸；不改其他项目
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261121-006/result.md

## T-20261121-005 · 复刻《地图随机生成》波函数坍缩（WFC）可交互 Demo
- 来源: 飞书消息（B 站 BV1Br421M7Vm《〈地图随机生成〉波函数坍缩算法是如何实现的》，4:50，2026-11-21）
- 类型: game-demo（程序化生成/算法复刻）
- 目标: 按视频实际内容复刻 WFC 地图生成：叠加态/熵/坍缩/约束传播/回溯，逐步可视化 + 固定种子复现
- 交付: `godot-wfc/` 可运行 Godot 4.6 demo（控制面板/步进/速度/种子/尺寸/算法视图）；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU 验证
- 约束: 原创瓦片/UI/名字，不复制视频素材；Godot 4.6 GL Compatibility，1280×720，Intel 30fps+；确定性种子；不改其他项目
- 指派: game-engineer worker（dispatcher）
- 状态: done

## T-20261121-004 · 外部参考对标 · 美术质量差距量化（Art Director）
- 来源: 飞书消息（2026-11-21，“美术去外部拿参考图对比看一下，究竟我们的美术质量差异有多大”）
- 类型: game-demo（美术对标/评估）
- 目标: 以 `godot-paper-doll/` 当前 build 为基准，选 3–4 款同品类/同风格外部参考，同尺寸并排对比，量化各维度差距（0–10 分 + 档位），给出 P0–P2 整改 brief
- 交付: `docs/art-review/external-benchmark.md`（参考清单+URL、评分表、差距结论、Top gaps、下一轮 brief）；2–3 张并排对比拼图（本地 /tmp，不入库）；媒体发送
- 约束: 外部素材仅本地分析、不入库/不再分发，记录来源与版权；不改代码/资产；目标尺寸 + 25% 缩略双尺度评审；评分必须带证据与参数
- 指派: game-art-director worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261121-004/result.md

## T-20261121-001 · 纸娃娃走路脚姿/滑步修复（Game Artist）
- 来源: 飞书反馈（2026-11-21，“走路的脚的那个姿势特别奇怪”）
- 父任务: T-20261120-012（独立复评 REJECT，R2-P0-2 walk 45.26px）
- 类型: game-demo（动画/美术实现）
- 目标: 修复 walk 支撑脚滑步与脚踝/脚掌姿势；`qa_motion_probe` 8 向 ≤2px；侧向 walk 可见不滑；不改玩法/其他 P0
- 交付: 更新 `godot-paper-doll/`；侧向 walk 截图/GIF + 探针输出；README/TECH/迭代记录；媒体
- 约束: 只改动画/视觉相关代码；保留 17 槽/8 向/4 动作/16 预设；原创；不做 QA/独立复评
- 指派: game-artist worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261121-001/result.md

## T-20261121-002 · 走路脚姿 QA 复验（QA Lead）
- 父任务: T-20261121-001；依赖: T-20261121-001（done + Git 已发布）
- 类型: game-demo（QA）
- 目标: 独立复验 walk 8 向支撑脚 ≤2px、脚姿可读、无回归；不改代码
- 交付: `docs/qa-review/paperdoll-walk-qa.md` + `walk_contact_strip`/侧向 GIF；媒体
- 约束: 只写 QA 证据；失败打回
- 指派: game-qa-lead worker
- 状态: done
- depends_on: T-20261121-001
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261121-002/result.md

## T-20261121-003 · 走路动画独立复评（Art Director）
- 父任务: T-20261121-002；依赖: T-20261121-002（done + Git 已发布）
- 类型: game-demo（独立复评）
- 目标: `game-art-director` 独立看侧向 walk/脚姿/接触；verdict；不改代码
- 交付: `docs/art-review/paperdoll-walk-review.md` + 代表图；FAIL 给下一轮 brief
- 约束: 独立评审；不实现
- 指派: game-art-director worker
- 状态: done
- depends_on: T-20261121-002
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261121-003/result.md

## T-20261120-013 · 纸娃娃策划设计方案（Game Designer）
- 来源: 飞书反馈（“缺了个策划提设计方案”，2026-11-20）
- 父任务: T-20261120-006
- 类型: game-demo（策划）
- 目标: 先定义目标玩家/核心循环/MVP/优先级/UX 内容/验收口径，给美术/程序/QA 同一份设计依据
- 交付: `docs/design/paperdoll-design-spec.md` + 一页流程/优先级图；媒体
- 约束: 不写代码/不画资产/不做 QA/不做独立美术评审；读参考视频、评审、当前 build
- 指派: game-designer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261120-013/result.md

## T-20261120-009 · 纸娃娃美术实现（Game Artist）
- 来源: 飞书消息（角色分工：美术参与开发，2026-11-20）
- 父任务: T-20261120-007（美术 brief）/ T-20261120-006（项目）
- 类型: game-demo（美术实现）
- 目标: 由 `game-artist` 按评审 brief 实现 P0-1/P0-3/P0-4/P0-5 + P1 视觉项；不改玩法；P0-2 AA/缩略图技术项留给 T-010 工程师
- 交付: 更新后的 `godot-paper-doll/` 视觉层；before/after/剪影/8 向/动作/舞台/UI 物料；FPS 不回归；媒体发送
- 约束: 只改视觉文件/资产；原创；不复制参考素材；保留 17 槽/8 向/4 动作/16 预设；不做 QA/独立评审
- 指派: game-artist worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261120-009/result.md

## T-20261120-010 · 纸娃娃技术/性能/AA（Game Engineer）
- 父任务: T-20261120-009；依赖: T-20261120-009 + T-20261120-013（done + Git 已发布）
- 类型: game-demo（技术）
- 目标: 只做技术/性能/AA/缩略图烘焙/集成：2× SubViewport 超采样、Linear、mini 删细节、一次性烘焙、FPS；不重做美术方向
- 交付: 更新后的 `godot-paper-doll/`；PAPERDOLL_SMOKE_OK/verify/FPS/截图；TECH/迭代记录；媒体
- 约束: 不改美术风格/玩法；不改 QA/评审；原创
- 指派: game-engineer worker
- 状态: done
- depends_on: T-20261120-009, T-20261120-013
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261120-010/result.md

## T-20261120-011 · 纸娃娃 QA 独立验收（QA Lead）
- 父任务: T-20261120-010；依赖: T-20261120-010（done + Git 已发布）
- 类型: game-demo（QA）
- 目标: 独立验收；按评审 §8 跑 smoke/截图/剪影/8 向/动作/GIF/指标；不改代码/美术；出 verdict
- 交付: `docs/qa-review/paperdoll-qa.md` + 指标/截图；媒体
- 约束: 只写 QA 报告；失败打回，不自己修；依赖 T-010
- 指派: game-qa-lead worker
- 状态: done
- depends_on: T-20261120-010
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261120-011/result.md

## T-20261120-012 · 纸娃娃独立美术复评（Art Director）
- 父任务: T-20261120-011；依赖: T-20261120-011（done + Git 已发布）
- 类型: game-demo（独立复评）
- 目标: 由 `game-art-director`（非 game-artist 实现者）用同一 rubric 复评最新 build/QA 证据；给 APPROVE/CONCERNS/REJECT
- 交付: `docs/art-review/paperdoll-art-review-round2.md` + 代表图；不改代码；FAIL 给下一轮整改 brief
- 约束: 独立评审；不实现；依赖 T-011
- 指派: game-art-director worker
- 状态: done
- depends_on: T-20261120-011
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261120-012/result.md

## T-20261120-008 · 纸娃娃美术整改（P0+P1）
- 来源: 飞书消息（“推进提升美术质量”，2026-11-20）
- 父任务: T-20261120-007（美术评审 4.2/10，门槛 7.0）
- 类型: game-demo（美术整改）
- 目标: 按评审 brief 落地 P0 全部 + P1-2/P1-5（并尽量 P1-1/P1-3/P1-4），把 `godot-paper-doll` 从 4.2 提升到公开试玩 ≥7.0；不改玩法
- 交付: 更新后的 `godot-paper-doll/`；before/after 1280×720 / 25% / 纯黑剪影 / 8 向罗盘 / 4×3 动作关键帧 / 6s GIF；FPS/对比度/墨占比；README/TECH/迭代记录；媒体发送
- 约束: 原创美术/代码；不复制参考片素材；保留 17 槽/8 向/4 动作/16 预设；Intel 30fps+
- 指派: game-engineer worker（dispatcher）
- 状态: stopped
- 产出: 角色分工修正；engineer-only 美术任务停止，改由 T-20261120-009 Game Artist 执行

## T-20261120-007 · 纸娃娃美术评审 + 美术 agent 提示词库
- 来源: 飞书反馈（2026-11-20，“这个效果有让美术agent审核评估吗…如果美术不太行就网上看看有没有可以复用的美术agent提示词”）
- 父任务: T-20261120-006
- 类型: game-demo（美术评审）
- 目标: 用 game-art-director 对 `godot-paper-doll` 做严格评审（P0–P2 + 参数建议）；调研可复用美术 agent 提示词，更新通用美术总监 prompt / 提示词库
- 交付: `docs/art-review/paperdoll-art-review.md`、`docs/art-direction/art-agent-prompt-pack.md`、更新 `.claude/agents/game-art-director.md`；代表截图；不修改游戏代码
- 约束: 只评审/提示词；引用网上来源与许可；不改 `godot-paper-doll` 代码；完成后发媒体并自动提交
- 指派: game-art-director worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261120-007/result.md

## T-20261120-006 · 木头人纸娃娃角色系统（T-004 重试）
- 来源: 飞书消息（“需要”重试 T-20261120-004，2026-11-20）
- 父任务: T-20261120-004
- 类型: game-demo
- 目标: 完成 17 槽位分层纸娃娃（8 方向 + idle/walk/attack/hit + 独立换色 + 16 预设 + 4×4 阵容 + 保存/加载），修复上次 API 中断留下的半成品
- 交付: `godot-paper-doll/` 可玩组合器；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke
- 约束: 原创木头人美术/UI/名字；不复制视频素材/品牌；1280×720 GL Compatibility；完成后发媒体并自动提交
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261120-006/result.md

## T-20261120-005 · 修正像素水面倒影/水线（T-002 follow-up）
- 来源: 飞书反馈（2026-11-20；截图 `godot-pixel-ocean/docs/shots/01_sunset_wide.png`）
- 父任务: T-20261120-002
- 类型: game-demo
- 目标: 修复“木筏像飞起来”的倒影问题：倒影平面/水线/接触泡沫/反射偏移对齐，木筏贴水而不是悬空
- 交付: `godot-pixel-ocean/` 修复；before/after `01_sunset_wide`、`02_sunset_reflection` + GIF/MP4；TECH/迭代记录更新；smoke；媒体发送
- 约束: 只改水面/倒影/水线表现，不改玩法；原创；1280×720 GL Compatibility，Intel 30fps+
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261120-005/result.md

## T-20261120-004 · 木头人 17 槽位纸娃娃角色系统复刻
- 来源: 飞书消息（B 站 BV1dbxc6aEyU《独立游戏 | 一个木头人，怎么变成16个角色》，2026-11-20）
- 类型: game-demo
- 目标: 复刻 17 槽位分层纸娃娃：头/发型/衣服/帽子/武器等单独换装，8 方向 + 走路/攻击/挨打，每部件独立换色，16 个预设角色
- 交付: `godot-paper-doll/` Godot 4.6 2D 角色组合器（槽位/变体/颜色/方向/动作/随机/16 预设/阵容展示）；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke
- 约束: 原创木头人美术/UI/名字；不复制视频素材/创作者游戏品牌；1280×720 GL Compatibility；完成后必须发媒体
- 指派: game-engineer worker（dispatcher）
- 状态: failed
- 产出: /Users/ks_128/.cc-connect/tasks/failed/T-20261120-004/result.md

## T-20261120-003 · 像素木筏钓鱼/收集/扩建复刻
- 来源: 飞书消息（B 站 BV19yWi6HEEK《玩家是对开发者最好的奖励！》，2026-11-20；同一作者“大肥鱼的开发日记”）
- 类型: game-demo
- 目标: 复刻该 devlog 里的核心循环：木筏钓鱼/钩资源 → 木材/桶/箱 → 扩建木筏/箱子 → 净水/烤鱼；加入自动瞄准/追踪、5 点浮力、像素水面
- 交付: `godot-raft-fishing/` 可玩 Godot 4.6 vertical slice；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke + 真实 GPU 验证
- 约束: 原创名字/UI/素材；不复制该作者的游戏素材/品牌；可复用 T-20261120-002 的水面（若已完成），否则先简化；1280×720 GL Compatibility，Intel 30fps+
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261120-003/result.md

## T-20261120-002 · 像素水面 + 木筏效果复刻
- 来源: 飞书消息（B 站 BV1ehsm69EnT《我做了一个很酷的效果》，2026-11-20）
- 类型: game-demo
- 目标: 复刻视频的水面配方：密集水面网格 + 3 道浪 + 拉长/挤尖 + 木筏五点浮力 + 像素水纹 + 浪边/逆光白沫 + 镜面/倒影 + 碎金光 + 透明
- 交付: `godot-pixel-ocean/` 可交互 Godot 4.6 demo（参数面板/昼夜/浪/泡沫/倒影/透明）；截图/GIF/MP4；README/TECH/迭代记录/CREDITS；smoke
- 约束: 原创 shader/材质/贴图；不复制视频素材；1280×720 GL Compatibility，Intel 30fps+；完成后必须发媒体
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261120-002/result.md

## T-20261119-007 · Reelward 美术升级（T-002 follow-up）
- 来源: 飞书反馈（2026-11-19，“这个美术效果太差了”）
- 父任务: T-20261119-002
- 类型: game-demo
- 目标: 保留现有玩法/测试，对 Reelward 做整体视觉升级：符号/单位/背景/老虎机柜/UI/VFX/字体/过渡
- 交付: 更新后的 `godot-slot-defense/`；before/after 截图 + GIF/MP4；README/TECH/迭代记录更新；smoke/verify 通过
- 约束: 原创暗色霓虹像素风，不复制 Slotbound 美术/UI/文案；1280×720 GL Compatibility，Intel 30fps+；不改玩法
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261119-007/result.md

## T-20261119-005 · Water Pro + Three.js 体积云复刻
- 来源: 飞书消息（B 站 BV1BRHw6fEfW，2026-11-19）
- 类型: game-demo
- 目标: 识别视频中的开源项目，拆解 Water Pro 风格水体 + Three.js 体积云，在仓库做一个可运行的视觉 demo
- 交付: `threejs-water-clouds/` 静态 Three.js 项目（水体 + 体积云 + 天空 + 相机控制）；README/TECH/迭代记录/CREDITS；1280×720 真实 GPU 截图 + GIF/MP4；浏览器 console 0
- 约束: 先查原项目 license；允许复用的代码/素材必须署名；否则净室原创；不复制版权素材；不修改其他项目
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261119-005/result.md

## 队列

（空）

## 已完成

## T-20261119-002 · 复刻老虎机塔防（Slotbound 风格）
- 来源: 飞书消息（复刻 Slotbound / 转运军团，2026-11-19；参考视频 https://m.toutiao.com/is/7cAgSDz5ulI/）
- 类型: game-demo
- 目标: 在 Godot 4.6 做原创版「3×3 老虎机 → 召唤单位 → 自动战斗 → 波次/商店改概率」vertical slice
- 交付: `godot-slot-defense/` 可玩项目（3×3 转轮、6 符号、连线召唤、单战线、5 波+Boss、4 类道具商店、心数/金币、胜负/重开、倍速）；README/TECH/迭代记录/CREDITS；截图 + GIF；headless smoke
- 约束: 只复刻玩法循环，不复制 Slotbound 美术/UI/文案/品牌；原创符号/素材/名字（Reelward / 转轮守卫）；1280×720 GL Compatibility；不修改其他项目
- 指派: game-engineer
- 状态: done
- 产出: `godot-slot-defense/`；`SLOT_SMOKE_OK checks=94`、`VERIFY_OK`；6 张 1280×720 截图；GIF 720×405/10s；MP4 1280×720/10s；8/8 seeds 通关（68.2–75.5s）

## T-20261203-007 · 雾气重构 M 档 · 工程整合续跑（T-20261203-005 follow-up）
- 来源: 任务线程 T-20261201-012；父任务 T-20261203-005 因 API 402 中断
- 类型: game-demo
- 目标: 续跑 M 工程：tone/覆盖/扰动/受光/尾流/相机整合，10s 成片，全量测量与 QA
- 交付: `godot-interactive-ground-fog/`（scripts/shaders/tools/docs/rework-M、10s MP4/GIF）；README/TECH/迭代记录/复刻来源对照/verification.txt
- 约束: 不重做 artist 场景、不改玩法、原创、参考帧不入库、Godot 4.6 GL Compatibility、1280×720
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261203-007/result.md（M 15/17 门禁；尾流 −5.14；演化场 189px/0.80s；性能独立轮中 44.6fps/P95 33.25ms，共享机尖峰见 verification.txt）
