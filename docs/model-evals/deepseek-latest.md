# DeepSeek 最新模型调研：DeepSeek-V4.1-Flash-1214（2026-12-14）

> **一句话结论**：DeepSeek 在 **2026-12-14（检索当天）** 发布并开源了 **DeepSeek-V4.1-Flash-1214**——上一代 `DeepSeek-V4.1-Flash-1017` 的同一架构检查点更新，**763B 总参 / 16B 激活（解码）/ 1M 上下文 / 原生多模态 / MIT 许可**，由 NVIDIA GPU 与华为昇腾 950DT **联合训练**。官方主打 **Agent（并行工具调用 + Computer Use）+ 长程任务 + 端到端耗时**，API 模型名仍是 `deepseek-flash`、价格不变（空闲 ¥0.02/¥1/¥4，高峰 ×2，每百万 token）。官方自报 5 项基准全面超过 1017（如 Terminal-Bench 4.1 39.2 → 61.1），但**全部为厂商自测、尚无独立复评**；前代 1017 的第三方评测（Artificial Analysis 45 分、幻觉率偏高）是当前最可信的外部参照。
>
> **检索日**：2026-12-14（北京时间，发布公告同日晚间）。**来源**：官方 API 变更日志 / 定价页 / Hugging Face 模型卡 + 主流媒体与 HN 讨论；关键数字均附链接与访问日期（§7）。
> **边界**：严格区分【官方事实】【第三方】【推断】；未做实测（只调研不写代码）；不把官方自报跑分当独立结果。
> **交互版**：[deepseek-latest.html](deepseek-latest.html)（单文件、无外部 CDN；含基准对比、晚高峰成本计算器、证据筛选）。
> **线程**：延续 T-20261211-002（MiniMax M4 Godot 实测，`minimax-m4-godot.md`）的模型评估线程；本篇补齐 DeepSeek 侧最新发布的官方事实与同代竞品位置。

---

## 效果展示

> 以下截图来自**本文交互页**（真实 Chromium 渲染，Playwright 实测 0 console error / 0 外部请求）。

![DeepSeek-V4.1-Flash-1214 交互页首屏（1440px）](shots/04-deepseek-hero-1440.png)

![官方定价与单任务成本计算器（1440px）](shots/05-deepseek-bench-1440.png)

![移动端 390px 无横向溢出](shots/06-deepseek-mobile-390.png)

---

## 0. 结论先行

1. **确实发了新模型**：2026-12-14，**DeepSeek-V4.1-Flash-1214** 上线网页/App/API，同步在 Hugging Face / ModelScope 放权重（MIT）。它是年度命名检查点（`1017` → `1214`），**不是新架构大版本**——社区等的 **V4.1 Pro 截至检索日仍未发布**（官方定价页只有 deepseek-flash 与 deepseek-v4-pro→V4-Pro-0813）。【官方事实】
2. **规格**：MoE + Causal Encoder-Decoder，**552B 主干** + 196B Engram 条件记忆 + 视觉塔；HF 权重元数据合计 **763.2B 参数**；**prefill 激活 8B / decode 激活 16B**；**1M 上下文**、API 最大输出 **384K**；原生图像理解；权重 FP8 + 专家 FP4（HF 仓库 48 个 safetensors，约 **510 GB**）。【官方事实】
3. **官方自报全面进步（相对 1017）**：Terminal-Bench 4.1 **39.2 → 61.1**；Terminal-Bench Science 0.1 **11.3 → 46.5**；SWE-sweep **4.9 → 13.1**；OSWorld V2.1 **74.9 → 83.3**；THU-ResearchMath **42.7 → 65.7**。同表里它**打平/超过 MiniMax M4 与 Kimi K3.1 Pro 多数项**（SWE-sweep 13.1 为全表最高），但 **OSWorld 低于 Claude Opus 5.5（87.2）**、**研究数学/科学基准明显低于 GPT-6.2 Sol（86.2）与 Opus 5.5（81.3）**。全部是官方自测（Claude Code 框架），**无独立复评**。【官方事实 + 口径】
4. **发布重点不是"更会答题"，而是 Agent 工程**：① **并行工具调用**——总输出长度相当，但等待工具返回的轮次/时间大减，端到端更快（官方 Pareto 图：DeepSWE v1.1 约 0.33h 到 ~83%，1017 要 0.85h；Terminal-Bench 4.1 61.1% 用时 ~1.02h，1017 38.5% 要 ~1.50h，第三方读图转述）；② **Computer Use（CUA）**——支持 DeepSeek Harness 0.3.0-rc2、Codex、Claude Code、OpenCode，后端 DSH CUA / Trycua / Codex CUA；③ **从零建项目**（官方举例 three.js+GLSL 的金属鹈鹕骑钻石自行车、视频→3D 场景重建）；④ **自改进**（算子/训练框架）。【官方事实】
5. **训练信号**：官方明确说 V4.1 Flash **由 NVIDIA GPU 与华为昇腾 950DT 联合训练**；新增两个内部评测集 Internal-RSI-Infra-Bench 与 Internal-Ascend-Kernel-Bench（1214 分别 48.1% / 65.3%，后者相对 1017 的 50.0% 提升，算子生成效率 3.57×，第三方转述官方口径）。这是"国产算力从推理适配延伸到联合训练"的标志性表述。【官方事实 + 第三方转述】
6. **价格没变、且分忙闲**：`deepseek-flash`（现由 1214 提供服务）每百万 token——输入缓存命中 **空闲 ¥0.02 / 高峰 ¥0.04**；缓存未命中 **¥1 / ¥2**；输出 **¥4 / ¥8**（美元 $0.003/$0.006、$0.15/$0.30、$0.60/$1.20）。**高峰 = 北京时间周一至周五 9:00–12:00、14:00–18:00（法定节假日除外）**，其余全为空闲半价。并发 2500。【官方事实】
7. **第三方参照还停留在 1017**：Artificial Analysis 给 1017 智能指数 **45 分（开源并列第二）**、单任务成本 $0.26，但 **AA-Omniscience 非幻觉率仅 33%（即应拒答的问题有 67% 会编）**；Code Arena / Agent Arena 曾拿"开源第一"。**截至检索日未发现 1214 的独立评测**；HN 讨论（54 分）对官方表持"等独立验证"态度，对 token 效率表示肯定。【第三方】
8. **对我们的意义：不用切换，已经在用**。我们 worker 走 `ANTHROPIC_BASE_URL=https://api.deepseek.com/anthropic` + 模型名 `deepseek-flash`，**未钉版本 → 已自动路由到 1214**，价格不变。按我们 98%+ 上下文/缓存读取的用量结构，成本大头是缓存命中（¥0.02–0.04/M）+ 输出（¥4–8/M）；一个"输入 100M（96% 命中）+ 输出 2M"的典型任务约 **空闲 ¥13.9 / 高峰 ¥27.8**。**建议**：① 不换模型，直接观察下一批常规任务的回归；② 重活尽量排空闲时段（12:00–14:00、18:00 后、周末）；③ 调研类任务继续强制交叉核对来源（幻觉短板）；④ CUA 可小范围试点，但先别进关键路径。【推断 + 本仓库数据】

