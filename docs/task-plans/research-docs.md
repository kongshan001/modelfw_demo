# 任务规划 · 文档 / 调研

## 进行中 / 最近完成

## T-20261216-005 · 拆解《太离谱了，Token管够办公室人人都成大师了》并沉淀可复用工作流
- 来源: 飞书消息（2026-12-16，https://b23.tv/aG5ucV9 → https://www.bilibili.com/video/BV1eUCRzgEhW，243s 竖屏 1080×1920，UP 赛文乔伊，简介“有了 Astra6.3，办公室员工能力+999”；用户要求“沉淀和试验”）
- 类型: docs-research（视频拆解 / 工作流沉淀 / 全员 AI 应用）
- 目标: 拆解视频内容（办公室场景 + Token 管够 + Astra 6.3 下员工如何做应用/作品：工具链/skill/流程、产出什么、怎么协作、成本/token、注意点），沉淀可复用工作流文档 `docs/workflows/token-abound-office.md`，并给出我们可执行的最小试验方案
- 交付: `docs/workflows/token-abound-office.md`（结论先行 + 流程/步骤 + 工具栈/成本 + 可复用模板/checklist + 我们环境适配 + 试验方案）+ `docs/experience/` 日期条目 + 更新 playbook 链接；可选 HTML/截图；媒体
- 约束: 参考帧只本地不入库；不复制视频素材/品牌；区分事实/推断；不编造数字；中文
- 指派: general-purpose worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261216-005/result.md
- 结论: 视频（BV1eUCRzgEhW，242.8s 竖屏 1080×1920，UP 赛文乔伊，2026-12-14）是一套「Token 管够 × AI」办公室工作流：① 办公室用 GPT-6.3 Astra（Codex，标签「持续」）自主调用本地 Blender「1:1 复刻《流浪地球》太空电梯片段」——21 个镜头卡片（起止秒/帧号/切点/主次要素/差异）、官方设定素材库 F00–F48 + 自制模型→数据库、12 个独立 GLB、4K 成片/1080p 预览、121 组同帧对照静帧页、V17/V18/V19、口播 40 分钟→70% 模型 + 10 小时精修；② 结构工程师用 Astra 做 F1——交互 viewer（06 DUSK 转向联动：方向盘→前轮转向 -4.40°/车身侧倾 0.91°）+ 15 秒 1080p 24fps 视频（chat 用时 1h10m17s；一句反馈「视频开头向这个风格靠近一些」→只重渲染前 4.46 秒）。全片未披露 token/费用（「Token 管够」= 时间/轮次换质量）。核心可复用：镜头表+资产数据库+同帧对照页+可复用 3D 资产+局部重渲染+版本化；映射我们：task_dispatcher worker/角色链/Blender 3.4.1/game-assets/game-tech/README 媒体门禁；给 T-20261216-006 的最小试验：1 worker、≤90 min、¥0、≤1 轮、「一镜 1:1 复刻 + 同帧对照 + 可复用 GLB≥5」（原创/CC0 参考帧，不碰电影素材，不调 Tripo）。
- 验证: yt-dlp 元数据（242.8 s / 1080×1920 / 无 CC 字幕）；720p HEVC 17,392,363 B 下载；ffmpeg 1 fps 243 帧 + macOS Vision OCR 243 帧 + 1080p HTTP seek 7 张关键帧（86.5/104.5/118.5/136.5/165.5/195.5/224.5 s）；交互 HTML Playwright 自检 PASS：console error 0 / pageerror 0 / 外部请求 0 / 1440 与 390px 无横向溢出；筛选 all 8 / f1 1；主题 dark→light→dark；截图 5 张 + `docs/shots/token-abound-office-verification.json`；md 相对链接 0 缺失。
- 已知限制: 口播由画面烧录字幕 OCR 重建（无 CC 字幕、未做 ASR；时间码 ±1–2 s，OCR 误字按上下文校正并标【推断】）；屏幕小字用 1080p 静帧读图（局部不确定）；「40 分钟/10 小时」「1h10m17s」「21 镜头/121 组静帧/12 GLB/4K 60fps」均为视频自报/画面文字，未独立复现；token/费用/prompt 原文/官方素材库链接与许可未披露；单 worker 自测无独立 QA；参考帧/OCR/视频只在 `/tmp/token_abound_ref/` 未入库；T-20261216-006 尚未执行（queued）。
- 关键 skills / 工具: 未调用 Skill（general-purpose worker）；yt-dlp + ffmpeg 抽帧 / 1080p HTTP seek、macOS Vision OCR、Pillow 读图裁切、Playwright 自检与截图、git

## T-20261216-006 · 按《Token 管够办公室》工作流做最小试验（T-20261216-005 依赖）
- 来源: 飞书消息（2026-12-16，“沉淀和试验”）；依赖: T-20261216-005（工作流文档）；线程: T-20261216-005
- 类型: docs-research（工作流试验 / 最小原型 / 效果报告）
- 目标: 按 `docs/workflows/token-abound-office.md` 的试验方案做一次最小端到端试验：选视频里代表性的员工场景/任务，用我们的工具链按工作流真实执行并产出可演示成果；记录实际步骤/耗时/成本/效果与视频差距，给工作流可复用结论
- 交付: `docs/token-abound-trial/`（README 试验报告 + 可运行产出物 + 截图/GIF/MP4 + 验证日志）；更新计划文件；媒体
- 约束: 原创产出（不复制视频素材/品牌）；不付费/不绕过；无外部 CDN；中文；所有数字实测
- 指派: general-purpose worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261216-006/result.md
- 结论: 按工作流 §5 真实跑通一次「一镜 1:1 复刻 + 同帧对照 + 可复用 GLB」最小端到端试验：原创参考帧（Godot 4.6 GL Compatibility + game-assets 4 项原创/CC0 GLB 摆景「风车小营」1280×720）→ 1 镜镜头表 + 资产数据库 → Blender 3.4.1 headless 程序化重建 6 个独立 GLB（ground/path/windmill/tree/bush/rock，1,034 tris，导出后重新导入摆位渲染）→ 同机位渲染 → compare.html 同帧对照页 → 1 轮迭代 v1→v2（一句反馈译成受光/反照率/塔身比例/dither 参数）→ 8.0s/1280×720/24fps 运镜 MP4+GIF → verification.json。v2 全过阈值：主体 bbox 宽误差 4.79%（v1 67.38%）、高误差 12.09%（v1 5.90%）、平均 L* 差 2.51、全图主色 ΔE2000 0.00 / 地面 2.05（v1 37.43/5.06）、bbox IoU 0.794（v1 0.320）。6/6 GLB Godot 4.6 headless 导入 0 ERROR；compare.html Playwright 0 console error/0 pageerror/0 外部请求/1440 与 390 无横向溢出。成本 ¥0 / 0 Tripo credits / 0 付费 API / 0 下载 / 1 worker / 1 轮迭代；墙钟约 16–20 min（预算 90 min）。可复用结论：先量测后建模、Asset-first+重导入渲染、同帧对照页+叠加、光照模型反解反照率有效；需改：量化 mask 防受光脆弱、Blender 默认 dither 拆主色 bin、一句反馈要译成参数；不适用：贴图/雕刻级细节、10h 精修/4K60 档、无预算长跑。
- 验证: 参考帧 Godot 4.6 GL 实拍 1280×720；`Blender 3.4.1 -b -P build_scene.py -- --version v2`（渲染 9.80s，总 10.85s，末行 TRIAL_BUILD_OK）；`models/*.glb` 6 个（117,132 B，1,034 tris）Godot 4.6.stable headless `--import` 0 ERROR + GLB_CHECK_OK（`renders/glb_check.log`）；`measure_scene.py compare` v1/v2a/v2 指标（`renders/*_metrics.json`）；`node tools/verify_compare.js` PASS（COMPARE_VERIFY_OK，`shots/compare-verification.json`）；运镜 192 帧 93.96s → shot.mp4 8.0s 1280×720 24fps 解码 0 错误 + shot.gif 640×360 96 帧 1.99MB；`python3 tools/write_verification.py` overall_pass=True；`verification.json` 记录 wall_clock/usage/文件清单。
- 已知限制: 单 worker 一人多角（自查，无独立 QA/美术复评）；参考帧为自摆的原创简化场景（非电影素材，复杂度远低于视频太空电梯）；程序化低模只能对齐构图/色调/块面，树/灌木/屋顶通风口等细节对不上；主体颜色 mask 对受光敏感（v1 宽误差 67% 根因是右面自阴影被 mask 排除）；运镜做 8.0s（方案写 10s，≥8s 口径）；v2 内含 2 次渲染校准（v2a 保留）；所有数字为单次实测、无多机/多轮复现。
- 关键 skills / 工具: 未调用 Skill（general-purpose worker）；Godot 4.6 headless/GL Compatibility 摆景与 GLB 导入校验、Blender 3.4.1 程序化建模+EEVEE 渲染、Python PIL/NumPy 量测（CIEDE2000）、Playwright 自检截图、ffmpeg/ffprobe、git

