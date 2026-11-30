# 主 Agent 消息路由 / 子任务派发工作流

> 版本：2026-11-29 · 适用：飞书 / cc-connect → `modelfw_demo` 仓库
>
> 目标：cc-connect 是单会话串行桥；主 Agent 只做「解析 → 建单 → 入队 → 回执」，长任务交给 detached worker 并行执行。

## 1. 架构

```text
飞书 / cc-connect 消息
        │
        ▼
主 Agent（路由 turn，60s 内结束）
  ├─ 解析目标 / 约束 / 交付 / 链接
  ├─ 分类（game-demo / 3d-asset / docs-research / infra / inbox）
  ├─ 判断线程（新任务 or follow-up）
  ├─ 写 docs/task-plans/<category>.md 任务记录
  ├─ TaskCreate（运行态）
  ├─ 写 /tmp/task_<id>.json
  └─ python3 tools/task_dispatcher.py enqueue --file ...
        │
        ▼
dispatcher daemon（~/.cc-connect/tasks）
  ├─ pending → running（最多 3 个并行，CC_TASK_WORKERS）
  ├─ 依赖检查 depends_on（done + git.json published）
  └─ 启动 detached `claude -p --agent <role>` worker
        │
        ▼
worker（独立上下文）
  ├─ 实现 / 验证 / 截图 / GIF / MP4
  ├─ 写 result.md；cc-connect send 媒体
  └─ git_publisher 按 commit_paths add → commit → push
        │
        ▼
feishu 结果摘要（含 关键 skills / 工具 + 媒体）
```

## 2. 文件地图

| 路径 | 作用 |
| --- | --- |
| `CLAUDE.md` | 项目级路由规则、角色分工、结果/README/提交要求 |
| `docs/task-routing.md` | 完整路由协议、任务 JSON 字段、失败/并发规则 |
| `docs/workflows/agent-routing.md` | 本总览（架构/文件/命令） |
| `docs/workflows/game-replication-playbook.md` / `.html` | 游戏复刻 playbook：8 阶段流水线、角色门禁、11 个案例、工具矩阵、checklists、指标；交互版可筛选/排序 |
| `docs/workflows/game-dev-skill-router.md` | 游戏开发技能路由：vendor 79 / active 24 / 2–3 加载、Godot 4.6 vs 4.7、three.js r180 vs r187、3 个盲测 |
| `third_party/awesome-gamedev-agent-skills/` | 上游技能全量 vendor（固定 commit、Apache-2.0、`SOURCE.md`） |
| `.claude/skills/gamedev-router/SKILL.md` | worker 内的技能路由（与 `team-task-routing` 分工：技能路由 vs 消息路由） |
| `docs/task-plans/{game-demos,3d-assets,research-docs,infra,inbox}.md` | 任务规划与状态 |
| `game-assets/` | 共享美术资产库：可复用原创/CC0/许可清楚资产、`MANIFEST.json`、`CREDITS.md`、预览；**复制不移动** |
| `game-assets/tools/import_asset.py` | 按 MANIFEST id 复制到目标游戏 `assets/shared/<id>/`，校验 sha256，不生成 Godot `.import` |
| `game-tech/` | 通用游戏技术方案库：20 条可复用方案、`INDEX.md`、`templates/`、`CREDITS.md`；只文档/链接，不复制第三方代码/资产；任务用 `tech_refs` 复用 |
| `game-tech/templates/tech-extraction.md` | 任务完成后抽取/更新方案；含链接/密钥/索引自检命令 |
| `tools/task_dispatcher.py` | 排队、依赖、detached worker、结果通知 |
| `tools/git_publisher.py` | 按 `commit_paths` 提交/推送 |
| `tools/task_monitor.py` | 队列/worker/Git 发布巡检（可选） |
| `.claude/agents/game-*.md` | 角色 agent 定义（策划/美术总监/美术/程序/QA/红队） |
| `.claude/skills/team-task-routing/SKILL.md` | 主 Agent 路由 skill（本工作流的可执行版） |
| `~/.cc-connect/tasks/{pending,running,done,failed}` | 队列与结果（不在仓库，可能含会话信息） |

### 共享资产库规则（game-assets/）

