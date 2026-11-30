# GT-T01 · 技能路由 + 任务调度 + 资产库 + README 媒体 + QA 门禁

- 领域：tools · 工程流水线 / 交付
- 引擎/版本：Godot 4.6 / three.js r180 / 通用
- 来源任务：T-20261129-004（playbook）、T-20261129-005（game-assets）、T-20261129-006（gamedev-router）、infra 线程（dispatcher/git/sync）
- 状态：**流程**（已用于 151 条任务快照；不是渲染/玩法实现）
- 适用：多任务并行、多个复刻项目、需要角色分工/验收/媒体/Git 归档的团队；想避免“实现者自审/重复造轮子/README 只列路径/归档漏文件”。
- 不适用：单人一次性 demo；不需要任务台账/媒体/归档的小脚本。

## 1. 问题

多项目并行常见失控点：

- 主 Agent 同步跑长任务 → 飞书消息排队；
- 一个 worker 同时做美术+程序+QA → 自审；
- 每个项目重复下载/生成资产、重复写 shader；
- README 只有路径没有图/GIF；QA 只看平均 FPS；
- `commit_paths` 漏媒体/QA/压测；最终归档缺文件或带密钥。

## 2. 方案 / 参数

### 2.1 消息路由 → detached worker

```text
飞书 / cc-connect
→ 主 Agent（<60s）：解析/分类/建单/写 task JSON/入队
→ dispatcher daemon（~/.cc-connect/tasks，默认 3 并行）
→ detached `claude -p --agent <role>` worker
→ 实现/验证/媒体/result
→ git_publisher 按 commit_paths 提交/推送
→ game_task 归档（sync_game_task）
```

- 分类：game-demo → `docs/task-plans/game-demos.md`；3d-asset → `3d-assets.md`；docs/research → `research-docs.md`；infra → `infra.md`；不确定 → `inbox.md` + 一条纯文本澄清。
- 角色：designer → art-director → artist → engineer → QA → art-director 复评（需要时 red-team）；一任务一角色。
- follow-up：续父线程（`parent/followup_of/root_task/context_paths`），不新建顶层；失败重试先盘点残留。
- 任务 JSON 必填：`id/title/category/agent/prompt/plan_file/cwd/commit_paths/notify`；follow-up 另加 parent/context；技术复用加 `tech_refs`；资产加 `asset_ids`。

### 2.2 技能路由（worker 内）

- 写代码前读 `.claude/skills/gamedev-router/SKILL.md`：识别引擎/版本（Godot 4.6 / three.js r180），选 **2–3 个 active skills**，只读选中的 `SKILL.md`；不批量加载 79 个，不激活不用的引擎。
- Godot 4.6 vs 上游 4.7：`AreaLight3D`、`one_way_collision_direction` 4.7-only；three.js `DRACO_GLTF_CONFIG` r185+；`Trail3D` 4.8+。
- result 的「关键 skills / 工具」记录实际读过的 active skill；不把 vendor-only 写成已加载。

### 2.3 共享资产库（game-assets）

- 先查库再生成：`import_asset.py list`；可复用原创/CC0/明确许可资产入 `game-assets/<category>/<id>/`。
- `MANIFEST.json`（id/files/sha256/bytes/license/used_by/source_project）+ `CREDITS.md` + 预览。
- 接入：`import_asset.py import --id <id> --target <game>` → `<game>/assets/shared/<id>/`；哈希一致跳过、不一致报错；库内不带 `.import`。
- 首批 13 assets / 39.0 MiB；`verify` 全绿；Mixamo/第三方 IP/无许可素材不入库。
- 详见 GT-S01。

### 2.4 QA / 美术复评门禁

| Gate | 问题 | 通过标准 | 失败动作 |
| --- | --- | --- | --- |
| G0 规格 | 做什么/给谁/MVP/非目标/验收？ | brief 可执行、可量化、IP 边界明确 | 回 designer |
| G1 可运行 | headless 启动/0 ERROR/smoke？ | `--quit-after 600` + smoke 末行 OK | 回 engineer |
| G2 回归 | 核心循环/输入/重开/存档？ | QA 用例全绿；固定种子可复现 | 打回实现 |
| G3 性能 | 目标尺寸 P95/规模/dc？ | P95 ≤33.3ms（30fps 硬线）；dc/规模在预算内 | 结构优化 |
| G4 视觉 | 目标尺寸 + 25% + 灰阶/剪影？ | 每个 P0 有 before/after + 量化 | 回 artist/engineer |
| G5 独立 | QA/复评独立？ | 非实现者签字；P0 全关；外放 ≥7.0 | REJECT/CONCERNS |
| G6 交付 | README/媒体/commit/sync？ | 链接可打开；媒体已发；commit_paths 完整；game_task 同步 | 补交付 |
| G7 沉淀 | 可复用方案抽取？ | `game-tech/` 条目/INDEX/`tech_refs` 更新 | 补沉淀，不宣布完成 |

