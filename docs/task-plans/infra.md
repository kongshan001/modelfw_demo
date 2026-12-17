# 任务规划 · 环境 / 工具链

## 进行中

## T-20261217-002 · 补同步 game_task 最终归档（12 月任务）+ 自动同步机制排查
- 来源: 飞书消息（2026-12-17，用户问“为什么不是同一提交到 https://github.com/kongshan001/game_task”）
- 类型: infra（最终归档同步 / 工具链）
- 目标: 用 `tools/sync_game_task.py` 把 modelfw_demo 当前 HEAD（feat/ai-slice，含 12 月新增：godot-character-ui/ T-20261214-005、godot-extraction-raid/、godot-astra-vfx/、godot-creek-water-lab/、godot-mecha-infinite/、godot-giant-back-trial/、godot-astra-game-replica/、docs/workflows/ 等）同步到 `~/Documents/game_task` 并 commit+push；远端核对包含；排查 11-30 后未同步原因（git_publisher 未接 sync），给低风险自动化建议
- 交付: game_task 新 sync commit（远端 main 验证）+ 同步结果/文件数/大小/commit sha + 机制说明与建议（更新 infra 计划）
- 约束: 只同步 HEAD 已跟踪文件（不带未提交/未跟踪/私有资产）；不 force push；先 --dry-run 再 --commit --push；真实核对 ls-remote；中文
- 指派: general-purpose worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261217-002/result.md
- 验证: 12 月路径抽查 12/12 在树（godot-character-ui、godot-extraction-raid、godot-astra-vfx、godot-creek-water-lab、godot-mecha-infinite、godot-giant-back-trial、godot-astra-game-replica、docs/workflows/gpt63-astra-game-day.md、docs/workflows/token-abound-office.md、docs/ai-blender-2mb/README.md、docs/video-to-game-eval/README.md）；`docs/podcast-summaries` 9 文件、`docs/experience` 19 文件；vs 上次 `6caaa4a`：3506 files changed（+658802/−79）、新增 33 个顶层目录、0 删除
- 耗时: dry-run 7:29（449s）；正式 `--commit --push` 47:34（archive+validate ~7.5 min；其余为解压/提交 + 经本机代理 ~0.9 MB/s 上传 1.77GB pack 的 push）
- 阻塞与处理: 首次 dry-run 因磁盘满失败（`git archive` exit 128，APFS 可用仅 261–495 MB）。清理 11-30 遗留 `~/Documents/game_task_sync_p7zvqzci.tar`（1.6GB，同工具临时归档）+ `pip cache purge`（~2.9GB）+ `~/Library/Caches/vscode-cpptools`（~3.7GB，可再生 ipch 缓存）→ 空闲 8.7GB 后重跑成功
- 根因: `tools/git_publisher.py` 只按 `commit_paths` commit+push 到 modelfw_demo origin（feat/ai-slice），无 game_task hook；`tools/` 无其他脚本调用 `sync_game_task.py`；sync 是手动步骤（上次 2026-11-30 12:59 `6caaa4a` 由 T-20261130-007 worker 手动顺带执行）→ 2026-11-30→12-17 共 90 个提交（68 个 12 月）未同步
- 未归档: 3 个新顶层目录不在白名单（`harmonyos-revenue-share-app/`、`web-pixel-breath/`、`wechat-selfuse-app/`）；工作区 34 项未提交改动（含本任务 infra.md 更新、12-16/17 工作流文档修改）按设计未进 HEAD/归档
- 自动化建议（未擅自加 cron / 改 CLAUDE.md）: ① 轻量落后检查（只读 MANIFEST/README 的「来源 commit」vs modelfw_demo HEAD，落后则 cc-connect 提醒，成本≈0）；② 挂进 `task_monitor.py` 巡检项；③ 可选 `git_publisher daemon` 在距上次 sync >24h 或每 N 次 publish 后 detached 触发 sync（需加锁 + 磁盘 ≥8GB 预检；本次实测 47 分钟 / 峰值约 6.5GB / 上传 1.77GB，不建议默认开）；④ runner 收尾 prompt 提醒
- 已知风险: 磁盘仅余 ~5.9GB 空闲（sync 峰值需 ~6.5GB）；push 走代理 ~0.9MB/s 需 ~40 分钟；`git rm -r .` 全量快照使 game_task `.git` 增至 2.3GB（总 5.0GB）；sync 脚本磁盘满时仅抛 traceback、无友好提示