---

## 1. 这次发布是什么（官方事实）

### 1.1 一页纸速览

| 项 | 内容 | 来源 |
| --- | --- | --- |
| 发布日期 | **2026-12-14**（网页/App/API 同步切换） | 官方变更日志（访问 2026-12-14） |
| 版本名 | **DeepSeek-V4.1-Flash-1214**（命名日期戳，接 `DeepSeek-V4.1-Flash-1017`） | 同上 |
| API model 名 | `deepseek-flash`（调用方式、价格不变；旧名 `deepseek-v4-flash`、`deepseek-v4-flash-vision-exp` 仍可调用但均路由到 1214、按 Flash 计费） | 官方定价页 |
| 形态 | 多模态 MoE + 推理/Agent 模型；原生图像理解；思考/非思考双模式（默认思考）；推理强度连续可调 **1–100** | HF 模型卡 / 定价页 |
| 架构 | Causal Encoder-Decoder（CED）：40 层 = 20 层 causal encoder + 20 层 decoder；CSA2 稀疏注意力（Full/Reindex/Reuse 三模式）+ 分层稀疏索引器；FP4 主 KV 缓存（**890 B/token**）；SWA Bounded Replay；mHC；**Engram 条件记忆 196B**；DSpark 投机解码 | HF 模型卡（V4.1-Flash） |
| 参数 | 主干 **552B**；**激活 8B（prefill）/ 16B（decode）**；MoE 每层 1 共享专家 + 384 路由专家、激活 6 个；HF safetensors 元数据合计 **763,205,315,794（≈763B）** | HF 模型卡 / HF API |
| 上下文 / 输出 | **1M tokens** 上下文；API 最大输出 **384K**；推荐 `max_tokens ≥ 256K` | 定价页 / 模型卡 |
| 视觉 | DeepSeek-ViT（32 层、patch 14、3×3 pixel-unshuffle，自研从零训练）+ 2 层 MLP projector；预训练 45T tokens | HF 模型卡 |
| 训练硬件 | **NVIDIA GPU + 华为昇腾 950DT 联合训练** | 官方变更日志（中英一致） |
| 开源 | **MIT 许可**；HF + ModelScope 权重（48 个 safetensors，约 **510 GB**；含 FP8 主权重、FP4 专家、I8/Engram 表）；参考推理代码 + `deepseek-recipe`（Rust/Python prompt 编码） | HF 模型卡 / HF 文件树 |
| 并发限制 | 2500（Flash） | 定价页 |
| 竞品对照（官方表） | MiniMax M4、Kimi K3.1 Pro、GPT-6.2 Sol、Claude Opus 5.5 | HF 模型卡（1214） |

> 参数口径小注：第三方（智源社区转述）指出 552B + 196B = 748B 与 HF 页的 763B 差约 15B；HF safetensors 分项为 `F8_E4M3 204B + I8 557B + BF16 1.98B + F32 42M ≈ 763B`。两个数都来自公开页面，拆分口径不同，本文并列呈现。

### 1.2 发布节奏（DeepSeek 2026 年时间线）

