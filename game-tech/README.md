# game-tech · 通用游戏技术方案库

**与游戏项目平级的可复用技术方案库。** 首批 20 条 + 2026-12-01 新增 R14，共 **21 条**方案（渲染 14 / 玩法 3 / 系统 3 / 工程 1），从已完成或已验收的复刻项目中抽取。每条只写**问题 → 方案/公式/参数 → 代码链接 → 引擎/版本 → 性能/证据 → 坑 → 复用 checklist → 许可**，不复制整段代码或资产。

> 目的：下一次复刻先查方案、再决定是否重复造轮子；把“这个项目里踩过的坑”变成“下一个项目的默认值”。条目状态与证据强度见 [`INDEX.md`](INDEX.md)。

## 效果展示

![game-tech 结构图：4 个领域、20 条方案、来源项目与维护流程](tech-map.png)

> 结构图由本次任务用 Pillow 生成，是**首批 20 条**的快照；2026-12-01 新增的 R14 见 [`INDEX.md`](INDEX.md)。图中的 FPS/验收数字均可回到来源项目文档复核。

## 1. 与 `game-assets/`、`docs/` 的分工

| 目录 | 存什么 | 不存什么 | 复用方式 |
| --- | --- | --- | --- |
| `game-assets/` | **payload**：GLB、贴图、音频、预览、`MANIFEST.json`、sha256、许可 | 方法/参数/踩坑 | `import_asset.py import --id <id> --target <game>`，复制到目标项目 |
| `game-tech/`（本目录） | **方法**：方案、公式、参数、代码位置、性能/验收证据、坑、checklist、模板 | 第三方代码/资产、密钥、参考帧 | 先读条目 → 在目标项目**重新实现** → 链接回源项目；不跨项目复制运行时代码 |
| `docs/workflows/` | 流程/门禁/任务路由/playbook | 单条技术方案 | 任务开工前读流程；技术细节落到 `game-tech/` |
| `docs/experience/` | 单次任务的短经验（日期、结论、数字） | 可复用的完整方案 | 由 playbook/`game-tech` 汇总；experience 保留原始上下文 |

一句话：**资产复制，方案重写；两边都记录来源。**

## 2. 目录

```text
game-tech/
├── README.md                 # 本文件：用途 / 分工 / 使用 / 维护 / 校验 / 许可
├── INDEX.md                  # 21 条方案索引：按领域 / 引擎 / 任务 / 状态检索
├── CREDITS.md                # 引用到的第三方组件、许可与不可商用边界
├── tech-map.png              # README 结构图（Pillow 生成）
├── SOLUTIONS/
│   ├── rendering/            # 14：水体、焦散、海洋、雨/积水、3D 像素、法线受光、日照、日月影、遮挡、雷达、拖尾、溪流、玻璃烟雾
│   ├── gameplay/             # 3：Swarmforge 3000 单位、Legionfall RTS+TD+rogue、修仙 auto-battler/hub
│   ├── systems/              # 3：Tripo/Blender 资产、Action Forge/MediaPipe 动画、Foliage Forge 植被
│   └── tools/                # 1：技能路由 + 任务调度 + 资产库 + README 媒体 + QA 门禁
└── templates/
    ├── tech-extraction.md    # 任务完成后抽取一条方案
    ├── perf-budget.md        # 性能预算（P95/dc/规模曲线）
    ├── art-brief.md          # 美术 brief（P0–P2 + 参数 + fail-closed）
    ├── qa-gate.md            # QA + 独立美术复评门禁
    └── task-prompt-addendum.md # 新复刻任务 prompt 追加段（tech_refs/复用/抽取）
```

## 3. 怎么用（任务开工前 / 实现中 / 完成后）

### 3.1 开工前

1. 打开 [`INDEX.md`](INDEX.md)，按**领域**、**引擎**、**来源任务**三张表查一遍。
2. 选 1–3 条最接近的方案，把 ID 写进 task JSON 的 `tech_refs`（例：`["GT-R01","GT-R04"]`）。
3. 读条目里的“方案/参数”和“坑”，再打开它链接的源项目代码；**不要**从别的项目整段复制 GDScript/Shader。
4. 如果决定不复用，在 result 里写一句理由（版本不兼容、规模差异、许可不允许等）。

### 3.2 实现中

- 参数先按条目默认值起步，再按目标尺寸/设备实测调整；偏离默认值要记录原因与实测值。
- 性能对照用 [`templates/perf-budget.md`](templates/perf-budget.md)，不要只看平均 FPS。
- 视觉验收用 [`templates/art-brief.md`](templates/art-brief.md) 与 [`templates/qa-gate.md`](templates/qa-gate.md)；P0 全关才放行。

### 3.3 完成后（强制）

1. 用 [`templates/tech-extraction.md`](templates/tech-extraction.md) 判断：这次有没有**新方案**、**新参数**或**新坑**？
2. 有则新增/更新 `SOLUTIONS/<area>/<slug>.md`，在 `INDEX.md` 加一行；引用了第三方组件就更新 `CREDITS.md`。
3. `commit_paths` 包含 `game-tech/`；result 写新增条目 ID 与 `tech_refs`。
4. QA/独立美术复评检查：是否复用了已有方案？重复造轮子有没有理由？新条目有没有证据/参数/限制？

## 4. 状态与证据口径