## T-20261216-003 · 拆解《和 GPT-6.3 Astra 做游戏的一天》并沉淀可复用工作流
- 来源: 飞书消息（2026-12-16，https://b23.tv/NqmsIED → https://www.bilibili.com/video/BV1aEUczfE2z，123s，UP Adairf；简介：《巨神星髓》第一层 3D 美术原型：三套概念图选 B 方案→五个模型+绑骨（Tripo ¥23.45）→UE 5.9 vs Godot 4.8 同场景实测→六套手绘贴图+透明叶卡→GPT-6.3 Astra 持续模式对照原画改六轮；用户要求“沉淀工作流，并试验一下效果”）
- 类型: docs-research（视频拆解 / 工作流沉淀 / AI 游戏制作管线）
- 目标: 拆解视频完整流程（概念→模型+绑骨→引擎选型实测→贴图/材质→持续模式 6 轮迭代→出片），沉淀可复用工作流文档：步骤/工具/成本/耗时/关键参数/提示词模式/验收门槛/坑；并映射到我们环境（Godot 4.6、deepseek-flash worker、Tripo CLI 0.11.6、game-assets）给出最小试验方案
- 交付: `docs/workflows/gpt63-astra-game-day.md`（结论先行 + 流程图/步骤表 + 成本 + 可复用 checklist/模板 + 我们适配 + 试验方案）+ `docs/experience/` 日期经验条目 + 更新 playbook 链接；可选交互 HTML/截图；媒体
- 约束: 参考帧只本地不入库；不复制视频素材/品牌；区分事实/推断；不编造数字；中文
- 指派: general-purpose worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261216-003/result.md
- 结论: 视频（BV1aEUczfE2z，122.8s，UP Adairf，2026-12-14）是一套「一个人+AI 一天做出能跑图 3D 美术原型」的四步工作流：① 概念三选一（A 晴昼 / B 手绘奇幻 / C 暮色 → 锁定 B）② 5 个关键资产（主角/幼鳞/巨兽肋骨/部落帐篷/挂灯）→ Tripo 图生 3D + 自动绑骨 + 待机/走/跑，**¥23.45 只含 3D 模型与绑骨**（API 中转与 2D 出图另计）③ 同一场景两引擎实测：UE 5.9(-game) Lumen 71.6 FPS / 机械盘初始化 330s vs Godot 4.8(独立导出包) Ultra 125–152 FPS / 几乎秒开 → 定 Godot 4.8 ④ 6 套同风格手绘贴图/叶卡（4 无缝 + 2 透明叶卡）翻新占屏 70% 环境 ⑤ 持续模式 6 轮对照原画精修（01/06…06/06；Blender 雕刻 → Godot 全局光+体积雾 → 自拍 1080p → 挑毛病）→ 1080p 60fps 成片（旁白 MiniMax）。反模式: 纯代码硬捏人物山川=彩泥/死路。成本口径: ¥23.45÷¥0.07≈335 credits【推断，按本机 Tripo CN 单价】。映射本机: Godot 4.6 GL Compatibility、Blender 3.4.1、Tripo CLI 0.11.6 profile cn **余额 25 credits≈¥1.75**（2026-12-16 查）→ T-004 上限 0 credits、复用 game-assets（15 个）+ 程序化；没有 GPT-6.3 Astra → deepseek-flash worker 拆轮次；没有 UE → 跳过两引擎对比。给 T-004 的最小试验方案（1280×720、2 固定机位、4 无缝贴图+2 叶卡、≥2 轮迭代、10–12s MP4+GIF、avg ≥30 FPS、原创命名、Tripo 0 credits）。
- 验证: yt-dlp 720p AV1（9.3 MB）+1080p AVC（44 MB）下载；ffmpeg 1 fps 123 帧 + 2 fps 246 帧；macOS Vision OCR 0.5 s 粒度字幕（±0.5–1 s，已校正"石轮→6 轮"等误字）；关键帧读图核对 3 概念/5 资产/引擎双栏/6 贴图/6 轮；`tripo balance --profile cn --json` = 25 credits（frozen 0）；`tripo-cli --version` 0.11.6、`anim rig/retarget --help` 命令存在；Godot 4.6.stable / Blender 3.4.1 实查；交互 HTML Playwright 自检 PASS：console error 0 / pageerror 0 / 外部请求 0 / 1440 与 390px 无横向溢出；交互通过：主题 dark→light→dark、时间线筛选 all 10 / v1 3 / v2 2 / v3 1 / v4 2 / v5 2、展开 10 / 收起 0、步骤 tab 8 次切换单一激活、TOC 高亮 #mapping；截图 10 张 + demo.gif（880×611，8 帧，1.15 MB）；md 相对链接 0 缺失。
- 已知限制: 口播由画面烧录字幕 OCR 重建（无 CC 字幕、未做 ASR；OCR 误字按上下文校正；时间码 ±0.5–1 s）；GPT-6.3 Astra / 2D 出图 / API 中转 / MiniMax 费用与"持续模式"实现未披露；"¥23.45≈335 credits"为按本机 Tripo CN 单价推断非视频账单；"一天"仅有口播/简介与"上午十点"锚点；各步耗时、模型面数、贴图分辨率未披露；单 worker 自测无独立 QA；参考帧/OCR/视频只在 `/tmp/gpt63_game_day_ref/` 未入库；T-20261216-004 尚未执行（queued）。
- 关键 skills / 工具: 未调用 Skill（general-purpose worker）；yt-dlp + ffmpeg 抽帧 + macOS Vision OCR、关键帧读图、Tripo CLI 0.11.6（balance/whoami/usage 只读查询）、Godot 4.6 / Blender 3.4.1 版本实查、Playwright 自检与截图、Pillow 合 GIF、git