| 日期 | 事件 | 来源 |
| --- | --- | --- |
| 2025-12-01 | DeepSeek-V3.2（上上代；V4 之前最后一个大版本） | 官方变更日志 |
| 2026-04-24 | **DeepSeek-V4**：V4-Pro（1.6T 主干/49B 激活）+ V4-Flash（284B/13B）上线 API | 官方变更日志 |
| 2026-07-31 | V4-Flash 正式版（0731，仅重后训练，架构/规模不变） | 官方变更日志 |
| 2026-08-13 | V4-Pro GA（`deepseek-v4-pro` → V4-Pro-0813）；谷/峰定价上线；思考档 low/high/max | 官方变更日志 |
| 2026-08-21 | V4-Flash-Vision-Exp（实验性多模态） | 官方变更日志 |
| **2026-09-10** | **DeepSeek-V4.1-Flash**：新架构家族最小模型，552B 主干、原生多模态、1M 上下文、MIT 开源 | 官方变更日志 / HF |
| 2026-10-17 | **V4.1-Flash-1017**：小版本更新，推理/代码/Agent/视觉基准提升（HLE 42.6、TB4.0 42.3、DeepSWE 77.0）；同日开放自研搜索 API | 官方变更日志 / HF |
| 2026-11-13 | 开放全套应用 API（web search / 文件输入 / URL 阅读 / 语音 / 安全） | 官方变更日志 |
| **2026-12-14** | **DeepSeek-V4.1-Flash-1214**（本文主角） | 官方变更日志 / HF |
| 未发布 | **V4.1 Pro**：社区多次传闻（9 月底灰度、11 月底"训练完成"、12 月 3-4 日、"V5/V4.2" 被辟谣），**截至 2026-12-14 官方定价页/变更日志/HF 均无 V4.1 Pro** | 定价页 / 腾讯云 / MorphLLM |

### 1.3 1214 相对 1017 的四个更新点（官方口径）

1. **性能–时间 Pareto 改进**：5 项基准大幅提升（§2.1）；"在总输出长度相近的情况下，用**并行工具调用**显著减少等待工具返回的次数与时间，极大缩短端到端任务耗时"。
2. **Computer Use（CUA）**：授予权限并给出清晰指令后，模型可后台操作电脑、读取屏幕信息、执行多步操作；支持 **DeepSeek Harness（需 ≥0.3.0-rc2）、Codex、Claude Code、OpenCode**；适配 **DSH CUA / Trycua / Codex CUA** 后端。
3. **更强的从零建项目与"自改进"**：更少提示/参考素材构建完整项目（含 3D 建模、从视频重建动态场景）；算子编写、基础设施/框架设计等"模型自我训练"能力增强；新增内部评测集 **Internal-RSI-Infra-Bench**、**Internal-Ascend-Kernel-Bench**。
4. **官网/App/API 同步、不涨价、不换调用方式**；权重 MIT 开放（HF + ModelScope）。

---

## 2. 能力：官方基准、第三方评测与局限

### 2.1 官方基准表：1214 vs 1017 vs 四家竞品【官方自报，未经独立复评】

> 来源：HF 模型卡 `DeepSeek-V4.1-Flash-1214`（访问 2026-12-14）；加粗为行内最优（此处用 **粗体** 标注）。

| Benchmark | **DS-V4.1-Flash-1214** | DS-V4.1-Flash-1017 | MiniMax M4 | Kimi K3.1 Pro | GPT-6.2 Sol | Claude Opus 5.5 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Terminal-Bench 4.1 | **61.1** | 39.2 | 56.6 | **68.2** | 61.5 | 66.4 |
| Terminal-Bench Science 0.1 | 46.5 | 11.3 | 42.9 | 38.1 | **67.1** | 63.3 |
| SWE-sweep | **13.1** | 4.9 | 3.9 | 2.9 | 11.6 | 10.1 |
| OSWorld V2.1 | 83.3 | 74.9 | 80.0 | 79.6 | 75.5 | **87.2** |
| THU-ResearchMath | 65.7 | 42.7 | 44.3 | 53.9 | **86.2** | 81.3 |

**口径与读法（重要）**：

- 官方注：Coding Agent 基准用 **Claude Code 框架**测试；THU-ResearchMath 是**清华大学 65 道研究级数学题私有测试集**；所有分数为 DeepSeek 自报。
- 转载数字有细微出入（部分中文稿写 1017 的 TB4.1 = 38.9，模型卡为 39.2；HN/Reddit 转帖的表与模型卡也有 1–2 处不一致），以 HF 模型卡原文为准。
- 官方自己的定位：**"与参数规模数倍于它的开源模型整体相当，但仍落后领先闭源模型"**——表里也确实是"开源/国产组领先、绝对前沿未超"：TB4.1 与 GPT-6.2 Sol 基本持平（61.1 vs 61.5）、SWE-sweep 全表第一；但 TB Science / 研究数学落后 GPT-6.2 Sol 约 20 分。
- 第三方批评（llmmatchmaker，2026-12-14）：对比表**未列入 3 天前发布的 GPT-6.3 Astra、Claude Fable 5.2、Gemini 4 Neon**；且换 harness / 工具策略 / 超时 / effort 都会影响分数，只能在同一基础设施下横比。
- **截至检索日，未发现 Artificial Analysis / LMArena 等对 1214 的独立评分**（AA 最新可查的是 1017）。

**官方 Pareto（耗时）主张**（第三方 deepseekv4pro.com 读图转述，原始图在 HF 模型卡 `assets/dsv41_pareto.png`）：DeepSWE v1.1 上 1214 约 **0.33 h 达 ~83%**，1017 需 0.85 h 才 ~80.4%；Terminal-Bench 4.1 上 1214 Max effort **61.1% / ~1.02 h**，1017 为 38.5% / ~1.50 h；1214 的 Low effort（47.9% / 0.62 h）也高于 1017 Max。【官方图 + 第三方转述】

### 2.2 前代基准（对照用）【官方自报】