- fail-closed：任一 P0 红，整体 REJECT；加权分不能抵消 P0。
- 性能口径：vsync off、`Engine.max_fps=0`（仅工具）、60 帧预热 + 8s 采样、报 avg/P95/P99/1% low/dc/对象/三角面/loadavg；截图里的 FPS 不当性能。
- 视觉：100% + 25% + 灰阶 + 纯黑剪影 + 4× 局部；L*/WCAG/ΔE/剪影 IoU/亮斑/白核/字号/点击区。

### 2.5 README 媒体 / 交付

- README 必须有「效果展示」：1–3 张关键截图 + 1 个 GIF（≤8MB，5–6s，640–880 宽，10–12fps）或视频链接 + 完整 MP4 相对链接；无 GIF 从 MP4 转；不用外链 CDN。
- 视觉/游戏任务完成时用 `cc-connect send --image/--video` 发 1–3 个代表性附件；不要发中间产物/只发路径。
- `commit_paths` 覆盖：项目目录 + `docs/task-plans/*.md` + QA/压测/媒体/经验/`game-tech/`；`git status` 无尾巴。
- Git：`git_publisher` 只 add 声明路径、不 force；最终归档 `sync_game_task.py` 只读 `git archive HEAD`，**先提交再 sync**；密钥扫描/单文件 100MB 上限。

### 2.6 指标快照（2026-11-29 playbook）

- 任务台账 **151**：done 122、failed 14、stopped 1、canceled 5、queued 8、running 1；回退率 `(failed+stopped)/151 ≈ 9.9%`；可追踪续跑成功 **7 组**（T-20261121-008→009、T-20261121-020→040、T-20261121-028→041、T-20261121-039→T-20261125-003、T-20261120-004→006、T-20261127-007→011、T-20261127-017→018）。
- README 媒体：**65 项目、62 已更新、63 GIF、57 MP4**（`docs/readme-media-index.md`，T-20261129-002）。
- 共享资产：13 assets / 39.0 MiB（T-20261129-005）。
- 技能路由：vendor 79 / active 24 / 2–3 加载；3 个盲测（Godot 2D 二段跳、池底焦散 shader、three.js GLB+OrbitControls）全通过（T-20261129-006）。

## 3. 参考实现

| 文件 | 作用 |
| --- | --- |
| [`docs/workflows/agent-routing.md`](../../../docs/workflows/agent-routing.md) | 路由架构、角色、任务 JSON、Git/同步、game-tech 规则 |
| [`docs/workflows/game-replication-playbook.md`](../../../docs/workflows/game-replication-playbook.md) | 8 阶段、11 案例、工具矩阵、checklists、指标 |
| [`docs/workflows/game-dev-skill-router.md`](../../../docs/workflows/game-dev-skill-router.md) | 79 vendor / 24 active、版本核对、盲测 |
| [`docs/task-routing.md`](../../../docs/task-routing.md) | follow-up、worker prompt、媒体/README/Git 规则 |
| [`docs/readme-media-index.md`](../../../docs/readme-media-index.md) | 65 项目 README 媒体索引 |
| [`tools/task_dispatcher.py`](../../../tools/task_dispatcher.py) | 排队/依赖/detached worker/结果通知 |
| [`tools/git_publisher.py`](../../../tools/git_publisher.py) | 按 commit_paths 提交/推送 |
| [`tools/sync_game_task.py`](../../../tools/sync_game_task.py) | HEAD → game_task 归档（白名单/密钥扫描） |
| [`game-assets/tools/import_asset.py`](../../../game-assets/tools/import_asset.py) | 资产 list/verify/import |
| [`templates/qa-gate.md`](../../templates/qa-gate.md) / [`templates/perf-budget.md`](../../templates/perf-budget.md) / [`templates/art-brief.md`](../../templates/art-brief.md) | 可直接用于新任务 |