## T-20261212-002 · 私有备忘录/任务甘特总览与定期总结（MVP）
- 来源: 飞书消息（2026-12-12，用户要求备忘录转任务 + 甘特图/进度/里程碑总览 + 定期总结；隐私数据放独立私有仓库）
- 类型: infra（任务管理仪表盘 / 私有）
- 目标: 在 `~/Documents/private-memos/dashboard/` 建私有仪表盘：解析任务队列/状态 + 私有备忘 + `milestones.json`，生成自包含 HTML：甘特（任务/进度/里程碑）、任务表、里程碑板、备忘总览与未转待办；`--summary` 生成周报；不把私有内容写入公开仓库
- 交付: 私有 `dashboard/` + `tools/dashboard.py` + `milestones.json` + 截图；公开计划文件
- 约束: 私有数据只进 private-memos；公开 repo 不得出现；里程碑无日期标 TBD 不编造；不自动创建 cron（给建议命令）；HTML 无 CDN
- 指派: general-purpose worker（dispatcher）
- 状态: done

## T-20261212-001 · 自用微信小程序：个人台账 + 云开发 + openid 白名单
- 来源: 飞书消息（2026-12-12，用户确认用本地找到的 AppID `wxd918ed02c6c0cb2d` 搭自用小程序；要在手机/外面用，后端不上本地电脑）
- 类型: infra（微信小程序 / 云开发 / 自用工具）
- 目标: 建可导入微信开发者工具的 native 小程序：CloudBase 登录、openid 白名单、个人台账 CRUD（收入/支出/分成/其他）+ 汇总；手机随时用，不依赖本地电脑；提供 AppID 配置、云环境占位、部署/白名单/体验版手册
- 交付: `wechat-selfuse-app/`（miniprogram + cloudfunctions/api + project.config.json + preview HTML + README）；截图/媒体
- 约束: 用 AppID `wxd918ed02c6c0cb2d`；不写 AppSecret；白名单在云函数强制、默认拒绝；不登录/不使用用户账号；不发布；不含第三方素材；云环境 ID 由用户填
- 指派: general-purpose worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261212-001/result.md
- 验证: `node cloudfunctions/api/logic.test.js` → `LOGIC_TEST_OK checks=28`；全部 JS `node --check` 通过；6 个 JSON parse 通过；WXML 标签平衡 2/2；Playwright 390×844 17 断言 / 0 console error / 0 外部请求；截图 3 张 + GIF 6.58s/2.3MB
- 边界: **NOT RUN IN WECHAT**——未登录开发者工具、未创建云环境、未部署云函数、未真机运行、未提交审核；云环境 ID 与 ALLOWED_OPENIDS 待用户配置

## T-20261211-001 · 鸿蒙分成信息 App：政策调研 + 可导入工程 + 环境/提交指南
- 来源: 飞书消息（2026-12-11，用户请求「部署鸿蒙 app 开发环境并提交一个简单的应用，并可以通过应用了解当前支付分成情况」）
- 类型: infra（鸿蒙环境 / App 脚手架 / 政策调研）
- 目标: ① 调研当前华为 AppGallery/鸿蒙应用支付分成政策（官方来源、日期、游戏/非游戏、优惠）；② 产出可导入 DevEco Studio 的最小 ArkTS/ArkUI 工程（展示分成摘要+官方链接，声明非法律意见）；③ 环境/构建/签名/上架指南，明确当前机器阻塞（磁盘 5.7GB vs 官方 100GB/社区 20–50GB、Intel 无模拟器、无真机、无开发者账号）；不安装/不提交
- 交付: `harmonyos-revenue-share-app/` + `docs/harmonyos/` 政策报告/指南 + 预览截图；媒体
- 约束: 只用官方/可查证来源；标注日期/地区；不登录/不使用账号；不安装大 SDK；不承诺上架；不复制他人 app/资产
- 指派: general-purpose worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261211-001/result.md
- 验证: HTML 预览本机 Chromium 0 console/page error；11 条政策、筛选 11/2/2/2/2/3 全通过；GIF 960×540/3s/6 帧；10 个 JSON/JSON5 解析通过；ArkTS 括号平衡
- 阻塞: 磁盘 5.7GB vs 官方 100GB；Intel Mac 无模拟器；无真机/华为账号/发布签名 → 未安装 DevEco、未运行、未提交；工程标注 SOURCE ONLY / NOT BUILD-VERIFIED

