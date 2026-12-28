---
name: gershwin-windowmanager
description: Use when changing or debugging gershwin-windowmanager or windows it manages - sheets, drawers, popovers, non-rectangular outlines, shaped drag images, custom chrome, pop-ups, palettes, the flip-side terminal, state that sticks to the wrong window after others close, or a menu or panel that stops appearing. Triggers include WM_WINDOW_ROLE, _WM_SHAPE_PATH, window-id reuse, BadWindow on MapWindow.
---

# Gershwin WindowManager and window behavior

`gershwin-windowmanager` is a reparenting X11 window manager in Objective-C and
XCB (ARC: no retain/release). Read its `AGENTS.md` (build, tests, cross-repo
contracts) and `ARCHITECTURE.md` first; protocols have their own documents
(`SHAPES.md`, `SHEETS.md`, `DRAWERS.md`, `POPOVERS.md`, `ANIMATIONS.md`).
Compositor effects and flicker are in the gershwin-compositor skill.

## Core rules

- Keep every cross-repo contract in step: change WM, client and document together.
- Mark windows with standard ICCCM/EWMH properties (`WM_WINDOW_ROLE`,
  `WM_TRANSIENT_FOR`) or generic names (`_WM_SHAPE_PATH`). Do not add a
  vendor-prefixed private property where a standard one can carry the meaning.
  Set markers before the window is mapped: the WM reads them at map request.
- Any WM state keyed by `xcb_window_t` must be dropped on DestroyNotify: X
  reuses ids.
- Never destroy (or unmap behind AppKit's back) an X window you did not create.
- A window manager cannot be assumed to constrain, focus or place pop-up and
  borderless windows: the application does it.
- Test in an isolated X slot with the build-tree binary, never on a desktop
  someone is using (see gershwin-ui-testing). A new WindowManager always takes
  over the display; `--replace` is accepted and changes nothing.
- Put geometry and state logic in Foundation-only classes and test them headless
  (`gnustep-tests test-<name>`, see gnustep-testing).

## Workflow

1. Find the protocol document and the existing class for the window kind.
2. Write the headless test (pure geometry, plan or registry class) and see it fail.
3. Implement; build warning-free (`cd WindowManager && make`).
4. Verify live in a slot; compare against the unfixed build.
5. Install to the SYSTEM domain only
   (`sudo make install GNUSTEP_INSTALLATION_DOMAIN=SYSTEM`), then restart the WM.

## References

| Task | File |
|---|---|
| Popover, drawer, sheet or other panel that belongs to a window | [references/attached-windows.md](references/attached-windows.md) |
| Flip Window: terminal on the back of a window | [references/flip-side.md](references/flip-side.md) |
| Curved, rounded or cut-corner windows (`_WM_SHAPE_PATH`) | [references/window-outlines.md](references/window-outlines.md) |
| Custom drag image, floating icon, fly-to-target animation | [references/shaped-drag-windows.md](references/shaped-drag-windows.md) |
| Borderless window with own title bar; work area; geometry | [references/custom-chrome.md](references/custom-chrome.md) |
| Transient pop-up, list pop-up, palette first click | [references/popups-and-panels.md](references/popups-and-panels.md) |
| State sticking to the wrong window (id reuse) | [references/window-id-reuse.md](references/window-id-reuse.md) |
| Menu or window that never appears again | [references/dead-x-window.md](references/dead-x-window.md) |

Scripts: [scripts/typedwin.c](scripts/typedwin.c) (one window of a given EWMH
type), [scripts/repro-shadow-id-reuse.sh](scripts/repro-shadow-id-reuse.sh)
(A/B probe for state surviving id reuse).
