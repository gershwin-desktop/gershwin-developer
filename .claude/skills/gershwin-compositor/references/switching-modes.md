# Overview, Alt-Tab flow and deck

`URSOverviewController` (F9), `URSWindowFlowController` (Alt-Tab) and Show
Desktop are presentations; see [window-effects.md](window-effects.md). Copy a
presentation, not the effect path, for any new "many windows elsewhere" mode.
Settings are documented in `WindowManager/README.md`.

## Flow and deck switcher

- `URSWindowSwitcherStyle` (domain `WindowManager`): `flow` (default, a row in
  depth), `deck` (endless carousel, windows behind one another), `list` (icon
  strip, also used without compositing or with fewer than two windows). A tap
  under 100 ms stays a plain switch.
- Geometry: `URSFlowLayout` (`slotForWindowSize:atIndex:position:inArea:`,
  paint order, index stepping) and its subclass `URSDeckLayout`, so one
  controller shows either. The flow mirrors the ItemFlow formulas instead of
  linking ItemFlow: ItemFlow is OpenGL/AppKit and the WM must stay Foundation
  plus XRender (transition zone within one item of center, even spacing beyond,
  depth scale `3.8 / (3.8 + 2.5 d)`, turn drawn as a cos 60 narrowing, mirrored
  row). Test: `test-flowswitch`, `test-deck`.
- Motion through `URSPresentationTransition`; `-jumpTo:` sets a value without
  calling the target, for restarts.
- Reuses `URSOverviewTitleLabel`, dims the backdrop, fades Dock, menu and
  palettes; find dock windows with
  `+[URSScreenWindow dockWindowsOfConnection:]`.

## Keep floating windows out

Apps can make floating notes borderless at `NSFloatingWindowLevel` without
`NSUtilityWindowMask`, which a utility-panel style check misses.

- Classify by what the client DECLARES: word 2 of `_GNUSTEP_WM_ATTR`
  (window_level) >= 2, via `-[EWMHService clientDeclaresFloatingOrAboveLevel:]`
  and `+[URSScreenWindow floatingWindowsOfConnection:]`.
- `URSWindowListFilter` takes `isFloatingWindow:`; the floating set is disjoint
  from the palette set.
- `URSOverviewUtilityWindows` = `hide` (default: transparent only while the
  overview lasts, no unmap, exact restore) or `keep` (visible, not tiled).
- Prove with `scripts/floating-note-fixture.c`: `xwininfo` of all frames is
  identical before and after Escape.

```sh
cc -O1 -o floating-note-fixture scripts/floating-note-fixture.c -lX11
DISPLAY=:<display> ./floating-note-fixture Note 100 100 200 150
```

## Self-decorated windows

A frameless window is listed only when it asks for it (see `URSDocumentWindow.h`
and `AGENTS.md`); it cannot be minimized.