## T-20261216-001 · 调研拆解《不到2MB，我们给AI重做Blender》开源项目（今日头条视频 7719499566390723115）
- 来源: 飞书消息（2026-12-16，用户转发今日头条分享卡片 https://m.toutiao.com/is/pS3p5d5jZjU/ → https://m.toutiao.com/video/7719499566390723115/，2m50s，作者：Linux运维实训营；标题“不到2MB，我们给AI重做Blender #blender #开源…”；用户选 A：调研拆解）；前序: inbox T-20261215-015
- 类型: docs-research（开源项目调研 / 视频拆解 / AI+3D 工具评估）
- 目标: 看视频→识别并找到这个 <2MB 开源「给 AI 重做的 Blender」项目（GitHub/官网），拆解：是什么、为什么<2MB、怎么实现（架构/数据格式/渲染/脚本或 API/与 LLM·Agent 的配合方式）、能力边界、许可、上手方式；尽量 clone 到本地跑一下验证；评估对我们（Godot 3D 资产/建模/特效管线）的价值与可借鉴点
- 交付: `docs/ai-blender-2mb/README.md`（结论先行 + 项目拆解 + 技术原理 + 上手实测 + 与 Blender/我们管线的对比 + 建议 + 来源 URL 与访问日期）+ 可选交互 HTML + 截图；媒体
- 约束: 只调研，不付费/不绕过注册登录；引用代码/仓库需标注许可，不整段搬入仓库；视频参考帧/OCR 只本地不入库；区分事实/推断/未验证；中文
- 指派: general-purpose worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261216-001/result.md
- 结论: 视频项目 = GitHub **wrong-nebula/sculta**（原 Forma；GPL-3.0-or-later；纯 Rust 无头 3D 多面体建模内核 + Sculta-Pipe 声明式语言 + CLI/WASM(npm)/MCP/HTTP）。视频「不到 2MB」口径混用：实测 npm WASM 1.70 MB（gzip 0.70 MB）、macOS x86_64 native 3.70 MB（gzip 1.81 MB）；仓库 27,787 stars / 2,148 forks / 46 contributors（2026-12-16 API）。本地 16 项实测全通过：WASM CLI、Node API（warm eval 中位 21.8 ms）、native（flange eval 8.34 ms、100 孔板 0.34 s WT=ok NM=0 g=100）、MCP 4 tools（schema 3,455 字符≈864 token）、strict 回滚 rc=3 不写文件、导出 glb/stl/obj/3mf/step/svg/png、**Godot 4.6 导入 4/4 GLB 0 error**、Blender 3.4.1 `.blend` 桥 5.41 s。评估：**值得试用（限定参数化硬表面零件/低模道具 + AI-agent 建模），不替代 Blender/Tripo**；设计模式（语义选择器+面标签、strict 门禁+自动回滚+O(1) CoW 快照、~100 token observation、MCP 渐进披露）可借鉴；GPL 不要 vendor。
- 验证: 交互 HTML Playwright 实测 console error 0 / pageerror 0 / 外部请求 0（仅 file:// 自身 + 3 张本地图）/ 1440 与 390px scrollWidth=innerWidth 无横向溢出；交互通过：时间线筛选 all 16 / v1 4 / v2 8 / v3 4，展开 16 / 收起 0，主题 dark→light→dark；README/index 相对链接 0 缺失；`demo.gif` 880×550 10s 4.54MB（≤8MB）。
- 已知限制: 口播由画面烧录字幕 OCR 重建（±1 s，个别字按上下文校正，无音频转写）；视频内推文「3 秒大雄的家」、作者自报 benchmark（89×/1/36/pass-rate）未复现；Linux musl / Windows / sculta-server / Edge / sandbox / Cargo 源码构建未测；单 worker 自测未派独立 QA；参考帧、OCR、clone、下载产物只在 `/tmp/`，未入库。
- 关键 skills / 工具: opensource-project-learning（对话式 skill，worker 模式仅取「先跑后读」原则）；general-purpose worker；yt-dlp + ffmpeg 抽帧 + macOS Vision OCR、GitHub API / npm registry、sculta 0.4.7 本地实测（WASM CLI / Node API / native / MCP）、Godot 4.6 headless 导入、Blender 3.4.1 .blend 桥、Playwright

## T-20261215-009 · 总结播客《硅谷101》E257｜对话 Vitalik：AI 安全背后的哲学思想，有效利他主义如何影响硅谷？
- 来源: 飞书消息（2026-12-15，https://www.xiaoyuzhoufm.com/episode/6ae27fabe9f449d465057f00，“总结”）
- 类型: docs-research（播客总结 / 内容整理）
- 目标: 获取并总结该期播客（《硅谷101》E257，2026-10-28 发布，约 112 分钟，中文录制；主播 Yiwen/泓君，嘉宾 Vitalik Buterin、Afra；主题：有效利他主义 EA、理性主义、AI 安全、e/acc vs d/acc、Vitalik 的捐赠经历与反思）：一句话结论 + 核心要点 + 按章节时间码的结构化摘要 + 关键概念/人物 + 主要分歧与争议 + Vitalik 关键观点（短引用+时间码）+ 延伸阅读；区分节目原话 / 页面 show notes / 推断
- 交付: `docs/podcast-summaries/sv101-e257-vitalik-ea.md`（结构化中文总结 + 章节时间码 + 来源 URL/访问日期）+ 可选交互式 HTML + 截图；媒体
- 约束: 不编造内容；无逐字稿时注明依据（页面 show notes/章节，或自转写）；不整段转录版权原文（短引用）；中文；不做简单搬运，给可读的梳理
- 指派: general-purpose worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261215-009/result.md
- 结论: 已获取完整 show notes（小宇宙 `__NEXT_DATA__`：`duration=6754`、`pubDate=2026-10-28T23:00:00Z`、`isTranscriptEnabled=true`、`transcript.mediaId`）与**逐字稿**——小宇宙逐字稿接口需登录（`web-api.../v1/episode-transcript/get` 未登录 404、CDN 常见后缀全 404、本机无 whisper 且 Intel CPU 不适合本地转写）→ 改用 **YouTube 同集视频 `XcastAK9pDM`（同标题、同 6754 s）的 `zh-Hans` 自动字幕**（3,115 段 / 35,152 字 / 190KB / 覆盖 00:01–01:52:24），逐段通读并与 show notes 交叉核对。主题结构：「EA 是什么→Vitalik 怎么捐→机构/政策/权力→除了加速与暂停还能怎么办」；EA 四次转向（蚊帐→长期主义→SBF 信任危机→AI 安全时代）；Vitalik 捐赠轨迹（2016 年 2.5 万美元狗狗币→Shiba Inu 50% 供应量→约 7000 万美元 ETH 捐 AMF；剩余 SHIB 给 CryptoRelief 约 4.7 亿、FLI 约 4–6 亿→FLI 转向 AI 政策与 Vitalik 分歧）；P(doom)=0.1；瓶颈是 AI 公司激励而非研究；policy 比慈善难判（man vs man）；对 Anthropic 的 2 类批评（加速竞赛/安全哲学/利益相关性 >90%）；OpenAI「Sacrificed openness for safety…safety for acceleration」；d/acc（defensive/decentralized/democratizing acceleration）+ AI 安全制衡（political design, checks and balances）。已诚实记录 1 处不一致：show notes 44:19「哲学僵尸与意识」章节标题与逐字稿实际内容（Yudkowsky 理性主义/对齐/正交性论题/Scott Alexander）不对应。
- 验证: 结构完整：TL;DR 5 条 + 基本信息 + 31 段章节摘要（28 show-notes 章节 + 开场/转场/尾声）+ 25 概念表 + 捐赠轨迹 6 行 + 五条反思 + 10 条短引用 + 6 阵营 + 8 争议点 + show notes 名词表 43 条 + 三档证据/未证实清单/版权边界。Playwright Chromium 147 实测 `sv101-e257-vitalik-ea.html`：console error 0 / pageerror 0 / 外部请求 0（仅 file:// 自身）/ requestfailed 0；横向溢出 1440=0（scrollWidth 1440）、390=0（各 section scrollWidth 390）；交互通过：主题切换 dark→light→dark、章节筛选 all 31 / s1 10 / s2 8 / s3 7 / s4 6、展开全部 31 / 收起 0、概念搜索 `d/acc`→1 条 / `主义`→7 条、TOC 高亮随滚动切换（#concepts / #camps）、移动端筛选 s3=7 条、搜索 `acc` 显示 2/25；截图 5 张（1440×1000 ×4、390×844 ×1）+ demo.gif（960×667，9 帧，约 1.0MB）；md/README/html 相对链接 0 缺失。
- 已知限制: 逐字稿为 YouTube 自动字幕（机器转写，可能错字；英文专名按 show notes 校正，时间码约 ±2 秒）；单 worker 自测、无独立 QA；小宇宙官方逐字稿需登录未取；未独立核实节目中的招股书数字/媒体报道/资金指控（已单列「未证实」清单）；「哲学僵尸与意识」标题与内容不一致已记录；音频/字幕/HTML 中间文件仅在 `/tmp/sv101-e257/` 未入库。
- 关键 skills / 工具: 未调用 Skill；agent 角色 general-purpose worker；curl + 页面 `__NEXT_DATA__` 解析、yt-dlp（YouTube 同集 zh-Hans 自动字幕）、VTT 解析脚本、Playwright Chromium（自检 + 截图 + GIF 帧）、PIL（demo.gif 合成）、cc-connect send（发图）

