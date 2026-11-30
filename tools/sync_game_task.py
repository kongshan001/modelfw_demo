#!/usr/bin/env python3
"""把 modelfw_demo 的 HEAD 已跟踪文件同步到 game_task 最终归档。

game_task 是代码 / 资产 / 工作流 / 任务文档的唯一最终归档；modelfw_demo 是工作与
发布源；modelfw-tasks 已废弃。同步只读取 ``git archive HEAD``，工作区未提交、未跟踪
和 .gitignore 忽略的内容不会进入归档。

用法（在 modelfw_demo 仓库根目录）::

    python3 tools/sync_game_task.py --target ../game_task --dry-run
    python3 tools/sync_game_task.py --target ../game_task --commit --push

脚本流程：白名单过滤 -> git archive -> 校验（路径/大小/密钥）-> 目标 ``git rm -r .``
-> 解压 -> 生成 README.md / MANIFEST.md / .gitignore -> 可选 commit / push（不 force）。
"""

from __future__ import annotations

import argparse
import fnmatch
import json
import os
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
import time
from collections import Counter
from datetime import datetime
from pathlib import Path, PurePosixPath

# ---------------------------------------------------------------------------
# 归档白名单 / 黑名单
# ---------------------------------------------------------------------------

INCLUDE_TOP_PREFIXES = ("godot-", "blender-", "threejs-", "craft-")
INCLUDE_TOP_EXACT = {
    "agent-probes",
    "animation-retarget-kit",
    "portable-core",
    "web-html-tower-defense",
    "action-forge-test",
    "foliage-forge",
    "game-assets",
    "game-tech",
    "third_party",
    "docs",
    "tools",
}
INCLUDE_FILE_EXACT = {"CLAUDE.md"}
INCLUDE_PATH_PREFIXES = (".claude/agents/", ".claude/skills/")

EXCLUDE_DIR_PARTS = {
    ".godot",
    ".import",
    ".cc-connect",
    ".tripo",
    "tripo-out",
    "__pycache__",
    ".cache",
    ".venv",
    "venv",
    "node_modules",
    "bench_results",
    "bench_dll_split",
    "ark-examples",
    "product-scout",
    "cpp",
    ".github",
}
EXCLUDE_FILE_GLOBS = ("*.blend1", "*.lock", ".DS_Store", "*.pyc", "*.pyo")
EXCLUDE_TOP_GLOBS = ("bench_*", "benchmark*", "cmodel*")
EXCLUDE_TOP_EXACT = {
    "compare.py",
    "demo_batch.py",
    "pytest.ini",
    "Makefile",
}

# 额外的 fail-closed 防护：密钥 / 凭证类文件名不进入归档
SECRET_FILE_GLOBS = (
    ".env",
    ".env.*",
    "*.pem",
    "*.key",
    "*.p12",
    "*.pfx",
    "*.keystore",
    "id_rsa*",
    "id_ed25519*",
    "credentials*",
    "secrets*",
)

SECRET_PATTERNS = (
    re.compile(rb"(?<![A-Za-z0-9])ghp_[A-Za-z0-9]{20,}"),
    re.compile(rb"(?<![A-Za-z0-9])sk-[A-Za-z0-9]{20,}"),
    re.compile(rb"(?<![A-Za-z0-9])oc_[A-Za-z0-9]{20,}"),
    re.compile(rb"(?<![A-Za-z0-9])ou_[A-Za-z0-9]{20,}"),
    re.compile(rb"-----BEGIN [A-Z ]*PRIVATE KEY-----"),
)

MAX_FILE_BYTES = 100 * 1024 * 1024  # GitHub 单文件硬上限
WARN_FILE_BYTES = 50 * 1024 * 1024

SHOWCASE_SHOTS = (
    ("Legionfall · 军团陨落 — 总览", "godot-legion-td/docs/shots/01_overview.png"),
    ("Legionfall — 战斗", "godot-legion-td/docs/shots/02_battle.png"),
    ("Legionfall — 英雄技能", "godot-legion-td/docs/shots/03_hero_skill.png"),
)
SHOWCASE_GIF = ("Legionfall 10 秒实机", "godot-legion-td/docs/legionfall_10s.gif")


# ---------------------------------------------------------------------------
# 基础工具
# ---------------------------------------------------------------------------


def log(msg: str) -> None:
    print(msg, flush=True)