| 基准 | V4.1-Flash（09-10） | V4.1-Flash-1017（10-17） | 1214（12-14） |
| --- | ---: | ---: | ---: |
| GPQA Diamond | 90.9 | — | — |
| HLE（无工具） | 36.8（纯文本 39.1*） | 42.6（44.0*） | — |
| HLE（带工具） | 63.9 | — | — |
| Codeforces Rating | 3471 | — | — |
| MathArena Apex | 65.6 | 72.1（Apex Bench v1.1） | — |
| Terminal-Bench 2.1 | 90.6 | — | — |
| Terminal-Bench 3.0 | 30.0 | — | — |
| Terminal-Bench 4.0 | 31.2 | 42.3 | —（1214 改测 4.1） |
| DeepSWE v1.1 | 74.2 | 77.0 | —（1214 改测 SWE-sweep） |
| NL2Repo-Bench | 65.4 | 68.2 | — |
| ProgramBench | 20.3 | 29.1 | — |
| Automation-Bench | 54.8 | 60.5（v1.0.6） | — |
| Agents' Last Exam | 31.8 | 35.4 | — |
| Terminal-Bench 4.1 / Science 0.1 / SWE-sweep / OSWorld V2.1 / THU-ResearchMath | — | 39.2 / 11.3 / 4.9 / 74.9 / 42.7 | **61.1 / 46.5 / 13.1 / 83.3 / 65.7** |

> 注意：1214 的 5 项与 1017 的 11 项不是同一套基准，不能直接拼成"进步百分比"；只有两版都有的行（§2.1）可逐项对比。* 为 HLE 纯文本子集。

### 2.3 内部 RSI 评测（官方口径，第三方转述）

| 内部基准 | DeepSeek-V4-Pro | Flash-1017 | Flash-1214 |
| --- | ---: | ---: | ---: |
| Internal-RSI-Infra-Bench（分布式并行/RL 基础设施/Agent Harness/容错存储/集群排障） | 28.8% | 41.5% | **48.1%** |
| Internal-Ascend-Kernel-Bench（昇腾 950DT 复杂算子编写） | 6.7% | 50.0% | **65.3%** |

另：1214 的算子生成效率相对 1017 为 **3.57×**。两个测试集均为 DeepSeek 自建、基线是自家模型，只能读作"厂商自测的进步轨迹"，不是独立榜单（来源：deepseekv4pro.com 转述官方公告；IT 之家也报道了内部评测集设置）。【官方口径 + 第三方转述】

### 2.4 第三方评测与口碑（主要是 1017 代；1214 尚无独立复评）

| 来源 | 对象 | 结论 | 备注 |
| --- | --- | --- | --- |
| Artificial Analysis（2026-10-20，智源社区转述） | 1017（max） | 智能指数 **45 分**（比 9 月版 +6），开源权重**并列第二**（与 GLM-5.3 同分，MiMo-V2.6-Pro 46 分第一，Opus 5.5 约 58）；**单任务成本 $0.26**；输出速度 230.4 tok/s | 同文指出 MiMo-V2.6-Pro（$0.13）与 GPT-6.1 Sol medium（48 分，$0.21）更强且单任务更便宜 |
| AA-Omniscience（4sysops / Tom's Hardware / 智源转述） | 1017 | 非幻觉率 **4% → 33%**、准确率 43% → 46%，该项指数 −5 → +5；即**"本该拒答的题有 67% 会编"**；净得分仅 +5（前沿模型 42+） | 最大短板；适合"输出可验证"的任务（代码、带人工复核的 OCR/格式转换） |
| Code Arena（WebDev）/ Agent Arena | 1017（2026-10-17） | Code Arena **1670 分**、开源第一、总榜约第 12；Agent Arena **开源第一**、总榜约第 11（7,500+ 真实会话、净提升 +5.1%、中位成本 $0.20/任务）；Arena 称未发现工具幻觉问题 | "净提升"基线未定义（智源社区提出疑问）；与 AA 成本口径不同不可直接比 |
| HN 讨论《DeepSeek-v4.1-Flash-1214 weights are out》（54 分，2026-12-14） | 1214 | 正面：`improved token efficiency, amazing`、`in case you missed this, the model is out`；谨慎：对自报基准、"是否真这么强"持观望；讨论"是否把 4.2 藏起来"——回复解释版本号只用于架构变化，1214 是同架构新 checkpoint | 无实测数据，属社区情绪 |
| Hugging Face 讨论区 / 社区帖 | V4.1-Flash 系列 | 褒贬都有：有人称 1017 已能承担多数日常编码/安全审查工作、性价比极高；也有帖子抱怨回复连贯性、指令遵循（不复述用户要求）与工具调用格式问题 | 个体反馈，未核验；不能当基准 |
| Tom's Hardware（1017 评测） | 1017 | 更聪明、更便宜（KV 缓存 1/4 HBM、1/8 SSD），但 **agentic 工作负载下更易幻觉** | 与 AA 结论一致 |
| 第三方小样本 harness 研究（orcarouter 引述，未同行评审） | V4.1-Flash | 同一模型在 Claude Code（9.3/16）、Codex（8.9）、OpenCode（5.9）等不同 harness 下排名差异大；样本仅 10 题/harness | 样本小、配置有争议；仅提示"harness 敏感" |

