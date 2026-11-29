---
name: team-task-routing
description: "Route substantive Feishu / cc-connect messages into the repo task dispatcher: classify, create the plan record, write a self-contained task JSON, enqueue a detached worker, keep follow-ups on the parent thread, and enforce media/README/skills/git publication rules."
---

# Team Task Routing

Use this when the user sends a substantive task through Feishu / cc-connect and expects work to happen asynchronously.

## Steps

1. **Parse** the goal, constraints, deliverables, links, and relevant files.
2. **Classify** into one of: `game-demo`, `3d-asset`, `docs-research`, `infra`, `inbox`.
3. **Find the thread.** If this is a supplement / retest / doc consolidation / fix / retry of an existing task, continue that task's thread. Do not create a new top-level task.
4. **Write the plan record** in `docs/task-plans/<category>.md`:
   - new goal: new `## T-YYYYMMDD-NNN` block;
   - follow-up: add `- 后续:` under the parent, and add `- 线程:` / `- 父任务:` to the child;
   - failed retry: new child id, parent = failed task, prompt must inspect the residual project and continue from it.
5. **Write a self-contained task JSON** (`/tmp/task_<id>.json`):

```json
{
  "category": "game-demo",
  "cwd": "<repo>",
  "plan_file": "docs/task-plans/game-demos.md",
  "notify": true,
  "id": "T-YYYYMMDD-NNN",
  "title": "short title",
  "agent": "game-engineer",
  "model": "deepseek-flash",
  "parent": "T-...",
  "followup_of": "T-...",
  "root_task": "T-...",
  "depends_on": ["T-..."],
  "context_paths": ["project/docs/TECH.md"],
  "commit_paths": ["project/", "docs/task-plans/game-demos.md", "project/docs/shots/"],
  "prompt": "goal, references, constraints, deliverables, verification, media, licensing"
}
```

- New goal: omit `parent` / `followup_of` / `root_task` / `depends_on`.
- `commit_paths` must cover project + plan + screenshots/GIF/MP4 + QA/stress/experience artifacts; otherwise the working tree will have leftovers.
- **Game-dev tasks:** put the skill-routing contract in the prompt: worker starts with the project
  `gamedev-router`, selects **2–3 active skills** (`.claude/skills/`), reads them before writing code,
  never bulk-loads the catalog, and records the actual skills in the result's `关键 skills / 工具`.
  Reference: `docs/workflows/game-dev-skill-router.md`.
6. **Enqueue** and end the turn immediately:

```bash
python3 tools/task_dispatcher.py enqueue --file /tmp/task_<id>.json
python3 tools/task_dispatcher.py list
```

7. **Reply** with task id, assigned role, scope, queue status, and that the worker will report with media.

## Hard rules

- One task = one role: designer `game-designer`; brief/review `game-art-director`; visuals/assets `game-artist`; gameplay/performance `game-engineer`; acceptance `game-qa-lead`; red team `game-red-team`; research/infra `general-purpose`.
- Visual/game deliverables must send 1–3 screenshots/GIF/MP4 via `cc-connect send`; text alone is not enough.
- **README 效果展示**: every project README must contain 1–3 key screenshots + 1 GIF (or video link), relative paths; no GIF → convert from MP4; no CDN; check links exist.
- **关键 skills / 工具**: worker result must end with one line listing actual Claude Skill names, agent role, and key tools/verification (1–5, no fabrication). Dispatcher extracts it for Feishu. For game-dev work, name the actual active skills read via `gamedev-router` (e.g. `godot-2d-movement` + `platformer` + `game-feel`); do not list vendor-only skills as if loaded.
- **Skill routing (worker side)**: `gamedev-router` is separate from this message router. It selects 2–3 active game-dev skills inside the worker; it must not activate Unity/Unreal/other engines or copy the whole vendor tree. One router decision + 2–3 active skills per request; testing/CI may add `godot-gdscript-headless-testing` for that subtask.
- **No blind installs**: do not run upstream install scripts, `npx`, or `pip install` just because a skill mentions them; require explicit approval and record the version/license.
- **Git publication**: `git_publisher` commits/pushes declared `commit_paths`; never force-push; public repo, no secrets/session IDs. Audit `git status` after tasks for leftovers.
- Original or licensed assets only; record license/source. Do not copy game IP, logos, paid assets, or non-commercial-licensed tools/assets into commercial projects.
- Follow-ups must read the parent result and `context_paths`; write new lessons back to the original project docs.
- Do not block the main turn waiting for a worker. Use the dispatcher.
- Failed task: report real state and residual files; retry from residual, do not claim success.