def die(msg: str, code: int = 1) -> None:
    print(f"ERROR: {msg}", file=sys.stderr, flush=True)
    sys.exit(code)


def run_git(repo: Path, *args: str, check: bool = True, timeout: int | None = None):
    return subprocess.run(
        ["git", *args],
        cwd=str(repo),
        check=check,
        timeout=timeout,
        text=True,
        encoding="utf-8",
        errors="surrogateescape",
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
    )


def git_out(repo: Path, *args: str) -> str:
    return run_git(repo, *args).stdout.strip()


def human_size(num: int) -> str:
    value = float(num)
    for unit in ("B", "KiB", "MiB", "GiB"):
        if value < 1024 or unit == "GiB":
            return f"{value:.1f} {unit}" if unit != "B" else f"{int(value)} B"
        value /= 1024
    return f"{value:.1f} GiB"


def is_allowed(path: str) -> bool:
    """只允许白名单顶层/子路径，并应用全部排除规则。"""
    parts = path.split("/")
    if not path or path.startswith("/") or any(p in ("", ".", "..") for p in parts):
        return False
    top = parts[0]
    if not (
        top.startswith(INCLUDE_TOP_PREFIXES)
        or top in INCLUDE_TOP_EXACT
        or path in INCLUDE_FILE_EXACT
        or path.startswith(INCLUDE_PATH_PREFIXES)
    ):
        return False
    if any(part in EXCLUDE_DIR_PARTS for part in parts[:-1]):
        return False
    name = parts[-1]
    if any(fnmatch.fnmatchcase(name, pat) for pat in EXCLUDE_FILE_GLOBS):
        return False
    if any(fnmatch.fnmatchcase(name, pat) for pat in SECRET_FILE_GLOBS):
        return False
    if any(fnmatch.fnmatchcase(top, pat) for pat in EXCLUDE_TOP_GLOBS):
        return False
    if top in EXCLUDE_TOP_EXACT:
        return False
    return True


def list_source_files(source: Path) -> list[str]:
    raw = subprocess.check_output(
        ["git", "ls-files", "-z"],
        cwd=str(source),
    )
    files = [p for p in raw.decode("utf-8", "surrogateescape").split("\0") if p]
    return sorted(files)


def archive_paths_for(files: list[str]) -> list[str]:
    paths: set[str] = set()
    for path in files:
        if path in INCLUDE_FILE_EXACT:
            paths.add(path)
        elif path.startswith(".claude/"):
            paths.update({".claude/agents", ".claude/skills"})
        else:
            paths.add(path.split("/", 1)[0])
    return sorted(paths)


def scan_secret_bytes(fileobj, chunk_size: int = 1024 * 1024) -> list[str]:
    """分块读取并返回命中的密钥模式（chunk 间保留 64B 重叠）。"""
    hits: list[str] = []
    overlap = b""
    while True:
        chunk = fileobj.read(chunk_size)
        if not chunk:
            break
        data = overlap + chunk
        for pattern in SECRET_PATTERNS:
            match = pattern.search(data)
            if match:
                hits.append(match.group(0)[:40].decode("utf-8", "replace"))
        overlap = data[-64:]
    return hits


# ---------------------------------------------------------------------------
# 归档构建与校验
# ---------------------------------------------------------------------------


def build_archive(source: Path, files: list[str], tar_path: Path) -> None:
    paths = archive_paths_for(files)
    log(f"[1/6] git archive HEAD -> {tar_path.name}（{len(paths)} 个路径）")
    proc = run_git(source, "archive", "--format=tar", "-o", str(tar_path), "HEAD", "--", *paths)
    if proc.returncode != 0:
        die(f"git archive 失败：{proc.stderr.strip()}")
    log(f"      tar 大小 {human_size(tar_path.stat().st_size)}")


