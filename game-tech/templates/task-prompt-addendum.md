# 新复刻任务 prompt 追加段（tech_refs / 复用 / 抽取）

> 把下面这段追加到 task JSON 的 `prompt` 末尾；按任务删改。  
> 配套字段：`tech_refs`、`asset_ids`、`commit_paths`。

## 1. 追加段（可直接复制）

```text
【技术复用】
- 开工前读 `game-tech/INDEX.md`，按领域/引擎/来源任务检索；选 1–3 条最接近的方案，task JSON 写 `tech_refs`（例：["GT-R01","GT-R04"]）。
- 读条目里的“方案/参数/坑”，再打开它链接的源项目代码；不要跨项目整段复制 GDScript/Shader/资产。
- 如果决定不复用，在 result 写一句理由（版本不兼容/规模差异/许可不允许）。
- 资产先查 `game-assets/`；能复用写 `asset_ids` + 许可/署名，不重复生成/下载。

【实现与验收】
- 先走 `gamedev-router`，识别 Godot 4.6 / three.js r180 等版本，选 2–3 个 active skills，读后再写代码。
- 性能按 `game-tech/templates/perf-budget.md`：vsync off、预热 60 帧 + 8s、报 avg/P95/1% low/dc/规模/loadavg；不只报平均 FPS。
- 视觉按 `game-tech/templates/art-brief.md` / `qa-gate.md`：P0 全关 + 独立 QA/美术复评；25%/灰阶/剪影/4×。

【完成后沉淀】
- 用 `game-tech/templates/tech-extraction.md` 判断是否有新方案/新参数/新坑；有则新增/更新 `game-tech/SOLUTIONS/<area>/<ID>-<slug>.md`，并在 `INDEX.md` 加一行。
- 引用第三方组件更新 `game-tech/CREDITS.md`；非商业/受限组件标注不可商用。
- `commit_paths` 包含 `game-tech/`；result 写新增条目 ID 与 `tech_refs`。
- 先提交再 `python3 tools/sync_game_task.py --target ../game_task --commit --push`；失败报告最后命令/错误。

【约束】
- 只文档/代码/资产按任务范围；不引入第三方运行时依赖；不复制第三方 IP/未许可素材；密钥/会话 ID 不入库。
```

## 2. task JSON 字段示例

```json
{
  "id": "T-YYYYMMDD-NNN",
  "category": "game-demo",
  "agent": "game-engineer",
  "plan_file": "docs/task-plans/game-demos.md",
  "cwd": "<repo>",
  "tech_refs": ["GT-R01", "GT-R04"],
  "asset_ids": [],
  "commit_paths": ["<project>/", "docs/task-plans/game-demos.md", "game-tech/"],
  "notify": true,
  "prompt": "...\n\n【技术复用】..."
}
```

## 3. 角色追加

| 角色 | 追加要求 |
| --- | --- |
| `game-designer` | 规格里写清“可复用方案候选/非目标/验收口径”；不做实现/美术。 |
| `game-art-director` | brief 前先读 `game-tech` 相关条目；复评检查是否复用而非重复造轮子。 |
| `game-artist` | 用 `art-brief` + `game-assets`；不复制参考素材；视觉文件所有权。 |
| `game-engineer` | 用 `perf-budget` + `tech_refs`；逻辑/视图分离；失败可续跑。 |
| `game-qa-lead` | 用 `qa-gate`；独立复跑；P0 全关；NOT ASSESSED 写清。 |
| `game-red-team` | 在 QA/美术签字后对抗审查；找可复现的质量/证据/性能/逻辑问题。 |

## 4. 提交前自检

- [ ] `tech_refs` 里的 ID 在 `game-tech/INDEX.md` 存在。
- [ ] `commit_paths` 覆盖项目/计划/QA/媒体/经验/`game-tech/`。
- [ ] 新增/更新条目链接可打开（`templates/tech-extraction.md` §9）。
- [ ] 无密钥/会话 ID/第三方 IP/参考帧。
- [ ] 先提交再 sync；失败报告最后命令/错误。
