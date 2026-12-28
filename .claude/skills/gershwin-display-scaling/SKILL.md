---
name: gershwin-display-scaling
description: Use when a Gershwin/GNUstep bug appears only at GSScaleFactor other than 1.0 (wrong sizes, clipping, seams, streaks, jitter, dead screen edges, blurry text) or when working on or testing multiple monitors, per-monitor DPI and scale, RandR transforms, mirroring or cursor size.
---

# Display scaling and monitors

Test slots and driving: skill `gershwin-ui-testing`.

## Core rules

- Read the scale first (`defaults read NSGlobalDomain GSScaleFactor`) and
  repeat every fix's verification at it, and once at 1.0 / all monitors equal
  (nothing may differ there).
- Window frames, screen frames, event locations and backing stores are DEVICE
  PIXELS. View bounds and layout constants are POINTS. Only libs-gui scales
  (the decoration view's bounds are `frame / factor`).
- Use the factor of the WINDOW (`[window userSpaceScaleFactor]`), never
  `[[NSScreen mainScreen] userSpaceScaleFactor]` or the `GSScaleFactor`
  default, in code that runs per window.
- Size windows from point layouts with `setContentSize:`, not `setFrame:`.
- Convert `[event locationInWindow]` with `convertPoint:fromView:nil` before
  doing arithmetic with view sizes.
- Measure (xwininfo, pixel counts, frame diffs), do not eyeball. Extract
  geometry into pure functions taking scale and screen frame, and unit test
  them at 1.0, 1.25, 2.0 headless.
- Every X command names its display (`DISPLAY=:N`). Never change scale, DPI or
  outputs on the live desktop or another slot.

## Workflow

1. Reproduce in a slot at the user's scale and resolution (restart the whole
   session after changing scale).
2. Decide the layer: units in the app, redraw rounding, libs-gui, libs-back,
   WM.
3. Add a failing test, fix, verify at 1.0, 1.1, 1.25, 1.5, 2.0 as relevant.
4. For several monitors use the dummy Xorg; only RandR transforms need the VM.

## Task -> reference

| Task | File |
|---|---|
| Units, window sizing, saved frames, setting the test scale | [references/units-and-sizing.md](references/units-and-sizing.md) |
| Seams, streaks, jitter, layout loops, hairlines, small screens | [references/redraw-and-layout.md](references/redraw-and-layout.md) |
| Dock-like apps ignoring the scale, dead screen edge rows | [references/dock-and-screen-edges.md](references/dock-and-screen-edges.md) |
| Per-monitor model: libs, displayconfig, WM, Eau, cursor | [references/per-monitor-model.md](references/per-monitor-model.md) |
| Per-monitor bugs by symptom, verification | [references/per-monitor-pitfalls.md](references/per-monitor-pitfalls.md) |
| Several monitors without hardware (dummy Xorg) | [references/dummy-xorg.md](references/dummy-xorg.md) |
| RandR transforms, modesetting (QEMU) | [references/vm-randr.md](references/vm-randr.md) |

## Scripts

Screen edge probes:
- [scripts/edge-windows.py](scripts/edge-windows.py) windows covering the edge rows
- [scripts/edge-click-probe.sh](scripts/edge-click-probe.sh) window under pointer and menu opening
- [scripts/count-mousedown.sh](scripts/count-mousedown.sh) `-mouseDown:` count per click
- [scripts/ab-session.sh](scripts/ab-session.sh) whole-session A/B of patched libs

Dummy Xorg:
- [scripts/setdpi.c](scripts/setdpi.c) per-output DPI
- [scripts/mmshim.c](scripts/mmshim.c) fake millimeter sizes
- [scripts/xorg-dummy-2outputs-mm.conf](scripts/xorg-dummy-2outputs-mm.conf)
- [scripts/guard.sh](scripts/guard.sh) X server memory guard
- [scripts/xres.c](scripts/xres.c) pixmap bytes per X client
- [scripts/cfgmon.c](scripts/cfgmon.c) ConfigureNotify and frame extents log
- [scripts/cursorprobe.c](scripts/cursorprobe.c) the cursor really shown
- [scripts/squarewin.m](scripts/squarewin.m), [scripts/measure.py](scripts/measure.py) pixels per point
- [scripts/seams.py](scripts/seams.py) hairlines in blank areas

VM with two real modesetting heads:
- [scripts/build-initrd.sh](scripts/build-initrd.sh), [scripts/initrd-init](scripts/initrd-init)
- [scripts/guest.sh](scripts/guest.sh), [scripts/xorg-ms.conf](scripts/xorg-ms.conf)
- [scripts/run.sh](scripts/run.sh), [scripts/rfb_setsize.py](scripts/rfb_setsize.py), [scripts/shotd.py](scripts/shotd.py)
- [scripts/test-sample.sh](scripts/test-sample.sh)