## T-20261215-007 · 调研 Video to Game（GitHub）能否辅助复刻《科恩 1939》等游戏
- 来源: 飞书消息（2026-12-15，分享 B 站《3D俯视角一击必杀战术射击《科恩 1939》战场捡取敌械 英伦黑帮复仇叙事》https://b23.tv/QoZnVIo → https://www.bilibili.com/video/BV1C7bg6kEio（63s，UP 硬核玩家sevokk）并问：“你在网上搜一下，有一个 GitHub 的开源项目叫 Video to Game，然后你看一下能否去辅助你对上述的一些游戏进行一些复刻效果”）
- 类型: docs-research（开源工具调研 / 视频→游戏管线评估 / 复刻可行性）
- 目标: 调研 GitHub 开源项目 lovisdotio/video-to-game（MIT，约 840★，agent skill：study_video.py 抽帧/contact sheet/调色板/切镜 → 写规格 → fal 生成图/3D/音效 → Three.js 单 index.html → side_by_side / playwright 录制 playtest），对照我们现有 Godot 复刻管线，评估它能否/怎样辅助复刻**《科恩 1939》**及近期“上述”视频复刻任务；拆解其能力边界、许可、成本（fal 约 $6/游戏）、依赖（Python 3.9+/ffmpeg/Node/playwright/fal-client + FAL_KEY）、与 Godot 的差距；做本地 hands-on：clone 仓库、读 SKILL/脚本/模板、在《科恩 1939》视频上跑 study_video.py（不需要 FAL）产出帧/contact sheet/调色板/切镜；确认本机无 FAL_KEY 的阻塞；给可落地的采纳方案/试点步骤，并对照 Recreate-AAA 等同类项目
- 交付: `docs/video-to-game-eval/README.md`（结论先行 + 项目解构/工作流/硬规则 + 许可/成本/依赖 + 对《科恩 1939》的拆解与可行性判断 + 可直接用/需改造的脚本清单 + 推荐试点/不推荐点 + 来源与访问日期）+ 可选交互 HTML + 截图 + study 输出（contact sheet/调色板等，参考帧只本地不入库）
- 约束: 只调研 + 本地小试，不注册/不付费/不消耗 fal 额度；不复制《科恩 1939》/任何商业游戏素材/角色/Logo（只借鉴玩法机制 + 原创素材）；参考帧只本地不入库；引用来源 URL + 访问日期；区分事实/推断；不编造；不改其他项目；中文
- 指派: general-purpose worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261215-007/result.md
- 结论: video-to-game 值得引入的是「研究方法」不是「引擎与资产流水线」—— `study_video.py`（抽帧/拼图/调色板/切镜）、`side_by_side.py`（并排对比）、`best_window.py`（活跃窗）三件纯标准库脚本可直接用（在《科恩 1939》63s/720p 流上 20.58s 跑完：252 帧 + 24 格 sheet + 10 色调色板 + 1 切镜；palette 被近黑吃掉 32.2%、cuts 只抓到 1 个硬切，需按 README §5 小改 + 补测帧差/分段色相）；**不引入** fal 全资产流水线（需 FAL_KEY；31 游戏 1,013 calls/$202.01 独立核算一致，中位 $6.13，区间 $0.79–$15.48）、Three.js 单 index.html（jsDelivr CDN + 无 HUD 文本）、「复刻商业游戏」定位（SKILL.md 明写 Not for game engines (Unity, Unreal, Godot) or for copying existing commercial games）；**对《科恩 1939》**：不适合用它复刻 63s 商业游戏叙事/美术，适合借方法做 10–15s 原创单机制 Godot 小样（俯视角一击必杀 + 拾敌械 + 视野/噪音 + 雨夜青光，$0 API，【推断】30–90 min / 1 worker 轮）；本机无 FAL_KEY，未注册未付费；Recreate-AAA（Apache-2.0，107★）只借「同输入重放 + fix list」验收思路
- 验证: Playwright Chromium 实测 index.html：console error 0 / pageerror 0 / 外部请求 0（唯一请求为本地 file:// index.html）；横向溢出 1440=0、390=0（scrollWidth==innerWidth）；交互通过：时间轴 15 段可点且详情联动、可行性筛选 全部10/可直接用4/需改造2/不引入4、成本柱状图 31 行 + hover tooltip、表格视图 31/15 行、移动端时间轴可点（截图 5 张为真实 Chromium 渲染）；study_video.py 实测输出 1280x720/30fps/62.921s → 252 帧/sheet.jpg/palette 10 色/cuts=[3.02]、wall 20.58s；best_window.py top3 = 16.77–21.77s / 10.27–15.27s / 26.27–31.27s；side_by_side.py 生成 2 张 pair 图；4 个 py 脚本 --help OK、record_play.mjs `node --check` OK
- 已知限制: 单 worker 自测未派独立 QA/美术复评；参考视频为 720p 匿名流，时间码 ±0.25s、色相/亮度为抽样（1 fps）；`fal_asset.py` 未实跑（无 FAL_KEY，按约束不注册不付费）；`record_play.mjs` 未实跑（需 Web 游戏）；未访问演示站 fal-video-to-game.vercel.app
- 关键 skills / 工具: dataviz（图表配色 `validate_palette.js` 校验）；curl + GitHub API + Bilibili API、study_video.py / side_by_side.py / best_window.py（video-to-game MIT）、ffmpeg/ffprobe、Python(Pillow/numpy)、Playwright Chromium、cc-connect send

## T-20261214-001 · 调研 DeepSeek 最新模型发布与整体情况
- 来源: 飞书消息（2026-12-14，“最近 deep sick 应该有发布一个最新的模型，帮我调研一下了解一下它最新的模型的一个整体情况”）
- 类型: docs-research（AI 模型调研 / 厂商动态）
- 目标: 调研 DeepSeek 最近（截至 2026-12）发布的最新模型及其整体情况：发布时间/版本命名/参数与架构/上下文/价格/开源许可/基准/API 可用性/评测口碑/与上代及竞品对比，以及值不值得试用、怎么接
- 交付: `docs/model-evals/deepseek-latest.md`（结论先行 + 要点表 + 能力/成本/部署/对比/建议 + 来源链接与访问日期）+ 交互式一页 HTML + 截图；媒体
- 约束: 只调研不写代码；优先 DeepSeek 官方发布/API 文档/技术报告/模型卡，第三方报道明确标注；区分官方事实、第三方报道与推测；查不到明确新发布就如实写“截至检索日未确认”并列最近可确认版本；不编造参数/价格/基准
- 指派: general-purpose worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261214-001/result.md
- 结论: 2026-12-14 DeepSeek 发布并开源 DeepSeek-V4.1-Flash-1214（MIT，HF/ModelScope；763.2B 总参/552B 主干、prefill 8B/decode 16B 激活、1M 上下文、最大输出 384K、原生多模态），由 NVIDIA GPU 与昇腾 950DT 联合训练；API 仍为 deepseek-flash、价格不变（空闲 ¥0.02/¥1/¥4、高峰 ×2，每百万）。官方自报 5 项基准全面超 1017（TB4.1 39.2→61.1、TB Science 11.3→46.5、SWE-sweep 4.9→13.1、OSWorld 74.9→83.3、THU-ResearchMath 42.7→65.7），但全为厂商自测、无独立复评；第三方评测仍停留在 1017（AA 45 分、AA-Omniscience 非幻觉率 33% 即 67% 应拒答会编；Code/Agent Arena 开源第一）。V4.1 Pro 截至检索日未发布。我们 worker 用 deepseek-flash 已自动路由到 1214，无需切换；建议下一批常规任务盯回归、重活排空闲时段（省一半）、调研任务继续强制核对来源。
- 验证: Playwright 实测 deepseek-latest.html 0 console/page error、0 外部请求、1440 与 390px 横向溢出均为 0；基准切换 5 项 × 6 行、成本计算器 空闲 ¥13.92 / 高峰 ¥27.84、证据筛选 fact 6 / official 3 / third 2 / infer 3 / all 14 均通过；截图为真实 Chromium 渲染。