def validate_archive(tar_path: Path, allowed: set[str]) -> dict:
    log("[2/6] 校验归档：路径 / 大小 / 密钥扫描")
    seen: set[str] = set()
    skipped = 0
    total_bytes = 0
    max_file = ("", 0)
    secret_hits: list[tuple[str, str]] = []
    bad_members: list[str] = []

    with tarfile.open(tar_path, "r:") as tf:
        for member in tf:
            name = member.name.rstrip("/")
            if not name or name == ".":
                continue
            parts = PurePosixPath(name).parts
            if name.startswith("/") or ".." in parts:
                bad_members.append(name)
                continue
            if member.isdir():
                continue
            if not member.isfile():
                bad_members.append(f"{name}（非普通文件，syncing 拒绝 symlink/hardlink）")
                continue
            if name not in allowed:
                skipped += 1
                continue
            seen.add(name)
            total_bytes += member.size
            if member.size > max_file[1]:
                max_file = (name, member.size)
            if member.size >= MAX_FILE_BYTES:
                die(f"文件超过 100 MiB：{name} ({human_size(member.size)})")
            if member.size > WARN_FILE_BYTES:
                log(f"      WARN 大文件 {human_size(member.size)}：{name}")
            fileobj = tf.extractfile(member)
            if fileobj is None:
                die(f"无法读取 tar 成员：{name}")
            hits = scan_secret_bytes(fileobj)
            if hits:
                secret_hits.append((name, hits[0]))

    missing = allowed - seen
    if bad_members:
        die("归档中存在非法成员：\n  " + "\n  ".join(bad_members[:10]))
    if missing:
        die(f"归档缺少 {len(missing)} 个白名单文件，例如：{sorted(missing)[:5]}")
    if secret_hits:
        detail = "\n  ".join(f"{name}: {hit}" for name, hit in secret_hits[:10])
        die(f"密钥扫描命中 {len(secret_hits)} 个文件，已中止（未修改目标仓库）：\n  {detail}")

    log(
        f"      文件 {len(seen)}，合计 {human_size(total_bytes)}；"
        f"跳过 {skipped} 个排除文件；最大 {human_size(max_file[1])}（{max_file[0]}）"
    )
    return {"files": len(seen), "bytes": total_bytes, "skipped": skipped, "max_file": max_file}


def cleanup_target(target: Path) -> None:
    log("[3/6] 清理 game_task 已跟踪内容（保留 .git）")
    proc = run_git(target, "rm", "-r", "--quiet", ".")
    if proc.returncode != 0:
        die(f"git rm 失败：{proc.stderr.strip()}")


def extract_archive(tar_path: Path, target: Path, allowed: set[str]) -> None:
    log("[4/6] 解压归档到 game_task")
    target_resolved = target.resolve()
    count = 0
    with tarfile.open(tar_path, "r:") as tf:
        for member in tf:
            if not member.isfile():
                continue
            name = member.name.rstrip("/")
            if name not in allowed:
                continue
            dest = (target / name).resolve()
            if not dest.is_relative_to(target_resolved):
                die(f"拒绝越界路径：{name}")
            dest.parent.mkdir(parents=True, exist_ok=True)
            src = tf.extractfile(member)
            if src is None:
                die(f"无法解压：{name}")
            with open(dest, "wb") as fh:
                shutil.copyfileobj(src, fh)
            os.chmod(dest, member.mode & 0o777)
            count += 1
    log(f"      已写入 {count} 个文件")


# ---------------------------------------------------------------------------
# README / MANIFEST / .gitignore
# ---------------------------------------------------------------------------

GITIGNORE = """\
# Godot 导入缓存
.godot/
.import/

# Python
__pycache__/
*.py[cod]

# Blender 备份
*.blend1

# 系统文件
.DS_Store

# 运行时会话 / 生成中间产物
.cc-connect/
.tripo/
tripo-out/
*.lock

# 本地密钥 / 环境
.env
.env.*
"""


def read_text(path: Path, limit: int = 0) -> str:
    try:
        data = path.read_text(encoding="utf-8", errors="replace")
    except OSError:
        return ""
    return data[:limit] if limit else data


def project_title(target: Path, name: str) -> str:
    readme = target / name / "README.md"
    text = read_text(readme, limit=8192)
    for line in text.splitlines():
        if line.startswith("# "):
            title = line[2:].strip()
            return title.replace("|", "\\|")
    return "—"


def project_type(name: str) -> str:
    if name.startswith("godot-"):
        return "Godot 4.6 demo"
    if name.startswith("blender-"):
        return "Blender 资产工程"
    if name.startswith("threejs-"):
        return "Three.js 场景"
    if name.startswith("craft-"):
        return "Three.js / Craft 复刻"
    mapping = {
        "agent-probes": "Agent 能力探针",
        "animation-retarget-kit": "动画重定向工具",
        "portable-core": "跨引擎核心层",
        "foliage-forge": "程序化植被工具",
        "action-forge-test": "动作工具实测",
        "web-html-tower-defense": "Web HTML demo",
        "game-tech": "通用游戏技术方案库",
        "docs": "文档",
        "tools": "工具脚本",
    }
    return mapping.get(name, "其他")