- **先入库，再复用**：可复用的原创/CC0/明确许可资产先放到 `game-assets/<category>/<id>/`，同步写 `MANIFEST.json`（id/files/sha256/license/used_by/source_project）和 `CREDITS.md`；源项目副本保留，**复制不移动**，不改源项目 `.import`/引用。
- **任务声明**：task JSON / prompt 里写 `asset_ids`（MANIFEST id）与许可/署名要求；不要从别的游戏项目随手复制。需要新资产时先查 `game-assets`（`import_asset.py list`），避免重复生成/重复下载。
- **接入**：`python3 game-assets/tools/import_asset.py import --id <id> --target <game>`；库内不带 `.import`，由目标 Godot 项目自行导入。已存在且哈希一致则跳过，不一致默认报错。
- **去重**：多项目副本只收 canonical 一份，`used_by`/`copy_locations` 列出其他位置；不把第三份复制进库。
- **禁区**：Mixamo 样例、鬼灭/第三方 IP 派生、无许可素材、项目专用贴图不得入库；CC-BY 资产必须在目标项目 credits 保留署名。
- **验收**：新增资产 `import_asset.py verify` 全绿（路径/大小/sha256/预览/无密钥/≤50 MiB），再提交；最终随 `tools/sync_game_task.py` 同步到 `game_task`。
- 第二批 shader/材质只做索引（`game-assets/materials/INDEX.md`），不逐个复制。

### 技术方案库规则（game-tech/）

- **先查后做**：复制/写代码前，先按领域/引擎/来源任务查 `game-tech/INDEX.md`；选 1–3 条最接近的方案，task JSON 写 `tech_refs`（例：`["GT-R01","GT-R04"]`）。不复用要在 result 写理由（版本/规模/许可）。
- **只链接，不复制**：条目引用源项目相对路径 + 任务 ID；不整段复制 GDScript/Shader/资产，不把第三方/非商业代码/素材带进库。
- **完成后抽取（强制）**：每个复刻任务完成后，按 `game-tech/templates/tech-extraction.md` 判断是否有新方案/新参数/新坑；有则更新 `SOLUTIONS/` + `INDEX.md`，引用第三方则更新 `CREDITS.md`；`commit_paths` 包含 `game-tech/`。
- **门禁/复评**：QA 与独立美术复评检查“是否复用已有方案而非重复造轮子”；新条目必须有参数/证据/限制，未实现项标“方案（未实现）”，不能当验收依据。
- **校验**：所有链接路径存在；无密钥/会话 ID/参考素材/第三方 IP；`INDEX.md` 与条目一致；至少 3 条带真实性能/验收数据。自检命令见 `game-tech/README.md` §6。
- **归档**：`tools/sync_game_task.py` 的 include 已含 `game-tech/`；先提交再 sync。

## 3. 分类与角色

| 类型 | 规划文件 | 默认角色 |
| --- | --- | --- |
| 游戏原型 / Godot / Three.js | `docs/task-plans/game-demos.md` | `game-engineer` |
| 3D 建模 / 骨骼 / 蒙皮 / 动画 / 渲染 | `docs/task-plans/3d-assets.md` | `game-engineer` / `game-artist` |
| 技术文档 / 视频拆解 / 调研 / 交互 HTML | `docs/task-plans/research-docs.md` | `general-purpose` |
| 环境 / 工具 / MCP / 部署 / Git | `docs/task-plans/infra.md` | `general-purpose` |
| 不确定 / 需澄清 | `docs/task-plans/inbox.md` | 先纯文本澄清 |

**引擎默认**：复刻/游戏 Demo 默认 **Godot 4.6 + GL Compatibility**；Three.js/Unity/Unreal 仅当用户明确指定、或参考/交付必须是 Web/其他引擎时使用，task/TECH 写例外理由。默认复用 `game-tech/` 的 Godot 方案，不另起同玩法其他引擎版本。

角色流水线（视觉/游戏任务）：

```text
game-designer 规格 → game-art-director brief → game-artist 实现
→ game-engineer 技术/性能 → game-qa-lead 验收 → game-art-director 独立复评
```

- 一个任务一个角色；禁止实现者自审美术/自签 QA。
- 一个大功能拆成多个有依赖的任务；不要一个 worker 同时做美术+程序+QA。
- 复刻类任务先读 [`game-replication-playbook.md`](game-replication-playbook.md)：8 阶段、P0–P2 brief、QA/复评门禁、工具矩阵与失败/重试案例；交互版见 [`game-replication-playbook.html`](game-replication-playbook.html)。
- 资产优先级：`game-assets/` 已有可复用原创/CC0 > 新原创程序化/手绘 > 新 CC0/CC-BY（记录来源/署名）> 明确许可的付费/生成资产；非商业参考/素材不进链。