## T-20261211-002 · 拆解「MiniMax M4 Godot 游戏开发能力实测」（B 站 BV1sXkSzuEP4）
- 来源: 飞书消息（2026-12-11，https://b23.tv/cIWnBgu → https://www.bilibili.com/video/BV1sXkSzuEP4，604s，UP 盒子姬；测试源码 Quark 链接 https://pan.quark.cn/s/d3de64fb8430）
- 类型: docs-research（模型评测 / Godot 生成能力）
- 目标: 拆解视频测试方法/任务/结果/成本/局限；尝试下载源码本地跑/审代码；对照我们 DeepSeek-flash 的 Godot 任务经验；给「是否试用 MiniMax M4 / 怎么测」的建议；区分事实/主张
- 交付: `docs/model-evals/minimax-m4-godot.md`（方法/证据/评分/推荐）+ 可选交互评分表 + 截图；媒体
- 约束: 不登录/不买卡/不用账号；源码只本地分析不提交（许可未知）；不复制视频；短引用 + 时间码；不编造
- 指派: general-purpose worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261211-002/result.md
- 结论: 视频实为 MiniMax Code 中 4 道 Godot 4.7.2 题（零素材 3D 游戏/万人 RTS/体素地形/GPU 流体），UP 结尾称约 14 小时、437M tok、缓存 96%、约 2.5 个 Explore 周额度；四工程可运行、可自测、可出片，RTX 3060 上 131,072 单位 P99 13.305 ms。但源码包匿名下载返回 401/31001「require login」，在线解压预览 404，按约束不登录 → LOC/TODO/错误/资源清单 NOT ASSESSED；自测非独立 QA。建议先借用户 API key 按 3 任务 benchmark（2D 机制/3D 场景/5-bug 修复；指标：0 ERROR、首版可运行率、人工分钟、视觉分、tokens/费用）做 POC，不购买账号/套餐。
- 验证: B 站无 CC 字幕 → ffmpeg 1 fps 604 帧 + macOS Vision OCR（±2 s）；关键帧人工读图；HTML Playwright 实测 0 console/page error、0 外部请求、证据筛选 4 行、成本计算 ¥291、390px 无横向溢出；截图为真实 Chrome 渲染。
- 备注: 第三方源码未获取、未入库；参考帧只在 `/tmp`；评分与成本为本文推断，非官方数据。相对父任务新增：首个模型评测专页、可交互评分/成本表、源码阻塞的可复现证据与 benchmark 设计。

## T-20261209-001 · 拆解「Grok Bot 1 个月 11000 PR · 70% token 验证」（B 站 BV1BQs86jEP9）
- 来源: 飞书消息（2026-12-09，https://b23.tv/hhKZ4G7 → https://www.bilibili.com/video/BV1BQs86jEP9，UP ChHsich，约 17.5 分钟；poteto / Grok Bot）
- 类型: docs-research（Agent 工程 / 验证体系 / token 经济）
- 目标: 拆解其「把约束写进代码」的信任金字塔、Dune/useEffect 与注释禁令、70% token 用于验证（TLA+/Lean/fuzz）、自动合并与 0.5% 回滚；区分事实/观点；对照本仓库 `task_dispatcher` + worker + smoke/verify，给可落地的改造建议与优先级
- 交付: `docs/agent-engineering/grok-bot-11000-prs.md` + `index.html`（检查表/流程图，无 CDN）+ 截图；媒体
- 约束: 不整段转录；短引用 + 时间码；不编造；参考帧不入库；成本从简（只分析本视频 + 本仓库现有流程）
- 指派: general-purpose worker（dispatcher）
- 状态: done

## T-20261204-001 · 拆解《后AI时代的游戏》（B 站 BV1sE1MzwEfz）
- 来源: 飞书消息（2026-12-04，https://b23.tv/oo30zDS → https://www.bilibili.com/video/BV1sE1MzwEfz，UP 未来博士wepon，约 3:50）
- 类型: docs-research（视频拆解 / 行业观点）
- 目标: 拆解视频论点链、冯骥八千字长文的核心主张与证据、对从业者的影响与建议；附时间码、事实/观点区分；给对本团队/复刻工作的启示
- 交付: `docs/post-ai-games/README.md`（结论先行/论点图/主张表/启示/开放问题）+ `index.html`（时间线/论点图，无外部 CDN）+ 截图；媒体
- 约束: 不整段转录/不编造；短引用 + 时间码；参考帧不入库；中文；成本从简（只分析本视频，不做泛化调研）
- 指派: general-purpose worker（dispatcher）
- 状态: failed

## T-20261203-003 · 整理：AI 时代的学习方法（B 站 BV1v4kBz4Emg）
- 来源: 飞书消息（2026-12-03，https://b23.tv/bfKkfgs → https://www.bilibili.com/video/BV1v4kBz4Emg）
- 类型: docs-research（访谈拆解 / 学习方法整理）
- 目标: 拆解视频中硅谷 AI 从业者对「AI 时代如何学习/避免被替代」的观点，整理成可执行的学习方法：原则、具体做法、反模式、工具、30/90 天计划、自检清单；区分事实/观点/推断
- 交付: `docs/ai-era-learning/README.md`（主文）+ `index.html`（交互版）+ `sources.md`（时间码/来源）+ 截图；中文
- 约束: 不整段转录/不复制视频；引用短句+时间码；不编造未说观点；参考帧不入库；无外部 CDN；区分事实/观点
- 指派: general-purpose worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261203-003/result.md
- 结论: 字幕接口为空、本机无 whisper；改用画面烧录字幕 OCR（macOS Vision，1 fps，±2 秒）。视频核心可执行结论：关键词（线下拿）→ AI 系统化 → 验证边界 → 交付反馈；视频支持 9 条方法 + 补充 6 条；未证实薪酬/蒸馏数字单独标注。交互版 Playwright 自检 0 console error、0 外部请求、1440/390 无横向溢出。

## T-20261202-004 · 复刻来源与效果对照文档补齐 · 近期批次（A）
- 来源: 飞书消息（2026-12-02，用户要求把过往复刻的外链来源与原游戏效果整理到对应工程，便于对比差异）
- 类型: docs-research（复刻档案 / 来源对照）
- 目标: 扫描 `docs/task-plans/game-demos.md`（及 3d-assets 中含效果复刻的任务）2026-11-30 → 2026-12-02 的复刻任务，按项目去重，为每个工程建 `docs/复刻来源与效果对照.md`（来源链接/原游戏或原效果/我们的实现/差异对照/许可边界），并建 `docs/replication-sources/INDEX-A.md`
- 交付: 各工程来源对照文档 + 批次索引；只写文档
- 约束: 参考帧只存本地不入库；不编造未测数据（NOT ASSESSED）；不复制素材；不改代码/资产；不更新 README（避免大范围提交）；当前 fog 工程标注「扰动任务进行中，待补」
- 指派: general-purpose worker（dispatcher）
- 状态: done