**口碑小结**：国内/海外媒体（IT 之家、腾讯云、ixbt、iphones.ru 等）几乎都是转述官方稿，标题偏正面（"能直接操控电脑，干活快一半还不涨价"）；**真正有方法的外部评测仍停留在 1017**，且一致指向同一结论——**编程/Agent/性价比强，开放事实题幻觉重**。

### 2.5 已知局限与风险

- **无独立复评**：1214 的 5 项基准全为官方自报，评测框架（Claude Code）与 effort 设置由厂商选；第三方对照表缺 GPT-6.3 Astra / Fable 5.2 / Gemini 4 Neon。
- **幻觉/校准**（1017 代实测）：应拒答问题 67% 编造，净得分仅 +5；1214 未公布 AA-Omniscience 新数据，是否改善未知。
- **复杂推理仍非顶尖**：HLE 42.6（1017）远低于 Opus 5.5（56.3）；THU-ResearchMath 65.7 vs 86.2；Terminal-Bench Science 46.5 vs 67.1。
- **指令遵循/连贯性**：社区反馈（未核验）有"为简化代码擅自删需求""工具调用格式自创"等个案；结合 1017 的 agentic 幻觉报告，长程自治仍需 QA 门禁与可验证输出。
- **自托管门槛高**：权重约 510 GB（FP8/FP4），不是消费级显卡的"本地模型"；官方只给参考推理实现（非生产 serving），社区量化/引擎兼容性有报错案例（basalt 0.6.1 + IQ2_XXS 答非所问，未核验）。
- **静默升级**：不钉版本的 `deepseek-flash` 自动切新模型，行为可能变化（工具调用策略、输出风格），需要用回归任务盯。
- **V4.1 Pro 传闻≠事实**：官方无任何 V4.1 Pro 卡片/价格/权重；规划时不要把传闻当承诺。

---

## 3. 价格与可用性（官方事实，2026-12-14）

### 3.1 官方 API 定价（每百万 tokens）

| 模型（版本） | 输入 · 缓存命中 | 输入 · 缓存未命中 | 输出 | 并发 |
| --- | ---: | ---: | ---: | ---: |
| **`deepseek-flash`** → DeepSeek-V4.1-Flash-1214 | 空闲 **¥0.02** / 高峰 ¥0.04（$0.003 / $0.006） | 空闲 **¥1** / 高峰 ¥2（$0.15 / $0.30） | 空闲 **¥4** / 高峰 ¥8（$0.60 / $1.20） | 2500 |
| `deepseek-v4-pro` → DeepSeek-V4-Pro-0813 | 空闲 ¥0.15 / 高峰 ¥0.30（$0.022 / $0.044） | 空闲 ¥4.5 / 高峰 ¥9（$0.66 / $1.32） | 空闲 ¥13.5 / 高峰 ¥27（$1.98 / $3.96） | 500 |

- **高峰时段**（北京时间）：周一至周五 **9:00–12:00、14:00–18:00**（中国法定节假日除外）；其余时段、周末、法定节假日全天为**空闲**（= 高峰半价）。英文页等价表述为 UTC 01:00–04:00 / 06:00–10:00 周一至周五。
- **其他计价**：Search API / Fetch API 每千次成功请求 ¥5（$0.75）；文件解析/OCR 每千页 ¥1.5（$0.225）；TTS 每万字符 ¥3（限时 5 折 ¥1.5）；ASR 每小时 ¥0.78（限时 5 折 ¥0.39）。自 2026-11-18 12:00（北京）起，调用模型时服务端触发的搜索/抓取工具本身不再计费，结果拼进上下文按 token 计费。
- **API 接口**：OpenAI 格式 `https://api.deepseek.com`；Anthropic 格式 `https://api.deepseek.com/anthropic`。支持 JSON Output、Tool Calls、Responses API、Anthropic API、对话前缀续写（Beta）、FIM（仅非思考模式）；**图像理解仅 Flash 支持，Pro 不支持**。
- **思考模式**：默认开启思考；支持非思考/思考切换；V4.1 Flash 推理强度可连续调 1–100。

### 3.2 开源自托管

| 项 | 内容 |
| --- | --- |
| 许可 | **MIT**（仓库与权重） |
| 仓库 | Hugging Face `deepseek-ai/DeepSeek-V4.1-Flash-1214`；ModelScope 同名镜像 |
| 权重格式/体积 | 48 个 safetensors，约 **510 GB**；safetensors 元数据：F8_E4M3 204B + I8 557B + BF16 1.98B + F32 0.04B = **763.2B**；`config.json` 量化：`fp8`（block 32×32，`ue8m0` scale），专家 `fp4` |
| 附带代码 | `encoding/`（prompt 编码参考实现 + 5 组测试）、`chat_template.jinja`、`inference/`（权重转换 `convert.py`、参考 `model.py`/`generate.py`，多卡 `MP=8`，支持 `--expert-dtype fp4`）、`deepseek-recipe`（Rust/Python 协议工具） |
| 推荐采样 | `temperature=1.0`、`top_p=1.0`（9 月卡为 0.95 或 1.0）、`context_window=1M`、`max_tokens ≥ 256K` |
| 本地可行性 | **不是"一张消费卡能跑"的模型**：约 510 GB 权重；社区报告在 256 GB RAM + Radeon R9700 上跑量化 1017 约 30 tok/s（HN 讨论），或 128 GB M5 Max + SSD 流式；官方只提供参考推理实现，非生产 serving |

### 3.3 可用渠道