def list_task_plans(target: Path) -> list[dict]:
    plans: list[dict] = []
    plan_dir = target / "docs/task-plans"
    if not plan_dir.is_dir():
        return plans
    for path in sorted(plan_dir.glob("*.md")):
        if path.name == "README.md":
            continue
        text = read_text(path)
        ids = re.findall(r"^#{2,3}\s+(T-\d{8}-\d{3})\b", text, re.MULTILINE)
        unique_ids = sorted(set(ids))
        plans.append(
            {
                "file": f"docs/task-plans/{path.name}",
                "count": len(unique_ids),
                "latest": unique_ids[-3:],
            }
        )
    return plans


def write_readme(target: Path, meta: dict, counts: Counter, docs_stats: dict, plans: list[dict]) -> None:
    source_commit = meta["source_commit"]
    short = meta["source_commit_short"]
    sync_time = meta["sync_time"]
    godot_count = sum(1 for name in counts if name.startswith("godot-"))
    blender_count = sum(1 for name in counts if name.startswith("blender-"))
    threejs_count = sum(1 for name in counts if name.startswith("threejs-"))
    craft_count = sum(1 for name in counts if name.startswith("craft-"))
    project_dirs = sorted(
        name
        for name in counts
        if name.startswith(("godot-", "blender-", "threejs-", "craft-"))
        or name in INCLUDE_TOP_EXACT - {"docs", "tools"}
    )

    lines: list[str] = []
    lines.append("# game_task — AI 游戏资产最终归档")
    lines.append("")
    lines.append(
        "> 本仓库是 [`kongshan001/modelfw_demo`](https://github.com/kongshan001/modelfw_demo) "
        "的**唯一最终归档**（代码 / 资产 / 工作流 / 任务文档）。"
    )
    lines.append("")
    lines.append("- **game_task（本仓库）**：最终归档，长期保存；")
    lines.append("- **modelfw_demo**：日常工作区与发布源，游戏代码在此迭代；")
    lines.append("- **modelfw-tasks**：历史任务台账，已废弃并归档，不再更新。")
    lines.append("")
    lines.append("同步为**批次归档**：在 modelfw_demo 收尾时手动执行，不是每个任务自动双推。")
    lines.append("")
    lines.append("## 快照信息")
    lines.append("")
    lines.append("| 项 | 值 |")
    lines.append("| --- | --- |")
    lines.append(f"| 来源仓库 | `kongshan001/modelfw_demo` |")
    lines.append(f"| 来源分支 | `{meta['source_branch']}` |")
    lines.append(f"| 来源 commit | `{source_commit}`（`{short}`） |")
    lines.append(f"| 同步时间 | {sync_time} |")
    lines.append(
        f"| 文件数 | {meta['files']} 个源文件 + 3 个生成文件"
        "（README / MANIFEST / .gitignore） |"
    )
    lines.append(f"| 归档体积 | {human_size(meta['bytes'])}（工作树） |")
    lines.append(f"| 最大文件 | {human_size(meta['max_file_bytes'])}（`{meta['max_file']}`） |")
    lines.append("| 导出方式 | `git archive HEAD -- <白名单路径>` |")
    lines.append("| 同步脚本 | `tools/sync_game_task.py` |")
    lines.append("")
    lines.append("## 效果展示")
    lines.append("")
    shots = [(label, path) for label, path in SHOWCASE_SHOTS if (target / path).is_file()]
    if shots:
        lines.append("| " + " | ".join(label for label, _ in shots) + " |")
        lines.append("| " + " | ".join("---" for _ in shots) + " |")
        lines.append("| " + " | ".join(f"![{label}]({path})" for label, path in shots) + " |")
        lines.append("")
    gif_label, gif_path = SHOWCASE_GIF
    if (target / gif_path).is_file():
        lines.append(f"![{gif_label}]({gif_path})")
        lines.append("")
        lines.append(f"> {gif_label}（GIF，仓库内相对路径；更多项目效果图见各项目 README）。")
        lines.append("")
    lines.append("## 归档内容")
    lines.append("")
    lines.append(f"- **Godot demo**：{godot_count} 个目录，打开 `project.godot` 即可运行；")
    lines.append(f"- **Blender 资产**：{blender_count} 个目录，含 `.blend`、GLB、绑定与渲染脚本；")
    lines.append(f"- **Three.js / Web**：`threejs-*` {threejs_count} 个、`craft-*` {craft_count} 个，以及 `web-html-tower-defense`；")
    lines.append(f"- **工具 / 探针**：`agent-probes`、`animation-retarget-kit`、`portable-core`、`foliage-forge`、`action-forge-test`、`tools`；")
    lines.append(f"- **文档**：`docs/` 共 {docs_stats['docs_files']} 个文件（工作流、任务规划、评审、经验）；")
    lines.append(f"- **Agent 与 Skill**：`.claude/agents` {docs_stats['agents']} 个、`.claude/skills` {docs_stats['skills']} 个；")
    lines.append(f"- **项目总数**：{len(project_dirs)} 个顶层项目目录（完整清单见 [MANIFEST.md](MANIFEST.md)）。")
    lines.append("")
    lines.append("## 快速开始")
    lines.append("")
    lines.append("### Godot demo")
    lines.append("")
    lines.append("每个 `godot-*` 目录都是独立工程，用 Godot 4.6 打开或命令行运行：")
    lines.append("")
    lines.append("```bash")
    lines.append("godot --path godot-legion-td")
    lines.append("```")
    lines.append("")
    lines.append("### Blender 资产")
    lines.append("")
    lines.append("`blender-*` 目录用 Blender 4.x 打开 `.blend`；GLB 导出、骨骼与动画说明见各目录 README。")
    lines.append("")
    lines.append("### Three.js / Web")
    lines.append("")
    lines.append("```bash")
    lines.append("cd web-html-tower-defense && python3 -m http.server 8000")
    lines.append("```")
    lines.append("")
    lines.append("### 工具")
    lines.append("")
    lines.append("`tools/` 下为 Python / JS 脚本；依赖与命令见脚本头部或所属项目 README。")
    lines.append("")
    lines.append("## 工作流与角色")
    lines.append("")
    lines.append("- 任务路由与派发：[`docs/workflows/agent-routing.md`](docs/workflows/agent-routing.md)")
    lines.append("- 任务规划：[`docs/task-plans/`](docs/task-plans/)（索引见 MANIFEST）")
    lines.append("- Agent 提示词：[`docs/task-routing.md`](docs/task-routing.md) 与 [`.claude/agents/`](.claude/agents/)")
    lines.append("- 玩法创新、角色分工、验收与发布规则见 `CLAUDE.md` 与 `.claude/skills/`。")
    lines.append("")
    lines.append("## 同步方式")
    lines.append("")
    lines.append("在 modelfw_demo 仓库根目录执行（只同步已提交的 HEAD）：")
    lines.append("")
    lines.append("```bash")
    lines.append("# 预检：只校验，不修改 game_task")
    lines.append("python3 tools/sync_game_task.py --target ../game_task --dry-run")
    lines.append("")
    lines.append("# 同步 + 提交 + 推送（不 force）")
    lines.append("python3 tools/sync_game_task.py --target ../game_task --commit --push")
    lines.append("```")
    lines.append("")
    lines.append(
        "> 首次大推送建议 `http.postBuffer` ≥ 1 GiB（脚本已设置）；"
        "若网络在 500 MiB 附近断开，可绕过代理重试："
        "`git -c http.proxy= -c https.proxy= push origin main`。"
    )
    lines.append("")
    lines.append("## 排除项")
    lines.append("")
    lines.append("脚本按白名单导出，并显式排除：")
    lines.append("")
    lines.append("```text")
    lines.append("bench_* / bench_results / benchmark* / bench_config.py / bench_thresholds.json / bench_dll_split")
    lines.append("cmodel* / compare.py / demo_batch.py / cpp / pytest.ini / Makefile")
    lines.append("ark-examples / product-scout / .github / .cc-connect / tripo-out / .tripo")
    lines.append(".godot / .import / *.blend1 / __pycache__ / *.lock / .DS_Store")
    lines.append("密钥与凭证文件（.env* / *.pem / *.key / id_rsa* 等）")
    lines.append("```")
    lines.append("")
    lines.append("未跟踪文件、工作区未提交修改、任务 JSON、worker 日志、会话数据和私有模型都不会进入归档。")
    lines.append("")
    lines.append("## 版权与许可")
    lines.append("")
    lines.append(
        "仓库内素材应为原创或 CC0 / MIT 等可再分发许可；引用第三方资产时，"
        "许可见对应项目 README / LICENSE。请勿提交第三方 IP（角色、Logo、UI、素材）或私有凭证。"
    )
    lines.append(
        "Tripo 等生成服务的 API key 只从环境变量或团队密钥读取，不得写入仓库、日志或截图。"
    )
    lines.append("")
    (target / "README.md").write_text("\n".join(lines), encoding="utf-8")