## T-20261202-005 · 复刻来源与效果对照文档补齐 · 历史批次（B）
- 来源: 飞书消息（2026-12-02，同上）
- 类型: docs-research（复刻档案 / 来源对照）
- 目标: 扫描 `docs/task-plans/game-demos.md` 2026-11-19 → 2026-11-29（及 3d-assets 中效果复刻）的任务，按项目去重，建同标准文档 + `docs/replication-sources/INDEX-B.md`；纯调研/工具任务在索引标记跳过
- 交付: 各工程来源对照文档 + 批次索引；只写文档
- 约束: 参考帧只存本地不入库；不编造数据；不复制素材；不改代码/资产；不更新 README
- 指派: general-purpose worker（dispatcher）
- 状态: done

## T-20261127-015 · 拖尾方案 GIF 可视化对照（T-013/T-014 follow-up）
- 线程: T-20261127-013（2D 地图 3D 拖尾）
- 父任务: T-20261127-014（3渲2 补研）
- 类型: docs-research（可视化 PoC / GIF 证据）
- 目标: 补 GIF 动画，直观对比 3渲2 管线下的拖尾：RT 内拖尾、骨骼世界变换→地图空间 2D ribbon、混合、真 3D/粒子/残影对照；展示 RT 边界、origin 偏差、y-sort/树遮挡
- 交付: `docs/shots/2d-map-3d-trail-*.gif` + 更新报告/HTML 内嵌 + 对照 contact sheet + 截图；媒体
- 约束: 只做可视化/文档，不改游戏代码；原创简单场景；不复制素材；GIF 3–6s 可循环、标注模式/问题；无外部 CDN
- 指派: general-purpose worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261127-015/result.md
- 文档: `docs/2d-map-3d-trail-3to2-pipeline.md` §12.6「GIF 证据」（条件/六段读数/能证明与不能证明/复现/实现陷阱）；`docs/2d-map-3d-trail-options.md` §7.1.1（内嵌 contact sheet + 2 GIF + 六段表）；交互 HTML 新增 01.6「GIF 证据」模式切换
- 验证: Playwright（Chromium，file://）0 console/page error、0 外部请求；6 模式 canvas hash 互异；暂停 350ms 稳定、播放 350ms 变化；交互 HTML 6 个 GIF 切换 naturalWidth=960、caption/active 同步；1440/390px 均 0 横向溢出；GIF 95→0 帧差 0.63–1.01× 普通帧差（无接缝）；capture tool 重跑得字节相同 GIF（sha256 一致）
- 备注: 修了 Chromium 首次 canvas 读回为空的白帧竞态（PNG<20KB 重试）；修了等轴左手投影直接拼物理 RT 相机导致的 145px 假 Δ（镜像 screen-x 后 10.5px）；读数均为几何模拟，非引擎实测

## T-20261127-014 · 补研：3渲2/RT 角色 + 骨骼绑定 3D 拖尾（T-013 follow-up）
- 线程: T-20261127-013（2D 地图 3D 拖尾调研）
- 父任务: T-20261127-013（done）
- 类型: docs-research（3渲2 / RenderTexture / 骨骼拖尾 / 2D 排序）
- 目标: 针对“3D 角色先渲到 RT，再当 2D 对象绘制”的管线，分析骨骼绑定拖尾放在哪一层：角色 RT 内 / 骨骼世界变换→地图空间 2D ribbon / 独立 3D pass+合成 / 混合；处理 RT 边界、相机投影、2D y-sort/遮挡、像素风格、移动端性能
- 交付: 更新 `docs/2d-map-3d-trail-options.md` + 新增 `docs/2d-map-3d-trail-3to2-pipeline.md` + 交互 HTML 增加 3渲2 模式/架构图 + 截图；媒体
- 约束: 只研究/写文档，不改代码；原创图表；引用引擎文档；区分事实/推断；给默认推荐与决策树
- 指派: general-purpose worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261127-014/result.md
- 验证: Playwright（Chromium）file:// 加载 0 console/page error、0 外部资源；三栏切换/校准/深度代理/滑杆/矩阵 3渲2 预设/RT 计算器实测；1440 与 390px 无横向溢出；截图为 2× DPR

## T-20261127-013 · 调研：2D 地图角色移动的 3D 拖尾技术方案与可行性
- 来源: 飞书消息（2026-11-27，“类似幻唐志/梦幻西游手游的 2D 地图，角色移动时要 3D 拖尾特效，有哪些技术方案，评估可行性”）
- 类型: docs-research（2D/2.5D 渲染 / 拖尾 VFX / 移动端性能）
- 目标: 给出 3D 拖尾在 2D 地图中的可选技术路线、2D/3D 融合与排序/遮挡、移动端性能预算、引擎映射、分档推荐与 PoC 验收
- 交付: `docs/2d-map-3d-trail-options.md` + 交互式 HTML（对比矩阵/权重评分/筛选/方案卡）+ 截图；来源与事实/推断区分
- 约束: 只研究/写文档，不改代码；原创图表；不复制游戏素材；结论先行；覆盖 Unity/Cocos/Godot/Unreal/Three.js；移动端低端机可行性；给推荐而非罗列
- 指派: general-purpose worker（dispatcher）
- 状态: done

## T-20261125-006 · 沉淀「打击感」设计经验：浏漓顿挫与 Godot 实现参数
- 来源: 飞书消息（B 站《打击感从哪里来？杜甫一千年前就写过》，https://b23.tv/fyoa1l9，2026-11-25，2:58）
- 类型: docs-research
- 目标: 拆解视频的打击感层次（对手反应/刀停/声响/节奏），结合只狼、怪猎 0.2s 等案例，沉淀成可执行的 hit-feel 设计/审计 playbook、参数范围与 Godot 实现映射
- 交付: `docs/game-feel-hit-impact-playbook.md` + 交互 HTML 检查表 + `docs/templates/hit-feel-audit.md` + 截图；来源 URL/访问日期
- 约束: 只研究/写文档，不改代码；不复制视频/游戏素材；区分公开事实/作者观点/推断；参数给范围并标注来源；中文
- 指派: general-purpose worker（dispatcher）
- 状态: done

## T-20261121-040 · 续跑 Godot 程序化地图调研（T-020 重试）
- 线程: T-20261121-020（程序化地图）
- 父任务: T-20261121-020（failed）；原 T-021 阻塞于此
- 类型: docs-research
- 目标: 复用 T-020 失败前产物，补完 Godot 程序化地图技术方案/案例/2–3 个复刻目标 brief，解除 T-021 阻塞
- 交付: `docs/godot-procgen-survey.md` + 交互 HTML + 截图；明确 T-021 实现 brief
- 约束: 只调研/写 brief；案例可查证；区分 Godot 原生/插件/非 Godot；不复制素材；中文
- 指派: general-purpose worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261121-040/result.md
- 结论: 复用 T-020 已落盘正文并补完交付与复核。3 个 demo 在 Chrome 150 headless 实测 0 console error（CA 连通块 1 / BSP 21/21 可达 / 噪声 5 河 7 POI）；案例复核修正 7 项（Cassette Beasts 原文 404→Wayback、Dome Keeper 删未证实细节、Lumencraft 补 Steam 程序化证据、Brotato 补固定竞技场证据、Road to Vostok/ΔV 改为未证实、loothammer 改为 README MIT）；T-021 brief 已就绪（A：BSP+TileSet Terrain 64×48 ≤50ms；B：噪声生物群系 96×64 ≤100ms；C 可选）。微基准沿用 T-020 数据、未重跑（版本已复核）。
- 后续: T-20261121-021（复刻实现，依赖改为本任务）