- 官方网页 / App / API（`deepseek-flash` 已指向 1214；旧名 `deepseek-v4-flash`、`deepseek-v4-flash-vision-exp` 也路由到 1214 按 Flash 计费）。
- 云厂商/第三方托管（1017 代已有：阿里云百炼 Model Studio、Fireworks、Baseten、DeepInfra、wafer_ai、Cloudflare；1214 的第三方上架情况截至检索日未逐一确认）。
- 开源权重：Hugging Face / ModelScope 自行部署。

---

## 4. 横向对比

### 4.1 与 DeepSeek 自家上代对比

| 维度 | V4-Flash（2026-04/07） | V4.1-Flash（2026-09-10） | V4.1-Flash-1017（10-17） | **V4.1-Flash-1214（12-14）** | V4-Pro-0813（对照） |
| --- | --- | --- | --- | --- | --- |
| 主干参数 / 激活 | 284B / 13B | 552B / 8B prefill、16B decode | 同 V4.1-Flash | 同 V4.1-Flash（HF 总 763B） | 1.6T / 49B |
| 架构 | MoE（DSA 稀疏注意力系） | **CED + CSA2 + FP4 KV + Engram + DSpark** | 同 | 同 | MoE |
| 上下文 | — | 1M | 1M | 1M（输出 ≤384K） | 1M |
| 多模态 | 后补 Vision-Exp | 原生图像理解 | 原生 | 原生 | 不支持 |
| KV 缓存 | 基准 | **890 B/token**（约 V4-Flash 的 1/4；SSD 1/8） | 同 | 同 | — |
| 定位 | 廉价快模型 | 新架构最小模型 | 推理/代码/Agent/视觉小更新 | **Agent + CUA + 速度（并行工具调用）+ 自改进** | 大而强（但现被 Flash 反超多项） |
| 开源 | — | MIT | MIT | **MIT** | — |
| 关键基准 | TB2.1 82.7 | TB2.1 90.6 / DeepSWE 74.2 / GPQA 90.9 | HLE 42.6 / TB4.0 42.3 / DeepSWE 77.0 | **TB4.1 61.1 / OSWorld 83.3 / SWE-sweep 13.1 / 研究数学 65.7** | TB2.1 87.9 / DeepSWE 62.7 |
| 价格（Flash 系列同价） | 随 V4 定价 | 降价后即现价 | 不变 | **不变**（空闲 ¥0.02/¥1/¥4） | ¥0.15/¥4.5/¥13.5（空闲） |

**一句话**：架构跨代发生在 **9 月 10 日**（V4 → V4.1：552B、CED、原生多模态、1M、KV 缓存瘦身 4×）；10-17 与 12-14 都是**同架构重后训练**，但 1214 的 Agent 向提升（TB4.1 +22、研究数学 +23）幅度远大于 1017 的小更新，且首次把 **CUA** 和**并行工具调用**作为主打。

### 4.2 与当前主流竞品的大致位置

- **开源/国产第一梯队，且是其中最开放的一个**：官方表里 1214 压过 MiniMax M4（2.74T/66B、未开源）与 Kimi K3.1 Pro 多数项；SWE-sweep（13.1）全表第一；OSWorld V2.1（83.3）超过 MiniMax M4（80.0）与 Kimi（79.6）。价格上（¥1/¥4 每百万输入/输出，空闲半价）仍显著低于同类闭源前沿。
- **与闭源前沿互有胜负，未整体超越**：TB4.1 与 GPT-6.2 Sol 打平（61.1 vs 61.5）；但 TB Science（46.5 vs 67.1）、THU-ResearchMath（65.7 vs 86.2）、OSWorld（83.3 vs 87.2）落后。
- **与 MiniMax M4 的特殊对照**（接父任务 `minimax-m4-godot.md`）：M4 是 2026-12-03 发布的 2.74T/66B 原生多模态 MoE，**权重"未来几周"才开**；1214 是 12-14 的 **MIT 开源权重**。在官方同一张表里，1214 五项中四项优于 M4、M4 仅在无（M4 表里 DeepSeek 列的还是 V4.1）。两者都**没有 Godot 的官方能力背书**——M4 只有 UP 主实测，1214 的 "3D 建模/视频重建" 是官方演示。
- **对比表缺席者**：GPT-6.3 Astra（12-11 发布）、Claude Fable 5.2、Gemini 4 Neon；第三方批评者据此认为 1214 的对比集不是"当下最强前沿"。

---

## 5. 对我们的意义与建议（Claude Code + deepseek-flash worker）

### 5.1 我们已经在用 1214，不需要"切换"

- 本机 worker 使用 `ANTHROPIC_BASE_URL=https://api.deepseek.com/anthropic` + 模型名 `deepseek-flash`。按官方定价页与变更日志，`deepseek-flash` **自 2026-12-14 起由 V4.1-Flash-1214 提供服务**，调用方式、价格不变。
- 因此这不是一次"要不要换模型"的决策，而是**一次静默升级后的回归观察**：不需要改任何配置；要关注的是行为变化（工具调用方式、并行调用、输出长度、指令遵循）与成本曲线。

### 5.2 成本：按我们的用量结构估算

本仓库 `docs/cost-analysis/2026-12-deepseek-usage.md`（2026-12 统计）：最近 16 天 worker 合计约 **11.1B tokens**（179 个会话），98% 以上是上下文/缓存读取，输出仅 1.8–2.6M/天；单任务 100–250M token 很常见，雾气线程 858M/12 任务。按 1214 现行价（每百万）：