def write_manifest(
    target: Path, meta: dict, counts: Counter, docs_stats: dict, plans: list[dict]
) -> None:
    lines: list[str] = []
    lines.append("# MANIFEST — 归档目录与任务规划索引")
    lines.append("")
    lines.append(f"- 生成时间：{meta['sync_time']}")
    lines.append(
        f"- 来源：`kongshan001/modelfw_demo` @ `{meta['source_commit']}`"
        f"（`{meta['source_branch']}`，短 SHA `{meta['source_commit_short']}`）"
    )
    lines.append(f"- 文件数：{meta['files']}；工作树体积：{human_size(meta['bytes'])}")
    lines.append("- 范围：modelfw_demo HEAD 已跟踪文件的白名单子集；排除清单见 README")
    lines.append("")
    lines.append("## 1. 顶层项目")
    lines.append("")
    lines.append("| 目录 | 类型 | 文件数 | README 标题 |")
    lines.append("| --- | --- | ---: | --- |")
    project_names = sorted(
        name
        for name in counts
        if name.startswith(("godot-", "blender-", "threejs-", "craft-"))
        or name in INCLUDE_TOP_EXACT - {"docs", "tools"}
    )
    for name in project_names:
        lines.append(
            f"| `{name}` | {project_type(name)} | {counts[name]} | {project_title(target, name)} |"
        )
    lines.append("")
    lines.append("## 2. 文档、工作流与工具")
    lines.append("")
    lines.append(
        f"- `docs/`：{docs_stats['docs_files']} 个文件"
        f"（art-review {docs_stats['art_review']}、qa-review {docs_stats['qa_review']}、"
        f"shots {docs_stats['shots']}、experience {docs_stats['experience']}、"
        f"design {docs_stats['design']}）"
    )
    lines.append("- 工作流：[`docs/workflows/agent-routing.md`](docs/workflows/agent-routing.md)")
    lines.append("- 任务路由协议：[`docs/task-routing.md`](docs/task-routing.md)")
    lines.append(f"- `docs/task-plans/`：{len(plans)} 个规划文件（任务索引见第 4 节）")
    lines.append(f"- `tools/`：{counts.get('tools', 0)} 个脚本（含 `tools/sync_game_task.py`）")
    lines.append(
        f"- `game-tech/`：{counts.get('game-tech', 0)} 个文件"
        "（通用技术方案库，见 [`game-tech/INDEX.md`](game-tech/INDEX.md)）"
    )
    lines.append(f"- `CLAUDE.md`：项目工作规则")
    lines.append("")
    lines.append("## 3. Agent 与 Skills")
    lines.append("")
    agents = sorted(p.name for p in (target / ".claude/agents").glob("*.md"))
    skills = sorted(p.name for p in (target / ".claude/skills").iterdir() if p.is_dir())
    lines.append("- Agents：")
    for name in agents:
        lines.append(f"  - `.claude/agents/{name}`")
    lines.append("- Skills：")
    for name in skills:
        lines.append(f"  - `.claude/skills/{name}/SKILL.md`")
    lines.append("")
    lines.append("## 4. 任务规划索引")
    lines.append("")
    lines.append("| 规划文件 | 任务数 | 最近任务 ID |")
    lines.append("| --- | ---: | --- |")
    for plan in plans:
        latest = "、".join(plan["latest"]) if plan["latest"] else "—"
        lines.append(f"| [`{plan['file']}`]({plan['file']}) | {plan['count']} | {latest} |")
    lines.append("")
    lines.append(
        "> 任务规划由 modelfw_demo 的调度器维护；本仓库只归档规划文件本身，"
        "不包含任务 JSON、worker 日志或运行时队列。"
    )
    lines.append("")
    lines.append("## 5. 未归档 / 排除")
    lines.append("")
    lines.append(
        "`bench_*`、`bench_results`、`benchmark*`、`bench_config.py`、`bench_thresholds.json`、"
        "`bench_dll_split`、`cmodel*`、`compare.py`、`demo_batch.py`、`cpp`、`pytest.ini`、"
        "`Makefile`、`ark-examples`、`product-scout`、`.github`、`.cc-connect`、`tripo-out`、"
        "`.tripo`、`.godot`、`*.blend1`、`__pycache__`、`*.lock`、`.DS_Store`、"
        "密钥/凭证文件。"
    )
    lines.append("")
    (target / "MANIFEST.md").write_text("\n".join(lines), encoding="utf-8")