## T-20261121-041 · 续跑 AI 半成品 4 步抢救法（T-028 重试）
- 线程: T-20261121-028（AI 半成品抢救）
- 父任务: T-20261121-028（failed）
- 类型: docs-research
- 目标: 复用失败前产物，完成 playbook + 交互 HTML + taste/clarify/judge 模板
- 交付: `docs/ai-half-finished-rescue-playbook.md` + 交互 HTML + `docs/templates/` + 截图；媒体
- 约束: 只调研/写模板；不复制《烬谷盗火录》素材；模板可直接用于 dispatcher/worker prompt；中文
- 指派: general-purpose worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261121-041/result.md
- 结论: 4 招落成 7 步 SOP + 10 层 triage + 3 模板；交互版含 triage 向导（12 症状/10 层/JSON 导出）、否决清单编辑器（本地保存/Markdown 导出）、裁判 rubric（5 套/加权/P0 门禁/反谄媚自检）；Chrome 150 交互自测 0 控制台错误。相对 T-028 新增 HTML、2 张截图与自测证据，正文方法结论不变。
- 后续: 无（T-028 线程收口）

## T-20261121-038 · 拆解「挑战极限，一局搞定，你能顶住几波进攻」并给复刻 brief
- 来源: 飞书消息（今日头条链接，https://m.toutiao.com/is/Xt1ba_Px_vo/，文章 ID 7690271997971939903，2026-11-22）
- 类型: docs-research
- 目标: 先识别链接里的游戏/演示与真实的波次进攻机制，再给可复刻的 Godot 波次生存 vertical slice brief
- 交付: `docs/wave-defense-teardown.md`（结论先行；游戏/来源识别；核心循环/波次/难度/升级/反馈；复刻范围与验收；IP 边界；来源）+ 截图；媒体
- 约束: 只研究/写 brief，不做实现；链接页无元数据，需尝试页面 JSON/yt-dlp/搜索交叉识别；不复制游戏素材/IP；不确定处明确标注
- 指派: general-purpose worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261121-038/result.md
- 结论: 链接是《奔奔王国》来源账号（疑似官方）的 182s 竖屏广告创意，不是完整实机；真实游戏开局约 3 波塔防后转城建/SLG，另有 20 波联盟活动；已给单场地 8 波 Godot 4.6 GL 复刻 brief（5 种敌人/2 种塔/3 个决策点/失败重开分数），并附 IP 边界与验收

## T-20261121-036 · 调研 · 小游戏换皮/重皮肤管线（B 站 BV16gs36aECJ）
- 来源: 飞书消息（B 站《同一个小游戏，一个晚上换了三套皮》，https://b23.tv/BxqFSUh，2026-11-21）
- 类型: docs-research
- 目标: 拆解“布局参考 → 风格模型洗 → 4K 修字 → 设定表切零件 → 文件名映射进游戏”的换皮流程，转成适用于本仓库的 reskin kit 规格与工具替代方案
- 交付: `docs/reskin-pipeline-teardown.md`（结论先行 + 步骤/参数 + 提示词模板 + 零件 manifest + 工具替代 + 验收 + IP 边界 + 来源）+ 交互 HTML 检查表 + 截图；媒体
- 约束: 只研究/写规格，不复制《末日小队》素材/界面；风格只做通用描述，不点名模仿在世艺术家；区分魔触（商业工具）与开源替代；不写入代码
- 指派: general-purpose worker（dispatcher）
- 状态: done

## T-20261121-033 · 调研 · 玩法创新方法与案例库（Game Designer 能力建设）
- 来源: 飞书消息（2026-11-21，“AI 做游戏越来越便宜，后续更需要玩法创新；策划 agent 是否具备，若不具备帮我推动积累”）
- 类型: docs-research
- 目标: 系统调研玩法创新的方法、案例与评估/验证流程，产出 game-designer 可复用的创新框架、评分表、案例库与针对当前项目的 idea seeds
- 交付: `docs/design/gameplay-innovation-research.md`（结论先行 + 方法/案例/评分/流程/反模式 + 来源）+ 交互 HTML（约束卡/评分器）+ 截图；媒体
- 约束: 只调研/写方法，不改代码；案例必须可查证（Balatro/Slay the Spire/Baba Is You/Outer Wilds/Hades 等），区分事实/推断；不复制 IP
- 指派: general-purpose worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261121-033/result.md
- 备注: 10 个案例 / 24 个 idea seeds / 3 个一页 brief；交互版含约束卡随机器、五项评分器、案例卡；已发 2 张截图到飞书。

## T-20261121-032 · 调研 · 鬼灭「无限城」AI 3D 动作游戏 + MotionStage 工具
- 来源: 飞书消息（B 站《7.9万人玩过的鬼灭游戏，我是怎么用 AI 做出来的｜附开源动作工具》，https://b23.tv/MsgL53G，2026-11-21）
- 类型: docs-research
- 目标: 拆解作者用 AI 做 3D 动作游戏的流程/三个坑，并核实开源工具 MotionStage（MIT）的能力与接入方式，给本仓库 3D 动作/Blender 管线建议
- 交付: `docs/motion-stage-and-ai-3d-game-teardown.md`（结论先行 + 流程/坑 + MotionStage 技术/许可/导出 + 接入方案 + IP 边界 + 来源）+ 工具截图/证据；媒体
- 约束: 只研究，不复制鬼灭 IP/游戏素材/角色；MotionStage 为 MIT，可研究/试用但保留许可；不改游戏代码；区分作者自述与验证
- 指派: general-purpose worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261121-032/result.md

## T-20261121-030 · 调研 · Blender 二次元女性角色管线（供美术 Agent 能力建设）
- 来源: 飞书消息（2026-11-21，“如果不具备，调研怎么把这个能力补全到美术 agent，持续迭代到接近原神品质”）
- 类型: docs-research
- 目标: 调研可复现的 Blender 二次元可爱女性角色管线（比例/脸/眼/发/服装、建模/拓扑/UV/贴图、toon/描边、绑定、导出、验收），并给出 agent skill/toolkit 设计
- 交付: `docs/agent-capabilities/blender-anime-pipeline.md`（结论先行 + 管线对比 + 许可/版本 + 质量分级 + skill 草案 + 来源）+ 截图；不写游戏代码
- 约束: 只调研；优先开源/免费工具；核实插件许可与 Blender 3.4/4.2 兼容；区分“可达风格化”与“原神级生产管线”；不复制 IP；面向 Intel HD 渲染限制
- 范围补充: 必须覆盖 Tripo 图生 3D（API/计费/输出/接入），并与 TripoSR 等方案对比
- 指派: general-purpose worker（dispatcher）
- 状态: done
- 线程: T-20261121-029（能力建设）
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261121-030/result.md

## T-20261121-028 · 调研 · AI 半成品游戏 4 步抢救法（B 站 BV1AVs461EFQ）
- 来源: 飞书消息（B 站《AI给的半成品差点意思？4招妙手回春！》，https://b23.tv/VmLeMCN，2026-11-21）
- 类型: docs-research
- 目标: 拆解视频 4 个方法（分层诊断、先问清楚、否决清单=taste、AI 互评/中立裁判），转成适用于本仓库多 agent 流水线的 SOP、模板与验收清单
- 交付: `docs/ai-half-finished-rescue-playbook.md` + 交互 HTML（triage 向导/否决清单/裁判 rubric）+ `docs/templates/` 模板 + 截图；来源
- 约束: 只调研/写模板，不改代码；不复制《烬谷盗火录》素材；区分视频观点与验证；模板要能直接用于 dispatcher/worker prompt
- 指派: general-purpose worker（dispatcher）
- 状态: failed（已由 T-20261121-041 续跑收口）
- 后续: T-20261121-041（failed 重试；补齐交互版/截图/自测）

