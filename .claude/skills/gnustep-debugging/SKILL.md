---
name: gnustep-debugging
description: Use when a GNUstep/Gershwin app or test hangs, deadlocks, ignores input, stops getting notifications, crashes in recursion (stack overflow, swizzles, layout loops), drifts or blurs while scrolling, or draws controls cut off by a sibling view. Also for tracing events and object state live with gdb.
---

# Debugging GNUstep and Gershwin apps

## Core rules

- Gather evidence before theorizing: all-thread backtrace, socket queues, pixels. A guess is not a cause.
- Reproduce in an isolated test session (see gershwin-ui-testing). Never inject input into the user's live desktop.
- On a live desktop only read: name-only `dprintf`, register reads, one-shot attach and detach. No inferior calls inside breakpoint `commands` (a failed call leaves the app stopped), no struct-returning calls.
- Never wrap a gdb attached to a live app in `timeout` without `handle SIGINT stop print nopass` in the script: the signal reaches the app and kills it.
- After detaching: `TracerPid` in `/proc/<pid>/status` is 0 and `ps -o stat=` is not `T`.
- Only kill PIDs you identified, never by name pattern. `pkill -f "<pattern>"` also matches your own shell.
- Back a fix with an A/B run (old binary or library fails, new one passes) and prove which library loaded: `grep <lib> /proc/<pid>/maps`.
- Do not trust a backtrace frame that makes no sense in its caller: optimized code without frame pointers can make gdb show the nearest preceding symbol. Sample an unrelated idle app; if it shows the same frame, it is bogus.
- gdb names a frame after the class whose method holds the IMP, not the receiver. Read `self` (`$rdi` on x86-64 at entry) first.

## Workflow

1. Identify the process(es) read-only (`pgrep`, DriveUI tree, `xdotool getwindowpid`).
2. `sudo gdb -p <pid> -batch -ex 'thread apply all bt 40'` for every participant (app, Menu, Workspace, WindowManager, gdnc, gpbs as relevant).
3. Pick the reference by symptom.
4. Fix the cause, write a test that fails without the fix (gnustep-testing), verify in the isolated session.

## Task -> reference

| Task / symptom | Reference |
|---|---|
| App hangs, never quits, DO call times out, DriveUI socket stalled, gpbs wedged, X connection broken | [references/do-deadlocks.md](references/do-deadlocks.md) |
| Duplicate objects, lost first click, events reordered, stuck `accept()`, frozen redraw in modal dialog | [references/reentrancy-nested-runloops.md](references/reentrancy-nested-runloops.md) |
| Proving a libs-base/theme fix without installing; reading CI hangs; menu clicks ignored | [references/hang-verification.md](references/hang-verification.md) |
| Hide/Show All or Dock launch dots stop working everywhere, gdnc stalls or crashes | [references/notification-stalls.md](references/notification-stalls.md) |
| Test tool never finishes | [references/hung-tests.md](references/hung-tests.md) |
| Input lost or window unresponsive: trace events with gdb | [references/event-tracing.md](references/event-tracing.md) |
| Read registers and object state, force calls, find where a menu click goes, blur, animation smoothness | [references/gdb-state-and-rendering.md](references/gdb-state-and-rendering.md) |
| Selection vanishes, wrong cursor, click does not raise, dialog under panel | [references/state-changes.md](references/state-changes.md) |
| Stack overflow or CPU pin in layout, rows drift, scrollers flicker (fractional scale) | [references/layout-loops.md](references/layout-loops.md) |
| Swizzle recursion, swizzle affects every window, swizzle "does nothing" | [references/swizzle-audit.md](references/swizzle-audit.md) |
| Control vanishes or is half drawn over another view | [references/sibling-overlap.md](references/sibling-overlap.md) |

## Scripts

- [scripts/gdncq.sh](scripts/gdncq.sh) `<user>`: gdnc's non-empty socket queues and foreign peer holders (sudo).
- [scripts/poster.m](scripts/poster.m): flood gdnc with 4 KB posts (test user only).
- [scripts/gdnc-crash-bt.gdb](scripts/gdnc-crash-bt.gdb): attach to a test user's gdnc, backtrace at death.
- [scripts/swizzle-audit.sh](scripts/swizzle-audit.sh) `<pid> <list>`: classify swizzle targets as own, inherited or absent.
- [scripts/who-calls.gdb](scripts/who-calls.gdb): backtrace every call of one method.
- [scripts/read-string-method.gdb](scripts/read-string-method.gdb): one-shot read of an NSString-returning method.
- [scripts/utility-siblings-probe.c](scripts/utility-siblings-probe.c), [scripts/modal-under-utility-probe.c](scripts/modal-under-utility-probe.c): xcb probes for window manager re-stacking bugs.
