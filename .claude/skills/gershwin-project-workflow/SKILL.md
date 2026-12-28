---
name: gershwin-project-workflow
description: Use when maintaining the Gershwin project - adding an app to the Build.app catalog or debugging a refused catalog build, bumping or analyzing the pinned upstream libraries and Library/Patches, writing the monthly wiki changelog, running a release round (dev to main, rc and dev builds), or running Gershwin work in a Claude Code cloud session.
---

# Gershwin project workflow

## Core rules

- Work on `dev` (create it if needed); never commit to `main`/`master` directly.
  Only the release round moves them, after an explicit go-ahead.
- Commit or push only when the user asks. Never skip, disable or mask a test.
- Never `git reset` or `git clean` the checkouts in `Library/Sources` to "see the
  pin": applied patches live there as uncommitted changes. Analyze in scratch
  clones.
- Install rebuilt pieces to the SYSTEM domain, never LOCAL.
- Commit messages: the title states what was achieved (ideally under 50
  characters), blank line, one paragraph per topic. Plain ASCII, no tool
  attribution lines.

## Tasks

| Task | Reference |
|------|-----------|
| Make an app installable with Build.app, run a catalog build, understand a preflight refusal | [references/build-catalog.md](references/build-catalog.md) |
| Bump or analyze upstream pins and patches (`scripts/pin_scan.py`) | [references/bumping-pins.md](references/bumping-pins.md) |
| Write or update a "Changelog YYYY-MM" wiki page | [references/changelog.md](references/changelog.md) |
| Release round across the gershwin-desktop org | [references/release-round.md](references/release-round.md) |
| Work in a Claude Code cloud session | [references/cloud-sessions.md](references/cloud-sessions.md) |

Script: [scripts/pin_scan.py](scripts/pin_scan.py) `OUTDIR [repo ...]`, a
read-only scan of every pinned repository and patch.

For CI logs, Windows CI and cross builds see the gershwin-ci skill.