### 技能路由（worker 内，不是消息路由）

游戏/3D/three.js 任务，worker 在写代码前必须：

1. 读 `.claude/skills/gamedev-router/SKILL.md`，识别引擎与版本（`project.godot` → Godot；three vendor/`package.json` → three.js）；
2. 按任务选择 **2–3 个 active skills**（`.claude/skills/` 下），不要加载全部 79 个；
3. 只读选中的 `SKILL.md`，`references/` 按需；
4. 按技能里的检查清单实现并跑 headless/浏览器验证；
5. 在 result 的「关键 skills / 工具」记录实际读过的 active skill，不把 vendor-only 写成已加载。

可加载清单、版本警告和盲测证据见 [`game-dev-skill-router.md`](game-dev-skill-router.md)。
Unity/Unreal/Roblox 等未激活技能留在 `third_party/`，需要时按文档激活，不默认加载。

## 4. 主 Agent 执行步骤

1. **解析**：目标、约束、交付物、链接、相关文件、是否需要原创/许可证边界。
2. **分类**：落到上表；不确定放 `inbox.md` 并问一个纯文本问题。
3. **判线程**：
   - 新独立目标 → 新 `T-YYYYMMDD-NNN`；
   - 补充 / 重试 / 修 bug / 复测 / 文档沉淀 → 续父任务线程：
     - 父任务下加 `- 后续:`；
     - 子任务写 `- 线程:` / `- 父任务:`；
     - task JSON 带 `parent` / `followup_of` / `root_task` / `context_paths`；
     - 失败重试要基于残留工程续跑，不重写可用部分。
4. **写 task JSON**：自包含 prompt，包含参考、目标、范围、约束、验收、媒体、原创/许可证边界；技术复用写 `tech_refs`，资产复用写 `asset_ids`。
5. **enqueue** → **立即回执**，结束 turn；不要在主会话等 worker。
6. 后续状态查询只读 `task_dispatcher.py list/status`，不重复汇总。

## 5. 任务 JSON 模板

```json
{
  "category": "game-demo",
  "cwd": "<repo>",
  "plan_file": "docs/task-plans/game-demos.md",
  "notify": true,
  "id": "T-YYYYMMDD-NNN",
  "title": "短标题",
  "agent": "game-engineer",
  "model": "deepseek-flash",
  "parent": "T-...",
  "followup_of": "T-...",
  "root_task": "T-...",
  "depends_on": ["T-..."],
  "tech_refs": ["GT-R01", "GT-R04"],
  "asset_ids": ["kaykit-knight"],
  "context_paths": ["project/docs/TECH.md", "project/docs/迭代记录.md"],
  "commit_paths": ["project/", "docs/task-plans/game-demos.md", "game-tech/"],
  "prompt": "目标、参考、范围、验收、媒体、原创/许可证、失败处理"
}
```

- 新任务省略 `parent` / `followup_of` / `root_task` / `depends_on`。
- `tech_refs` 指向 `game-tech/INDEX.md` 的 ID；`asset_ids` 指向 `game-assets/MANIFEST.json` 的 id。
- `commit_paths` 至少覆盖：项目目录、`docs/task-plans/*.md`；有截图/QA/压测/经验文档/技术条目时也要覆盖，避免工作区尾巴。
- `notify: true` 时 runner 会通过 `cc-connect send` 发结果摘要。

## 6. 队列、依赖与重试

| 目录 | 含义 |
| --- | --- |
| `~/.cc-connect/tasks/pending` | 待启动 |
| `running` | 执行中 |
| `done` | 完成且已发布 Git（`git.json status=published/no_changes/skipped`） |
| `failed` | 失败/中断；保留 `result.md` 与残留工程，可续跑 |

- 默认最多 3 个并行 worker；`CC_TASK_WORKERS` 调整需重启 daemon。
- `depends_on` 只有父任务 done + Git 发布后才会启动；适合“brief → 实现 → QA → 复评”链。
- 失败重试：新建 retry 子任务，parent 指向 failed 任务，prompt 要求盘点残留、先可运行再补功能；后续任务依赖改为 retry 任务。
- 失败不要无声消失：result 必须写最后完成状态、已落盘文件、可复现命令、下一步。

