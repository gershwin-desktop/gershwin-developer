---
name: gershwin-ci
description: Use when reading GitHub Actions logs, a Gershwin CI job is red or flaky, the Windows job fails or an app reports "unable to contact GDNC server", a Gershwin app crashes on Windows, setting up Linux and BSD CI for a GNUstep app (including VST3), caching the core libraries, or building aarch64 FreeBSD/NextBSD on amd64 runners.
---

# Gershwin CI

## Core rules

- Fix a failure at its cause. Never skip, disable or mask a test.
- Decide flake vs regression from evidence: the same SHA green in another run, or
  the same failure on a rerun.
- Never push to `main` for CI experiments; push only with the user's OK.
- Wait with `gh run watch <id> --exit-status` or an `until` loop on
  `gh run view <id> --json status` in the background, not chained `sleep`. A
  wrong run id (previous commit) looks like a finished run: print the head SHA.

## Workflow

1. `gh run list --repo <owner>/<repo> --branch <branch>`: last green and first
   red run.
2. Read the failed job's log; compare with the green run (core system id,
   toolchain versions, dependency tips).
3. Reproduce or probe, fix, watch the run until green.

| Task | Reference |
|------|-----------|
| `gh` commands, artifacts, flakes, dependency races, hanging log download | [references/gh-logs.md](references/gh-logs.md) |
| Windows CI failure, core system id, toolchain regression, GDNC | [references/windows-ci.md](references/windows-ci.md) |
| Crash or hang of a GNUstep app on a Windows machine, deploying a CI build | [references/windows-crash.md](references/windows-crash.md) |
| CI for a GNUstep app on Debian, Arch, FreeBSD, OpenBSD; VST3 SDK; caching | [references/linux-bsd-app-ci.md](references/linux-bsd-app-ci.md) |
| aarch64 FreeBSD/NextBSD builds on amd64 runners | [references/freebsd-arm64.md](references/freebsd-arm64.md) |