| 假设场景 | 空闲时段 | 高峰时段 |
| --- | ---: | ---: |
| 单任务：输入 100M（96% 缓存命中）+ 输出 2M | 96×¥0.02 + 4×¥1 + 2×¥4 = **¥13.92** | 96×¥0.04 + 4×¥2 + 2×¥8 = **¥27.84** |
| 16 天 11.1B 若全按缓存命中粗算（上界感） | 11,100 × ¥0.02 = **¥222** | 11,100 × ¥0.04 = **¥444** |

- 说明：第二行只是量级感（实际含未命中输入与输出，会更贵），非账单；第一行是透明假设的示例。
- **价格差异 100% 来自忙闲时段**（空闲 = 高峰半价）。我们大量任务跑在白天（高峰），把重任务（全量回归、长线程、批量截图）挪到 **12:00–14:00、18:00 后或周末**，同样的 token 直接省一半。
- 另一省法是压**未命中输入**（¥1–2/M，是缓存命中的 50 倍）与**输出**（¥4–8/M）——与调价无关，仍是"控制上下文、只传必要 context_paths、减少无效重读"。

### 5.3 值不值得试点、怎么试点

**判断**：不换模型、不做大改造；用 1–2 个常规任务做低成本回归，值得再考虑把 1214 的新能力（并行工具调用、CUA、建项目）纳入下一轮 POC。

| 建议 | 做法 | 验收 |
| --- | --- | --- |
| ① 静默升级回归 | 下一批 1–2 个常规 worker 任务（如一个 Godot demo 小任务 + 一个调研任务），记录：首版可运行率、smoke 通过数、人工修改分钟、tokens、墙钟 | 与近期同类型任务对比无显著退化；无新增"工具调用格式/指令遵循"错误 |
| ② 成本观察 | 统计 1214 上线后 2–3 天的 cache read / 未命中 / 输出 token 与 ¥；检查 dispatcher 账单 | 单任务成本不升；若升，先查是否输出变长或未命中增加 |
| ③ 忙闲调度 | 把可延迟的重任务排到空闲时段；给 dispatcher 加时段提示（可选） | 同等任务成本约 −40%~−50% |
| ④ 调研类任务加护栏 | 1214 无独立幻觉评测；沿用 1017 的"67% 应拒答会编"风险预期：所有关键数字强制给官方/一手链接 + 访问日期，抓取原文核对 | 抽检 10 条关键数字，0 条与来源不符 |
| ⑤ CUA / 建项目小试点（可选） | 若要在 Godot/前端任务里试 CUA（后台看屏、操作编辑器）或"视频→3D 场景重建"：单任务、限时、隔离环境（无敏感凭据） | 产出可用/人工返工 ≤ 当前方案；否则不做默认能力 |
| ⑥ 不切换、不迁移 | 不改 base_url/model/工具链；V4-Pro 继续按需保留（复杂推理/无视觉任务） | — |

**不建议**：
- 不要因为"官方表漂亮"就把调研/事实核验类任务的验收放宽——外部评测仍停在 1017，且幻觉是明确短板。
- 不要把自托管 510 GB 权重列入近期选项（成本/运维都远高于 API）。
- 不要把 V4.1 Pro 传闻写进计划；等官方模型卡/定价页出现再说。

---

## 6. 主张 / 事实 / 推断清单

| # | 说法 | 类型 | 证据 | 状态 |
| ---: | --- | --- | --- | --- |
| 1 | 2026-12-14 发布 DeepSeek-V4.1-Flash-1214，网页/App/API 同步 | 官方事实 | 官方变更日志 | 已核验 |
| 2 | API 名 `deepseek-flash`、价格不变、旧名仍可用 | 官方事实 | 官方定价页 | 已核验 |
| 3 | 552B 主干 / 8B prefill、16B decode / 1M 上下文 / 384K 输出 | 官方事实 | HF 模型卡 / 定价页 | 已核验 |
| 4 | HF 权重合计 763.2B 参数、约 510 GB、MIT | 官方事实 | HF API safetensors 元数据 + 文件树 | 已核验 |
| 5 | NVIDIA GPU + 昇腾 950DT 联合训练 | 官方事实 | 官方变更日志（中英）/ IT 之家 | 已核验 |
| 6 | 官方 5 项基准：TB4.1 61.1、TB Science 0.1 46.5、SWE-sweep 13.1、OSWorld 83.3、THU-ResearchMath 65.7 | 官方自报 | HF 模型卡 | 未独立复评 |
| 7 | 内部 RSI 基准 48.1% / 65.3%，算子效率 3.57× | 官方口径（第三方转述） | deepseekv4pro.com / IT 之家 | 未独立核验 |
| 8 | Pareto：TB4.1 ~1.02h vs 1017 ~1.50h；DeepSWE ~0.33h vs 0.85h | 官方图 + 第三方读图 | HF 模型卡图 / deepseekv4pro.com | 未独立复测 |
| 9 | AA 1017 智能指数 45、AA-Omniscience 非幻觉率 33% | 第三方 | 智源社区转述 AA / 4sysops / Tom's Hardware | 已核验（第三方口径） |
| 10 | Code Arena 1670 / Agent Arena 开源第一（1017） | 第三方 | 智源社区转述 | 已核验（第三方口径） |
| 11 | 1214 无独立评测 | 事实（检索结论） | 2026-12-14 检索 | 检索日成立；会随时间过期 |
| 12 | V4.1 Pro 未发布 | 事实（检索结论） | 定价页 / 变更日志 / HF | 截至 2026-12-14 |
| 13 | 我们 worker 已自动用上 1214 | 推断 | `deepseek-flash` 路由 + 我们配置 | 高置信；可从调用日志/响应确认 |
| 14 | 单任务 100M 输入 + 2M 输出 ≈ ¥13.9（闲）/ ¥27.8（峰） | 推断 | 官方价 × 透明假设 | 估算，非账单 |
| 15 | V4.1 Pro "12 月发布" 等传闻 | 传闻 | 腾讯云 / mydrivers 等 | 未确认，勿作计划依据 |

