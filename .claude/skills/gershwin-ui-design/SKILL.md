---
name: gershwin-ui-design
description: Use when laying out or reviewing a GNUstep/Gershwin window, dialog, pref pane, tab form, palette or drawer, checking AppearanceMetrics spacing, replacing a gorm/nib with code, fixing layouts that clip, overlap or break on resize, AppKit widget traps, or where windows and palettes open.
---

# Gershwin UI design

Gershwin GUIs are laid out in code. Numbers come from `AppearanceMetrics.h`
(gershwin-eau-theme).

## Core rules

1. Use the metric constants: margins 15 top, 24 sides, 20 bottom; buttons 20
   high, 100 wide minimum; fields 22; spacing 8/12/16/20/24; no horizontal
   lines; default button lower right.
2. Views are y-up. Lay out top-down from the real container height and anchor
   form rows to the top (`NSViewMinYMargin`).
3. Relayout on every size change from one method; never lay out once.
4. Tab item views get `[tabView contentRect]`, origin included.
5. Everything is visible at the default size; no negative `y`.
6. Group boxes only around two or more related items.
7. Verify with DriveUI at two window sizes, not by eye.

## Workflow

1. Sketch rows and add up the height against the available area.
2. Build controls, position them in one relayout method (code-built-ui).
3. Build without warnings, install to the SYSTEM domain (nothing in /Local).
4. Dump the widget tree and check margins, overlaps, anchoring (verification).
5. If the code is right but the screen is not, check the window manager limits
   (resizing-and-containers).

## Task -> reference

| Task | File |
|---|---|
| Constants, spacing rules, small vs normal, checklist | [references/appearance-metrics.md](references/appearance-metrics.md) |
| Alignment, sizing priorities, audit, reconstructing from screenshots | [references/layout-geometry.md](references/layout-geometry.md) |
| Coordinates, resize masks, tabs, table selection, WM limits | [references/resizing-and-containers.md](references/resizing-and-containers.md) |
| Pref pane group boxes, add/remove lists | [references/prefpane-layout.md](references/prefpane-layout.md) |
| Pane height budget, tabs in boxes, disabled editors, icon rows | [references/prefpane-budget-and-tables.md](references/prefpane-budget-and-tables.md) |
| DriveUI checks, false layout bugs | [references/verification.md](references/verification.md) |
| Gorm/nib to code, relayout subclass, builders | [references/code-built-ui.md](references/code-built-ui.md) |
| Search fields, live filtering, dead buttons, drag reorder, wheel | [references/widgets-and-traps.md](references/widgets-and-traps.md) |
| New app, rename, cleanup, build/install loop | [references/app-lifecycle.md](references/app-lifecycle.md) |
| First-launch window and palette places | [references/window-placement.md](references/window-placement.md) |
| NSDrawer content clipped or growing | [references/drawers.md](references/drawers.md) |