## 7. 结果、媒体、skills、README

每个 worker 结果必须包含：

1. **结论先行**：做了什么、验证结果、风险/未完成。
2. **媒体**：视觉/游戏/3D 任务用 `cc-connect send --image/--video` 发 1–3 个代表性附件；纯代码/调研有图也发。
3. **关键 skills / 工具**：一行，实际使用的 Claude Skill、agent 角色、关键工具/验证手段（1–5 条，禁止编造）；游戏任务写 `gamedev-router` 实际选中的 active skills（如 `godot-2d-movement` + `platformer` + `game-feel`）；dispatcher 会提取并保留在飞书摘要。
4. **README 效果展示**：项目 `README.md` 必须有「效果展示」：1–3 张关键截图 + 1 个 GIF（或视频链接），相对路径；没有 GIF 时从 MP4 转 GIF；不要只列路径。
5. **验收证据**：smoke/真实 GPU 截图/console/FPS/QA 报告，按任务类型。
6. **技术抽取**：完成后按 `game-tech/templates/tech-extraction.md` 判断是否新增/更新方案；result 写新增 ID 与 `tech_refs`；不复用已有方案要写理由。

## 8. Git 发布

- daemon 在任务 done 后调用 `tools/git_publisher.py`：
  `git add --ignore-errors -- <commit_paths>` → commit → `git push origin <current-branch>`。
- 只 add 声明路径；不 force；不动无关工作区。
- 工作/发布源：`modelfw_demo`（PUBLIC，`feat/ai-slice`），提交前确认无密钥/会话 ID。
- **最终归档：`game_task`（PUBLIC，唯一最终归档）**：代码/资产/工作流/任务文档统一同步到这里；
  `tools/sync_game_task.py` 负责从 `modelfw_demo` 的 tracked HEAD 生成快照并推送。
- `modelfw-tasks` **已废弃/归档**，不再更新；任务记录统一进 `game_task`。
- 共享资产库改动：`commit_paths` 至少含 `game-assets/`；先 `import_asset.py verify` 再提交；`sync_game_task.py` 只读 HEAD，**先提交再 sync**。
- 技术方案库改动：`commit_paths` 至少含 `game-tech/`；提交前跑 README §6 的链接/密钥/索引自检；同样先提交再 sync。
- 任务完成后做一次 `git status` 尾巴检查；若产物在 `commit_paths` 外，补提交；收尾/批次完成时运行 `game_task` 同步。

## 9. 常用命令

```bash
# 入队 / 查看
python3 tools/task_dispatcher.py enqueue --file /tmp/task_<id>.json
python3 tools/task_dispatcher.py list
python3 tools/task_dispatcher.py status <id>

# Git 发布
python3 tools/git_publisher.py status
python3 tools/git_publisher.py publish-all

# 共享资产库
python3 game-assets/tools/import_asset.py list
python3 game-assets/tools/import_asset.py verify
python3 game-assets/tools/import_asset.py import --id <id> --target ../<game>
python3 tools/sync_game_task.py --target ../game_task --dry-run

# 队列巡检（可选）
python3 tools/task_monitor.py --force
```

## 10. 已知边界

- 主 Agent 不直接实现长任务；但路由机制维护、纯问答、状态查询可直接处理。
- `~/.cc-connect/tasks` 可能含飞书会话/用户 ID，**不直接入库**；任务台账用脱敏同步。
- 公开仓库提交前必须扫描 token/私钥/会话 ID。
- 生成式工具/资产的许可证要单独记录；非商业许可的工具不得用于商业项目。
- 依赖 worker 的视觉质量必须由 `game-art-director` / `game-qa-lead` 独立验收，不能自签。
- `gamedev-router` 只负责“worker 内选技能”，不派任务、不改角色分工；`team-task-routing` 负责“消息 → worker”。两者不要混用。
- 不批量激活 79 个技能；不运行上游安装脚本/`npx` 盲跑；激活新技能必须补 NOTICE、版本核对与最小验证。
- `game-tech/` 只存文档/链接/模板；代码与资产仍留在源项目和 `game-assets/`；非商业/受限组件只标注，不复制。`game-tech` 不能替代 QA/真实 GPU 证据，新项目必须复测。