## T-20261121-027 · 调研 · 独立开发者 10 个开源游戏工具链（B 站 BV11D4j64Eh3）
- 来源: 飞书消息（B 站《一个人做游戏：引擎、美术、3D、配音、NPC，10 个开源工具全覆盖》，https://b23.tv/AYWbnRR，2026-11-21）
- 类型: docs-research
- 目标: 核实视频提到的 10 个开源工具的许可/能力/成熟度/硬件/集成成本，给出适合本仓库的采用矩阵与最小工作流
- 交付: `docs/open-source-solo-gamedev-toolkit.md`（结论先行 + 工具对比表 + 采用矩阵 + 风险/许可 + 来源）+ 交互 HTML（工具筛选/管线图）+ 截图；媒体
- 约束: 只调研不安装/不改造；以官方仓库/文档核实版本与许可；区分视频 claim 与已验证事实；AI 语音/美术注意版权与肖像/声音授权；中文
- 指派: general-purpose worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261121-027/result.md
- 结论: 本仓库主线 Godot + Blender；Whisper/OpenVoice/TripoSR/ComfyUI/SB3/Ren'Py 值得按需评估；ML-Agents（锁 Unity 6）与 RVC（声音授权风险）不进主线；ComfyUI/TripoSR 在本机 Intel Mac 需云端 GPU。视频 claim “TripoSR A100 <0.5s”“OpenVoice V2 MIT 免费商用”已用官方 README 核实。

## T-20261121-020 · 调研 · Godot 程序化地图生成技术方案与优秀案例
- 来源: 飞书消息（2026-11-21，“godot在程序化地图生成这块有哪些技术方案，以及优秀效果案例然后复刻”）
- 类型: docs-research
- 目标: 系统调研 Godot 4.6 程序化地图生成的技术方案与优秀效果案例，给出 2–3 个可复刻目标与实现 brief（含参数/验收/许可）
- 交付: `docs/godot-procgen-survey.md`（结论先行 + 技术对比表 + 案例表 + 推荐 + brief）+ 交互式 HTML + 截图；来源 URL/访问日期
- 约束: 只调研不改进游戏代码；区分 Godot 原生/插件/非 Godot 可移植；案例必须可查证，标注许可；不复制版权素材；面向 Godot 4.6 GL Compatibility / Intel HD
- 指派: general-purpose worker（dispatcher）
- 状态: failed → 产物由 T-040 补完（2026-11-22）
- 产出: 正文 HTML 在失败前已落盘；T-040 补齐截图/复核/交付，见 `docs/godot-procgen-survey.md` §7.4
- 备注: 失败原因 `API Error: Connection closed mid-response`；`docs/godot-procgen-survey.md` 与 HTML 当时已写入（16:38/16:41）但未截图、未发送、未提交
- 后续: T-20261121-021（复刻实现）、T-20261121-022（3D 海岛 deep dive）

## T-20261121-022 · 调研 · Godot 3D 海岛生成方案（T-020 follow-up）
- 来源: 飞书消息（2026-11-21，“帮我调研下 godot 如何生成 3d 海岛”）
- 线程: T-20261121-020（程序化地图调研）
- 父任务: T-20261121-020；不硬依赖（可与 T-020 并行；若 T-020 报告已出则复用其结论）
- 类型: docs-research
- 目标: 聚焦 Godot 4.6 的 3D 海岛生成：高度场/岛屿遮罩/噪声/侵蚀、网格与碰撞、水面/海岸、植被散布、LOD/分块、性能与插件选型；给可落地实现方案
- 交付: `docs/godot-3d-island-survey.md`（结论先行 + 方案对比 + 推荐栈 + MVP 步骤/参数/验收 + 来源）+ 交互 HTML（高度场/岛屿遮罩/海岸线可视化）+ 截图
- 约束: 只调研不写游戏代码；区分 Godot 原生/插件/非 Godot；核实许可与版本；面向 GL Compatibility / Intel HD；不复制版权素材
- 指派: general-purpose worker（dispatcher）
- 状态: done
- depends_on: []
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261121-022/result.md
- 结论: 默认高度场路线（257² 高度场 / 8×8 分块 / HeightMapShape3D / 预生成岸线深度图水面）；低多边形为风格化备选；体素只作后续扩展；实测 257² 生成约 1.0–1.6 s（不含侵蚀），侵蚀需离线

## T-20261121-010 · 调研 · 回合制游戏法术表现性能分析与审计方法
- 来源: 飞书消息（2026-11-21，“回合制游戏的法术表现性能分析审计一般如何处理”）
- 类型: docs-research
- 目标: 调研业界对回合制游戏法术/VFX 表现做性能分析与审计的通用做法，形成可套用到 `godot-battle/` 的审计协议、预算表与验收门槛
- 交付: `docs/spell-vfx-performance-audit.md`（结论先行 + 四层拆分 + Godot/Unity/Unreal/Three.js 映射 + 测量项/工具链/流程/门槛/报告模板）+ 交互式 HTML 检查表 + 截图；来源与访问日期
- 约束: 只调研不改进游戏代码；区分公开事实与推断；不复制素材；面向 Godot 4.6 GL Compatibility / Intel HD 6000 与移动档位；中文
- 指派: general-purpose worker（dispatcher）
- 状态: done

## T-20261120-001 · 拆解 Unity 仿绝区零 Demo
- 来源: 飞书消息（B 站 BV1FVsp6FELe，2026-11-20）
- 类型: docs-research
- 目标: 拆解「Unity | 2027届-仿绝区零Demo」的战斗、动画、渲染、UI 与制作范围，输出可复刻方案
- 交付: `docs/zzz-unity-demo-teardown.md` + 交互 HTML（复用现有设计系统）+ 截图；来源/时间点
- 约束: 只研究，不在本机安装 Unity；不复制视频/游戏素材；引用创作者/仓库；图表原创
- 指派: detached general worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261120-001/result.md

## 队列

（空）

## 已完成

## T-20261119-004 · 拆解 Windows 双击安装 APK 的开源项目
- 来源: 飞书消息（B 站 BV1XcsK6AEFs，2026-11-19）
- 类型: docs-research
- 目标: 识别视频中的 GitHub 开源项目，拆解它让 Windows 双击 APK 安装的原理、依赖、兼容性、安全风险与可复现步骤
- 交付: `docs/apk-on-windows-teardown.md` + 交互 HTML（复用现有设计系统）；来源/时间点；HTML 截图
- 约束: 只做研究，不在本机安装 Windows 工具；引用原始仓库/文档；不复制视频画面/素材；不确定处明确标注
- 指派: detached general worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261119-004/result.md

## T-20261119-001 · 拆解 Rogue 程序化关卡生成算法
- 来源: 飞书消息（B 站 BV14Un16fEvz，2026-11-19）
- 类型: docs-research
- 目标: 拆解视频中的程序化关卡生成算法，输出技术讲义 md + 交互 HTML，并给出可在代码/Godot 中复刻的最小算法清单或示例
- 交付: `docs/procedural-generation-teardown.md`、`docs/procedural-generation-teardown-交互版.html`；可选最小算法 demo；结构校验/截图
- 约束: 只研究算法与设计思路；图表/文字原创，不复制视频画面/素材；需标注视频时间点与来源
- 指派: general-purpose
- 状态: done
- 产出: 上述 md/html；`docs/procedural-generation-demos/{generators.py,verify.py}`（ALL_GENERATORS_OK、21 seeds 连通）；`docs/shots/procedural-generation*.png`