## 4. 性能与证据【事实】

| 项 | 结果 | 来源 |
| --- | --- | --- |
| 任务台账快照 | **151**（done 122 / failed 14 / stopped 1 / canceled 5 / queued 8 / running 1） | playbook §8.4（2026-11-29） |
| 回退率 | **≈9.9%**；续跑成功 7 组 | 同上 |
| README 媒体 | 65 项目 / 62 更新 / 63 GIF / 57 MP4 | T-20261129-002 / `readme-media-index.md` |
| 共享资产 | 13 assets / 39.0 MiB / sha256 全通过 | T-20261129-005 |
| 技能路由 | vendor 79 / active 24 / 2–3 加载；3 盲测通过 | T-20261129-006 |
| 归档 | game_task sync 只读 HEAD；密钥扫描 0 命中；单文件 >100MB 拒绝 | T-20261129-003 / sync 脚本 |

- 这些是**流程指标**，不是渲染性能；不能与 FPS/dc 混在一起比较。
- 151 是 2026-11-29 快照；后续任务会增加，引用时注明快照日期。

## 5. 坑 / 限制

1. **主 Agent 同步跑长任务**：cc-connect 单会话串行，后续消息会排队；必须秒回 + detached worker。
2. **一个 worker 做美术+程序+QA**：自审；必须角色分离。
3. **follow-up 另起孤岛**：不续父线程会丢上下文；task JSON 必须带 parent/context。
4. **失败任务无声消失**：result 写最后状态/残留/可复现命令/下一步；续跑先盘点。
5. **只看平均 FPS**：平均过 30、P95 已跌破；Legionfall 1080p 36.8/P95 36.73ms 是反例。
6. **README 只列路径**：用户看不到效果；必须图/GIF/MP4 相对路径。
7. **commit_paths 漏媒体/QA/压测/游戏技术条目**：工作区尾巴/归档缺证据。
8. **密钥/会话 ID 入库**：`~/.cc-connect/tasks` 可能含会话信息；公开前扫描；不直接入库。
9. **`sync_game_task.py` 只读 HEAD**：先提交再 sync；工作区未提交不会进归档。
10. **技能路由不是消息路由**：`gamedev-router` 只选 worker 内技能；`team-task-routing` 负责消息→worker；不要混用。
11. **不批量激活 79 个技能**：只激活使用中的引擎/学科；版本差异要核对。
12. **game-tech 不是 QA**：条目只是起点；新项目必须复测。

## 6. 复用 checklist

- [ ] 建立任务台账/规划文件；新任务写 JSON；follow-up 续线程。
- [ ] 一任务一角色；视觉/玩法/QA 分离；并行先声明文件所有权。
- [ ] worker 先走 gamedev-router 选 2–3 active skills；不批量加载。
- [ ] 开工先查 `game-assets` + `game-tech`；task JSON 写 `asset_ids`/`tech_refs`。
- [ ] 实现：headless 0 ERROR + smoke + 固定种子；性能 probe 报 P95/dc/规模。
- [ ] QA 独立；美术复评独立；P0 全关 + 外放 ≥7.0。
- [ ] README 效果展示 1–3 图 + 1 GIF/视频 + MP4 链接；媒体发送。
- [ ] commit_paths 覆盖项目/计划/QA/媒体/经验/game-tech；git_publisher 提交；sync game_task。
- [ ] 完成后用 `templates/tech-extraction.md` 抽取方案；更新 INDEX/CREDITS。
- [ ] 失败写清残留/命令/下一步；续跑先盘点。

## 7. 许可 / 来源

- 流程/脚本/文档：本项目原创；`gamedev-router` 派生自 Apache-2.0 上游（`third_party/awesome-gamedev-agent-skills`，固定 commit，NOTICE/LICENSE 保留）。
- 第三方工具：Godot MIT、three.js MIT、Blender GPL、ffmpeg LGPL/GPL（按构建）、Playwright Apache-2.0、Pillow/NumPy BSD/MIT；各按原许可使用，本库不复制其源码。
- 资产/字体/参考视频的许可边界见 `game-assets/CREDITS.md` 与各项目 `CREDITS.md`。
- 复用流程时，在目标项目 `CREDITS.md`/README 注明 `game-tech/GT-T01` 与来源任务 T-20261129-004/005/006。