---

## 7. 来源（访问日期：2026-12-14）

### 7.1 官方

- DeepSeek API 文档 · 变更日志：<https://api-docs.deepseek.com/updates/>（中文：<https://api-docs.deepseek.com/zh-cn/updates/>）
- DeepSeek API 文档 · 模型与价格：<https://api-docs.deepseek.com/quick_start/pricing/>（中文：<https://api-docs.deepseek.com/zh-cn/quick_start/pricing/>）
- HF 模型卡 `DeepSeek-V4.1-Flash-1214`：<https://huggingface.co/deepseek-ai/DeepSeek-V4.1-Flash-1214>（README、`config.json`、`inference/README.md`、HF API 元数据；镜像 hf-mirror.com）
- HF 模型卡 `DeepSeek-V4.1-Flash`（架构、9 月基准、技术报告 PDF）：<https://huggingface.co/deepseek-ai/DeepSeek-V4.1-Flash>
- HF 模型卡 `DeepSeek-V4.1-Flash-1017`（1017 基准）：<https://huggingface.co/deepseek-ai/DeepSeek-V4.1-Flash-1017>
- ModelScope 镜像：<https://modelscope.cn/models/deepseek-ai/DeepSeek-V4.1-Flash-1214>
- 技术报告 PDF：`https://huggingface.co/deepseek-ai/DeepSeek-V4.1-Flash/blob/main/DeepSeek_V41_Tech_Report.pdf`（《DeepSeek-V4.1-Flash: Pushing the Limits of KV Cache Compression》）

### 7.2 第三方报道 / 评测 / 社区

- IT 之家（2026-12-14 19:49）：<https://www.ithome.com/1/041/764.htm>
- 腾讯云开发者社区（2026-12-14 21:28）：<https://cloud.tencent.cn/developer/article/2810699>
- ixbt（2026-12-14）：<https://www.ixbt.com/news/2026/12/14/deepseek-vypustila-otkrytuiu-model-v41-flash-kotoraia-obosla-gpt-62-i-claude-opus-55-v-teste-programmirovaniia.html>
- Hacker News《DeepSeek-v4.1-Flash-1214 weights are out》（54 分，2026-12-14）：<https://news.ycombinator.com/item?id=50888693>
- deepseekv4pro.com 深读（内部 RSI 数字、Pareto 读图）：<https://deepseekv4pro.com/news/deepseek-v4-1-flash-1214-deep-dive>
- llmmatchmaker 批评文（自报口径、对比表缺席模型）：<https://llmmatchmaker.com/blog/deepseek-v4-1-flash-1214>
- 智源社区转述 Artificial Analysis 1017 首评（2026-10-20）：<https://hub.baai.ac.cn/view/58823>
- 4sysops（1017 幻觉 67%）：<https://4sysops.com/archives/deepseek-v4-1-flash-1017-hallucinates-on-67-of-questions-it-should-skip/>
- Tom's Hardware（1017：更便宜但 agentic 幻觉）：<https://www.tomshardware.com/tech-industry/artificial-intelligence/deepseeks-latest-ai-model-is-smarter-than-ever-but-its-low-running-costs-come-at-a-price-open-weight-model-is-fit-for-agentic-workloads-but-is-more-prone-to-hallucination-than-proprietary-competitors>
- MorphLLM《DeepSeek V4.1: Release Date, V4.1 Pro Status, Benchmarks vs V4》：<https://www.morphllm.com/deepseek-v4-1>
- 腾讯云《DeepSeek V4.1 Pro 还没发布，12 月这三个信号更值得看》：<https://cloud.tencent.com.cn/developer/article/2804039>
- 阿里云百炼 `deepseek-v4.1-flash` 页面（价格交叉核对）：<https://www.alibabacloud.com/help/zh/model-studio/deepseek-v4-1-flash>

### 7.3 本仓库对照

- `docs/model-evals/minimax-m4-godot.md`（父任务：MiniMax M4 视频实测与竞品表）
- `docs/cost-analysis/2026-12-deepseek-usage.md`（token 用量结构：16 天 11.1B worker tokens、98%+ 缓存读取、单任务 100–254M）
- `docs/model-evals/index.html`（设计风格参照）

---

## 8. 附：一句话给决策者

> **DeepSeek 今天（12-14）发了 V4.1-Flash-1214：同架构、MIT 开源、1M 上下文、Agent 与 Computer Use 大升级，官方基准大幅超过 1017 并在开源组领先，但全是自测、且幻觉短板尚无 1214 的独立数据。对我们来说什么都不用切——`deepseek-flash` 已经自动换成它、价格不变；要做的是下一批任务盯回归、把重活排到空闲时段（省一半）、调研任务继续强制核对来源，CUA 等新能力小范围试点即可。**