## T-20261130-007 · 沉淀 game-tech 通用游戏技术栈/方案库
- 来源: 飞书消息（2026-11-30，“当前已经复刻的游戏应该沉淀相关优秀的游戏开发技术栈和方案到通用目录下，方便后续复刻复用经验、逐步提高品质”）
- 类型: infra（技术知识库 / 通用方案）
- 目标: 新建顶层 `game-tech/`，从已完成项目/TECH/迭代记录/experience/playbook 提取可复用解决方案：渲染/光照/水体/像素/3渲2/拖尾/体素/程序化、玩法/RTS/TD/自走棋、系统/性能/UI/测试/工具；每条含问题/方案/参数/代码链接/引擎/性能/坑/复用清单/许可；模板与索引
- 交付: `game-tech/README.md`、`INDEX.md`、`SOLUTIONS/`、`templates/`；更新工作流/playbook/sync include；提交并同步 game_task
- 约束: 只文档/索引/模板；链接现有代码不复制第三方/IP；真实指标；区分事实/推断；不外链 CDN
- 指派: game-engineer worker（dispatcher）
- 状态: done

## T-20261129-006 · 复刻“79 项游戏开发技能”路由效果（vendor + 子集激活）
- 来源: 飞书消息（B 站《给AI装上79项游戏开发技能》，https://b23.tv/RjKLO12，2026-11-29；“复刻效果”）
- 类型: infra（AI 技能路由 / 工作流）
- 目标: 把 `gamedev-skills/awesome-gamedev-agent-skills`（Apache-2.0）vendor 到 `third_party/`，在 `.claude/skills` 激活 router + Godot + three.js + 选定 disciplines/genres；做 3 个盲测路由（prompt → 2–3 skills → 代码/QA 证据）；更新我们的路由流程
- 交付: vendor 源码/NOTICE、激活子集、`docs/workflows/game-dev-skill-router.md`、agent-routing/playbook 更新、盲测报告、截图；提交并同步 game_task
- 约束: 不全量激活 79；不全局安装/npx 盲跑；审 skill 文本；Apache-2.0 署名；Godot 4.6 vs 源 4.7 版本核对；不覆盖角色/QA/IP 规则
- 指派: game-engineer worker（dispatcher）
- 依赖: T-20261129-005（共享资产库/工作流改动）
- 状态: done

## T-20261129-004 · 游戏复刻工作流 Playbook（案例/工具/最佳实践）
- 来源: 飞书消息（2026-11-29，“把当前游戏复刻工作流整理并提交，特别是最佳实践案例经验与关联工具也同步整理”）
- 类型: infra（工作流 / 知识沉淀）
- 目标: 汇总 `docs/experience`、task plans、项目 README/TECH/迭代记录、工具链，产出可执行 playbook：阶段/角色/gates、8–12 个最佳实践/失败/重试案例、工具矩阵/命令/许可/坑、checklists/模板；md + 交互 HTML
- 交付: `docs/workflows/game-replication-playbook.md` + `.html` + `agent-routing.md` 链接 + 截图；提交并同步 game_task
- 约束: 只写文档；引用真实 task ID/指标；区分事实/推断；不复制 IP；不编造；HTML 无外链 CDN
- 指派: general-purpose worker（dispatcher）
- 依赖: T-20261129-003（等 game_task sync 脚本就绪）
- 状态: done

## T-20261129-003 · 统一归档同步到 game_task（最终归档）
- 来源: 飞书消息（2026-11-29，“最终都提交到 game_task 就好，modelfw-tasks 可以废弃”）
- 类型: infra（Git 归档 / 工作流同步）
- 目标: 把 `modelfw_demo` 当前 tracked HEAD 的代码/资产/工作流/任务文档快照到 `game_task`；更新 README/MANIFEST；新增可复用 sync 脚本；`modelfw-tasks` 已废弃/归档
- 交付: `game_task` 同步 commit + README/MANIFEST + `tools/sync_game_task.py`；本任务计划/结果
- 约束: 只同步 tracked；排除 bench/harness/cpp/product-scout/ark-examples/缓存/私有；不 force；公开；无密钥；不复制第三方 IP；大文件检查
- 指派: general-purpose worker（dispatcher）
- 状态: done

## T-20261129-002 · 补齐所有任务 README 效果展示（图/GIF）
- 来源: 飞书消息（2026-11-29，“每个任务目录下的README.md中应该补充gif和图的展示效果”）
- 类型: infra（文档/展示规范）
- 目标: 扫描所有任务项目 README，补/规范「效果展示」区：1–3 张关键截图 + 1 个 GIF（无 GIF 从 MP4 转），相对路径；生成媒体索引；无媒体列出不伪造
- 交付: 各项目 README + `docs/readme-media-index.md` + 预览 GIF；提交推送
- 约束: 只改 README/索引/预览 GIF；不改代码/玩法；不外链 CDN；WIP/failed 项目标注
- 指派: general-purpose worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261129-002/result.md

