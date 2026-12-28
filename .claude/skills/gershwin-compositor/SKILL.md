---
name: gershwin-compositor
description: Use when adding or debugging visual effects in the gershwin-windowmanager compositor (hop, overview, Alt-Tab switcher, sheet slide, wobbly windows, flip), or when windows flicker, flash, blink, lose or darken shadows, or move on a WM restart. Also for judging whether a compositor or application animation is smooth, eased and reaches its frame rate, using recordings, pixel diffs, X event logs or perf uprobes.
---

# Gershwin compositor

The compositor is `URSCompositingManager` in gershwin-windowmanager (on by
default, off with `-dc`). Windows never move for an effect: it only changes
where and how the compositor paints a window's picture, so clients see nothing,
content stays live and nothing has to be restored. Features built this way do
nothing without compositing and must not grab keys then.

## Core rules

- Keep timing, shape and layout math in Foundation-only classes, tested headless;
  none in the compositor.
- A window that `paintWindow:` skips must not count as repainted.
- Judge performance only on real Xorg: Xvfb renders everything on the CPU and
  hides GPU fallbacks. Judge correctness in an isolated slot.
- Never record, restart or inject input on a desktop in use without being asked.
  Passive measurement (perf, screenshots) is different from `xdotool`.
- Prove flicker and motion from frames or counters, not from watching.

## Workflow

1. Reproduce in a slot with fixture windows (gershwin-ui-testing); record.
2. For an effect: pick the hook, write the pure class and its test, then wire it.
3. Verify with per-frame numbers; compare against the unfixed or disabled build.
4. Run all suites: `sh scripts/run-wm-suites.sh <checkout>`.
5. Add every new source to `WindowManager/GNUmakefile` and to the object list in
   `test-repairflush/GNUmakefile.preamble` (not auto-discovered; diff the lists).

## References

| Task | File |
|---|---|
| Choose a hook; effects, presentations, controllers, labels | [references/window-effects.md](references/window-effects.md) |
| Overview, Alt-Tab flow and deck, floating windows | [references/switching-modes.md](references/switching-modes.md) |
| Sheet slide, parent focus, keeping content after unmap | [references/sheets.md](references/sheets.md) |
| Wobbly mesh, perspective flip, XRender and pixman limits | [references/mesh-and-perspective.md](references/mesh-and-perspective.md) |
| Record and analyze a flicker | [references/flicker-capture.md](references/flicker-capture.md) |
| Known flicker, shadow and titlebar bug classes | [references/flicker-bug-classes.md](references/flicker-bug-classes.md) |
| Measure an animation from recorded frames | [references/animation-measurement.md](references/animation-measurement.md) |
| Frame cadence of a running app on real hardware | [references/cadence-probing.md](references/cadence-probing.md) |

## Scripts

- [scripts/pixprobe.c](scripts/pixprobe.c): a window's composite pixmap over time.
- [scripts/xmon.c](scripts/xmon.c): timestamped root-window event log.
- [scripts/frame-band-track.py](scripts/frame-band-track.py): per-frame motion of a marker (needs Pillow).
- [scripts/floating-note-fixture.c](scripts/floating-note-fixture.c): a floating-level window without the utility style.
- [scripts/pixman-probe.c](scripts/pixman-probe.c): pixman projective sampling bug.
- [scripts/run-wm-suites.sh](scripts/run-wm-suites.sh): every WM test suite on private displays.