def collect_docs_stats(target: Path, counts: Counter) -> dict:
    docs = target / "docs"

    def count_dir(rel: str) -> int:
        path = target / rel
        if not path.is_dir():
            return 0
        return sum(1 for p in path.rglob("*") if p.is_file())

    return {
        "docs_files": counts.get("docs", 0),
        "art_review": count_dir("docs/art-review"),
        "qa_review": count_dir("docs/qa-review"),
        "shots": count_dir("docs/shots"),
        "experience": count_dir("docs/experience"),
        "design": count_dir("docs/design"),
        "agents": len(list((target / ".claude/agents").glob("*.md"))),
        "skills": sum(1 for p in (target / ".claude/skills").iterdir() if p.is_dir())
        if (target / ".claude/skills").is_dir()
        else 0,
    }


# ---------------------------------------------------------------------------
# 目标检查 / 提交 / 推送
# ---------------------------------------------------------------------------


def check_target(source: Path, target: Path, allow_branch: str | None) -> None:
    if not (target / ".git").exists():
        die(f"目标不是 git 仓库：{target}")
    if target.resolve() == source.resolve():
        die("source 与 target 不能是同一个仓库")
    if target.resolve().is_relative_to(source.resolve()):
        die("target 不能位于 source 仓库内部")
    branch = git_out(target, "rev-parse", "--abbrev-ref", "HEAD")
    if allow_branch and branch != allow_branch:
        die(f"目标当前分支为 {branch}，期望 {allow_branch}")
    dirty = git_out(target, "status", "--porcelain")
    if dirty:
        die(
            "目标仓库有未提交改动，拒绝覆盖。请先检查/恢复：\n"
            f"{dirty[:2000]}\n"
            "提示：git -C <target> reset --hard && git -C <target> clean -fd"
        )
    log(f"      目标 {target} 分支 {branch}，工作区 clean")