| 状态 | 含义 | 能否作为放行依据 |
| --- | --- | --- |
| **已验证** | 源任务 done，且有 smoke/真实 GPU/QA 证据；数字可复核 | 可作为参考，但仍需在新项目复测 |
| **已实现** | 可运行，但 QA/美术复评未闭环、或外放 REJECT | 只能作为技术参考，不能宣称视觉通过 |
| **实验/WIP** | 有工程/数据，但验收未完成或父任务 failed | 先盘点残留再续跑 |
| **方案（未实现）** | 只有调研/任务记录，没有代码/性能 | 不能作为证据；按 PoC 计划先验证 |
| **流程** | 工作流/门禁/模板，不是渲染或玩法实现 | 按流程执行并留证据 |

- **【事实】**：仓库文件/命令输出/QA 报告可复核；**【推断】**：经验外推或未实测；**【提案】**：目标值，不是已达成值。
- 条目里的 FPS/dc 均标来源任务；不同机器/负载不可直接横比。Intel HD Graphics 6000 是本仓库多数项目的基线。
- 只有 1 条数据点不算“性能结论”；至少给规模曲线或 720p/1080p 两档。

## 5. 维护规则（新增/更新一条方案）

1. **先确认可复用**：至少被 1 个项目实际使用，或有可复现的实验；纯想法放 `docs/design/`，不进本库。
2. **只链接，不复制**：代码写相对路径 + 函数/节点名；不要贴整段 shader/GDScript，不复制第三方资产。
3. **写清证据**：任务 ID、分辨率、设备/渲染器、采样方法、FPS/P95/dc/规模；失败/REJECT 也写，失败教训同样可复用。
4. **写清边界**：引擎/版本（Godot 4.6、three.js r180、Blender 3.4.1/4.2）、平台、许可、不可商用组件。
5. **更新索引**：`INDEX.md` 的领域/引擎/任务表与条目一致；ID 一旦发布不改名。
6. **校验后再提交**：见 §6；`sync_game_task.py` 已把 `game-tech/` 加入归档白名单，先提交再 sync。

## 6. 校验（提交前）

```bash
# 1) 相对链接存在（在仓库根目录运行）
python3 - <<'PY'
import re, pathlib
root = pathlib.Path('.')
bad = []
for md in root.glob('game-tech/**/*.md'):
    for m in re.finditer(r'\[[^\]]*\]\(([^)#]+)(?:#[^)]*)?\)', md.read_text(encoding='utf-8')):
        t = m.group(1).strip()
        if t.startswith(('http://','https://','mailto:')) or t == '':
            continue
        p = (md.parent / t).resolve()
        if not p.exists():
            bad.append(f'{md}: {t}')
print('BROKEN', len(bad))
for b in bad[:30]: print(b)
raise SystemExit(1 if bad else 0)
PY

# 2) 密钥 / 会话 ID / 参考素材扫描
grep -RInE 'ghp_|sk-[A-Za-z0-9]{20,}|BEGIN [A-Z ]*PRIVATE KEY|ou_[A-Za-z0-9]{20,}|oc_[A-Za-z0-9]{20,}' game-tech || true

# 3) 索引与条目一致（21 条、ID 唯一、文件存在）
python3 - <<'PY'
import re, pathlib
idx = pathlib.Path('game-tech/INDEX.md').read_text(encoding='utf-8')
ids = re.findall(r'GT-[A-Z]\d{2}', idx)
files = sorted(pathlib.Path('game-tech/SOLUTIONS').glob('*/*.md'))
print('index_ids', len(set(ids)), 'entry_files', len(files))
assert len(set(ids)) == len(files) == 21
for f in files:
    assert f.read_text(encoding='utf-8').startswith('# '), f
print('INDEX_OK')
PY

# 4) 归档 dry-run（先提交再跑正式 sync）
python3 tools/sync_game_task.py --target ../game_task --dry-run
```

## 7. 许可 / IP / 安全

- 本库**不包含**第三方代码、模型、贴图、音频、字体或参考视频帧；只写路径与结论。
- 第三方组件在 [`CREDITS.md`](CREDITS.md) 记录许可；**非商业**参考/工具（如 Foliage Forge 的参考实现、Mixamo 样例、Pose_AI 准确模式）只做功能研究，**不得**进入商业构建或再分发。
- 参考视频只用于机制/视觉语言研究，抽帧只放 `/tmp`；仓库内不保留参考素材。
- 不写密钥、token、会话 ID、账号、内网地址；不把 `~/.cc-connect` 的运行时数据带进文档。
- CC0 只覆盖版权，不覆盖商标；不得用原作者/工具名义背书。

## 8. 已知边界

- 21 条中 **R10 遮挡 4 种**、**R11 的连锁闪电部分**、**R08 的昼夜窗户专项**仍是 queued/方案状态，没有实现与性能数据；条目已明确标注，不能当验收依据。
- 多数性能数据来自 Intel HD Graphics 6000 / macOS / Godot 4.6 GL Compatibility；换设备/渲染器必须复测。
- 代码链接指向源项目当前路径；重构/改名后要跑 §6 的链接检查。
- 本库不能替代 QA、独立美术复评与真实 GPU 截图；它只提供“起点与坑”。

## 9. 来源与更新记录

- 首批来源：`docs/workflows/game-replication-playbook.md`、`docs/experience/*.md`、`docs/task-plans/*.md`、各项目 `docs/TECH.md` / `docs/迭代记录.md` / QA/art-review。
- 工作流接入：`docs/workflows/agent-routing.md`、`docs/workflows/game-replication-playbook.md`、`tools/sync_game_task.py`。
- 2026-11-30：首批 20 条建立；`tech_refs` 与“完成后抽取”规则写入 agent-routing / playbook；`game-tech/` 加入 game_task 归档。
- 2026-12-01：新增 **R14 玻璃烟雾 raymarch**（T-20261201-003，three.js r180/WebGL2，19/19 检查、Intel HD 6000 59.5–60 FPS）；INDEX/CREDITS 同步。
