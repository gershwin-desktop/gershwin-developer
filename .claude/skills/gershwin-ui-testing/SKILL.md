---
name: gershwin-ui-testing
description: Use when driving, testing or debugging a running Gershwin/GNUstep UI - drive_ui, .uitest scripts, isolated Xvfb or nested sessions as a uitestN user, WindowManager/Menu/Workspace builds, icon drag-and-drop, copy/paste, window audits (clipped, untranslated or scaled controls) and flaky UI tests locally or in CI.
---

# Gershwin UI testing

Display scale and multi-monitor specifics: skill `gershwin-display-scaling`.
Whole-system boot tests: skill `gershwin-live-iso-vm`.

## Core rules

- Never test on the logged-in desktop (`:0`). No keys, clicks, pointer moves,
  `defaults write`, or state-changing debugger calls there, not even for a
  quick diagnosis, unless its owner asks. Passive reads (`xwininfo`, `xprop`,
  logs, `drive_ui get_full_tree`) are fine.
- Put `DISPLAY=:<n>` on EVERY command that touches X (`drive_ui`, `xdotool`,
  `xrandr`, `xwininfo`, `import`, test tools, RandR writers). Shells usually
  inherit `DISPLAY=:0`; `unset DISPLAY` at the top of scripts.
- Run session apps (WindowManager, Menu, Workspace) only as your slot's
  `uitestN` user, never as the desktop user, not even on a private Xvfb:
  single-instance replacement and app-name registration are per user, and
  older builds killed every process with the same executable on any display.
  Put this rule into every subagent prompt that tests UI.
- Kill only what you own: by recorded PID, or `pkill -u uitest$N`. Never
  `pkill -x WindowManager`, `pkill Xvfb`, `pkill -x make`, or a bare-name
  pattern. `pkill -f <text>` kills your own shell when its command line
  contains `<text>`. Prove whose a process is before killing or attaching gdb.
- Never `defaults write` as the desktop user. A fake `HOME` does not help:
  GNUstep takes the home from the user database.
- Assert the outcome where the user perceives it (file system, widget
  property, real X cursor), not "a command exited 0" and not a screenshot
  alone. A click whose effect you did not verify did not happen.
- Prove a new check can fail before trusting it.
- Never "fix" a flaky test by widening timeouts or retrying.
- Keep evidence and helper scripts in a durable directory, not `/tmp`. Only
  slot logs, sockets and owner files belong there.

## Choose a rig

| Need | Rig |
|---|---|
| One app, widgets and input | private Xvfb (references/private-xvfb.md) |
| Window manager, menu bar, Dock, workarea, `.uitest` | isolated uitest slot (references/isolated-session.md) |
| Someone wants to watch it | nested session (references/nested-session.md) |
| Performance or glamor behavior | real Xorg only; Xvfb and Xephyr draw on the CPU |
| Several monitors, per-output DPI | skill `gershwin-display-scaling` |

## Workflow

1. Claim a free slot (all checks, atomic owner file).
2. Start the session; wait until Menu is really up.
3. Swap in the build under test; prove via `/proc/<pid>/maps` and
   `/proc/<pid>/exe` which files are loaded.
4. Inspect (`drive_ui get_full_tree`), act (real X11 input), verify by reading
   state back.
5. Tear down your slot and prove it (no processes, no server, nothing in
   `/Local`). Say in the report what the rig could not verify.

## Task -> reference

| Task | File |
|---|---|
| Slots, test users, start/stop a session, parallel agents | [references/isolated-session.md](references/isolated-session.md) |
| Session behaves oddly, false failures | [references/session-pitfalls.md](references/session-pitfalls.md) |
| Uninstalled builds, which binary runs, installing safely | [references/builds-under-test.md](references/builds-under-test.md) |
| Stacking, stale windows, compositor counts, CPU A/B, visual bugs | [references/wm-probes.md](references/wm-probes.md) |
| Nested desktop in a window, window does not appear | [references/nested-session.md](references/nested-session.md) |
| One app on a bare Xvfb, probe windows | [references/private-xvfb.md](references/private-xvfb.md) |
| `drive_ui` commands, snapshot format, setup | [references/driveui-cli.md](references/driveui-cli.md) |
| Clicks or keys that miss, menus, popups, panels | [references/driveui-pitfalls.md](references/driveui-pitfalls.md) |
| `.uitest` scripts and the harness | [references/uitest-scripts.md](references/uitest-scripts.md) |
| Icon drag-and-drop, rubber band | [references/drag-testing.md](references/drag-testing.md) |
| Intermittent failure, "app died" | [references/flake-triage.md](references/flake-triage.md) |
| Suite fails in CI | [references/ci-flakes.md](references/ci-flakes.md) |
| Audit how windows look (language, scale, fonts) | [references/ui-audit.md](references/ui-audit.md) |
| Copy/paste between apps and its tests | [references/pasteboard.md](references/pasteboard.md) |
| Window geometry and icon position persistence | [references/persistence.md](references/persistence.md) |

Script: [scripts/objc-oneshot-read.gdb](scripts/objc-oneshot-read.gdb) reads
app state (selection, pasteboard) through `objc_msgSend` in a one-shot gdb.