def commit_and_maybe_push(target: Path, message: str, push: bool) -> str | None:
    run_git(target, "add", "-A")
    status = git_out(target, "status", "--porcelain")
    if not status:
        log("[6/6] 无内容变化，跳过提交")
        return git_out(target, "rev-parse", "HEAD")
    log(f"[6/6] 提交 {len(status.splitlines())} 个变更")
    proc = run_git(target, "commit", "-m", message)
    if proc.returncode != 0:
        die(f"git commit 失败：{proc.stderr.strip()}")
    commit = git_out(target, "rev-parse", "HEAD")
    log(f"      commit {commit[:12]}")
    if not push:
        log("      未指定 --push，稍后手动推送")
        return commit

    # 首推可能超过 500 MiB；postBuffer 必须大于 pack，否则 git 退回 chunked
    # 传输，部分代理/网络会在 500 MiB 边界断开（实测）。
    run_git(target, "config", "http.postBuffer", "1073741824")
    run_git(target, "config", "http.version", "HTTP/1.1")
    for attempt in range(1, 4):
        log(f"      push origin main（第 {attempt}/3 次，不 force）")
        proc = run_git(target, "push", "origin", "main", check=False, timeout=7200)
        if proc.returncode == 0:
            log("      push 成功")
            return commit
        log(f"      push 失败：{proc.stderr.strip()[:500]}")
        if attempt < 3:
            wait = 15 * attempt
            log(f"      {wait}s 后重试")
            time.sleep(wait)
    die("push 连续失败 3 次；本地 commit 已保留，可手动重试：git -C <target> push origin main")
    return None