## T-20261127-006 · 实测腾讯 TencentDB Agent Memory（跨会话长期记忆）
- 来源: 飞书消息（B 站《给 AI 装上长期记忆，腾讯这个框架开源了》，https://b23.tv/mIvaqZU，2026-11-27，37s，UP 你也太不小心了_；简介：腾讯云数据库团队开源 Agent Memory 框架，让 AI 记住跨会话上下文）
- 类型: infra（AI 框架实测 / 长期记忆）
- 目标: 核实并本地试跑 `TencentCloud/TencentDB-Agent-Memory`：L0–L3 记忆层级、Chat Memory/Skill/LLM-Wiki/Code-Graph、Memory Hub、跨会话召回与 Token 节省；给出安装/许可/依赖/可用性结论
- 交付: `agent-memory-test/`（隔离安装/复现脚本、两会话演示、日志/截图、docs 报告）；如有 UI 发截图
- 约束: 不申请/不写死腾讯云付费资源或凭证；密钥只走 env/本地，不入库；官方 vs 社区本地 fork 明确标注；不改现有 memory/路由；真实可复现，失败给阻塞报告
- 指派: general-purpose worker（dispatcher）
- 状态: done

## T-20261126-003 · 新建 game_task 仓库归档游戏代码与资产
- 来源: 飞书消息（2026-11-26，“代码产物、游戏资产都要进 git repo，弄一个新 repo，例如叫 game_task”）
- 类型: infra（Git 归档 / 资产快照）
- 目标: 新建公开仓库 `kongshan001/game_task`，把 modelfw_demo 中已跟踪的游戏代码/资产/文档做一次快照归档，并生成 README/MANIFEST 与增量同步说明
- 交付: `https://github.com/kongshan001/game_task`；快照 commit；README、MANIFEST（任务→目录/commit）、.gitignore；文件数/大小/最大文件/密钥扫描报告
- 约束: 只导出 `git archive HEAD` 的已跟踪文件；不复制未跟踪/忽略内容（`tripo-out/`、`.tripo/`、`.godot/`、`*.blend1`、缓存）；排除 benchmark/harness/cpp/product-scout 等非游戏工程与 T-20261123-002 的第三方 IP；不改 modelfw_demo；公开（内容均已公开）
- 指派: general-purpose worker（dispatcher）
- 状态: done

## 队列

（空）

## 已完成

## T-20261121-044 · 商品截图比价 Web 应用（Product Scout）
- 来源: 飞书消息（2026-11-22，“上传商品截图，全网查同款/同型号最低价与好评差评，给购买渠道/链接/价格/评价摘要”）
- 类型: infra（Web 应用 / 信息聚合）
- 目标: 上传商品截图 → OCR/视觉提取品牌型号等 → 用户可编辑 → 多渠道公开价格/评分/评论摘要 → 购买决策表（渠道/链接/价格/口碑）
- 交付: `product-scout/` 可运行 Next.js 应用；Demo 模式 + 可插拔搜索/视觉 provider；单元/E2E 测试；截图/GIF/MP4；README/ARCHITECTURE；媒体
- 约束: 不绕过反爬/ToS；只用官方或公开搜索 API/链接；不伪造“全网最低”；不持久化用户截图；密钥只走 env；中文 UI；响应式；Demo 数据必须明确标注
- 指派: general-purpose worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261121-044/result.md

## T-20261119-003 · cc-connect 异步并行任务调度
- 来源: 飞书消息（2026-11-19，要求“不等待上一个任务、并行处理消息”）
- 类型: infra
- 目标: 解决 cc-connect 单会话串行导致消息排队；主路由秒回 + detached worker 并行
- 交付: `tools/task_dispatcher.py`；`CLAUDE.md` / `docs/task-routing.md` / memory 更新
- 约束: 不修改 cc-connect 本体；结果经 `cc-connect send` 回传；worker 使用受信任用户的任务
- 指派: 主 Agent（路由机制维护例外）
- 状态: done
- 产出: 两个 mock 任务并行完成；真实 `claude -p` worker、`--agent game-engineer`、计划状态同步、`cc-connect send -p important-demo` 通知均验证通过
