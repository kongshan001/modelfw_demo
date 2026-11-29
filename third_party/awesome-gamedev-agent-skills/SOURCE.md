# Source / provenance

- Upstream: https://github.com/gamedev-skills/awesome-gamedev-agent-skills
- Pinned commit: `c6ca6c41c839b68319ffc08430b99ab768debc32`
- Commit date: 2026-11-12 (upstream `main`, no release tags at pin time)
- Vendored: 2026-11-29
- License: Apache License 2.0 (see `LICENSE`); attribution notice in `NOTICE`
- Upstream baseline: Godot 4.7.2, three.js r187 (see `docs/VERSION-SUPPORT.md`)

## What was copied

`LICENSE`, `NOTICE`, `README.md`, `router/`, `skills/` (all 79 skills), four docs
(`VERSION-SUPPORT.md`, `COMPATIBILITY.md`, `INSTALLATION.md`, `SKILL-FORMAT.md`), and the
two eval summary files (`evals/RESULTS.md`, `evals/README.md`).

## What was intentionally excluded

- `.git/` history
- `docs/assets/` (2.1 MB of site/banner images)
- top-level `scripts/` (site generator/eval runner) and `tests/` (upstream repo tests)
- `templates/`, `.github/`, `CHANGELOG.md`, `CONTRIBUTING.md`, `evals/triggers.json` (108 KB prompt corpus)

## Audit note

The vendored text was reviewed for install/host-mutating instructions. No skill in the
**project-activated subset** forces a network call, secret collection, `sudo`, or a third-party
installer. `create-game-assets` mentions an optional `pip install -r scripts/requirements.txt`
for its raster QA helpers; this project does **not** run it. Upstream skills for other engines
(Unity/Unreal/Roblox/Ebitengine) and publishing workflows contain vendor-specific CLI/CI
instructions; they stay vendor-only and are not activated.

## Local modifications

The upstream tree is otherwise unmodified. Project activation copies live in
`.claude/skills/` and add an attribution comment after the frontmatter; the `router` skill was
renamed `gamedev-router` and gained a project activation/version section. See
`.claude/skills/NOTICE` and `docs/workflows/game-dev-skill-router.md`.