# ---------------------------------------------------------------------------
# main
# ---------------------------------------------------------------------------


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--source", default=".", help="modelfw_demo 仓库路径（默认当前目录）")
    parser.add_argument(
        "--target",
        default=str(Path(__file__).resolve().parents[1].parent / "game_task"),
        help="game_task 仓库路径（默认与 modelfw_demo 同级的 game_task）",
    )
    parser.add_argument("--dry-run", action="store_true", help="只构建并校验归档，不修改目标")
    parser.add_argument("--commit", action="store_true", help="同步后 git add/commit")
    parser.add_argument("--push", action="store_true", help="提交后 push origin main（隐含 --commit）")
    parser.add_argument("--allow-branch", default="main", help="目标必须位于该分支（默认 main）")
    args = parser.parse_args()

    source = Path(args.source).resolve()
    target = Path(args.target).resolve()
    if args.push:
        args.commit = True

    if not (source / ".git").exists():
        die(f"source 不是 git 仓库：{source}")
    check_target(source, target, args.allow_branch)

    source_head = git_out(source, "rev-parse", "HEAD")
    source_branch = git_out(source, "rev-parse", "--abbrev-ref", "HEAD")
    source_dirty = git_out(source, "status", "--porcelain")
    if source_dirty:
        log(f"WARN 源工作区有未提交改动（{len(source_dirty.splitlines())} 项），只归档 HEAD")

    files = list_source_files(source)
    allowed_list = [f for f in files if is_allowed(f)]
    allowed = set(allowed_list)
    log(
        f"源 {source} @ {source_head[:12]}（{source_branch}）："
        f"tracked {len(files)} -> 白名单 {len(allowed)}"
    )

    tmp_fd, tmp_name = tempfile.mkstemp(
        prefix="game_task_sync_", suffix=".tar", dir=str(target.parent)
    )
    os.close(tmp_fd)
    tar_path = Path(tmp_name)
    try:
        build_archive(source, allowed_list, tar_path)
        stats = validate_archive(tar_path, allowed)

        if args.dry_run:
            log("dry-run：校验通过，未修改目标仓库")
            print(json.dumps({"source_commit": source_head, "files": stats["files"], "bytes": stats["bytes"]}, ensure_ascii=False))
            return

        cleanup_target(target)
        extract_archive(tar_path, target, allowed)

        (target / ".gitignore").write_text(GITIGNORE, encoding="utf-8")

        rel_files = []
        for root, dirs, names in os.walk(target):
            dirs[:] = [d for d in dirs if d != ".git"]
            for name in names:
                rel_files.append(os.path.relpath(os.path.join(root, name), target))
        counts = Counter(p.split(os.sep)[0] for p in rel_files)
        docs_stats = collect_docs_stats(target, counts)
        plans = list_task_plans(target)

        sync_time = datetime.now().astimezone().isoformat(timespec="seconds")
        meta = {
            "source_commit": source_head,
            "source_commit_short": source_head[:7],
            "source_branch": source_branch,
            "sync_time": sync_time,
            "files": stats["files"],
            "bytes": stats["bytes"],
            "max_file": stats["max_file"][0],
            "max_file_bytes": stats["max_file"][1],
        }
        write_readme(target, meta, counts, docs_stats, plans)
        write_manifest(target, meta, counts, docs_stats, plans)
        log(f"[5/6] 生成 README.md / MANIFEST.md / .gitignore（{len(rel_files)} 个文件）")

        # 隐藏目录 .claude 不在 os.walk 顶层计数中时也能计入；这里仅作自检
        forbidden = []
        for root, dirs, names in os.walk(target):
            dirs[:] = [d for d in dirs if d != ".git"]
            for name in dirs + names:
                if name in {".godot", ".cc-connect", "tripo-out", ".tripo", "__pycache__"}:
                    forbidden.append(os.path.relpath(os.path.join(root, name), target))
                if name.endswith((".blend1", ".lock")):
                    forbidden.append(os.path.relpath(os.path.join(root, name), target))
        if forbidden:
            die("目标仍包含禁止内容：\n  " + "\n  ".join(forbidden[:20]))

        commit = None
        if args.commit:
            message = f"sync: 最终归档 {source_head[:7]}"
            commit = commit_and_maybe_push(target, message, args.push)
        else:
            log("[6/6] 未指定 --commit，保留工作区改动供检查")
            commit = None

        print(
            json.dumps(
                {
                    "game_task": str(target),
                    "source_commit": source_head,
                    "source_branch": source_branch,
                    "sync_time": sync_time,
                    "files": stats["files"],
                    "bytes": stats["bytes"],
                    "max_file": stats["max_file"][0],
                    "max_file_bytes": stats["max_file"][1],
                    "target_commit": commit,
                    "pushed": bool(args.push and commit),
                },
                ensure_ascii=False,
                indent=2,
            )
        )
    finally:
        try:
            tar_path.unlink()
        except OSError:
            pass


if __name__ == "__main__":
    main()
