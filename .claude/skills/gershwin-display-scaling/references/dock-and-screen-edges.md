# Apps ignoring the scale, and dead edge rows

## A component that stays small at every factor

Point constants passed to `initWithContentRect:` or compared with
`[[NSScreen mainScreen] frame]` are pixels, so such a window (Dock-style apps)
keeps 1.0 size while the menu bar grows. First check
`grep -rn GSScaleFactor <app>`. Filer's `Filer/GWDockWindowController.m`
`_dockScaleFactor()` is the reference idiom.

Fix:
- one `+scaleFactor` and a pure `windowFrame(..., screenFrame, scale)` that
  multiplies BEFORE clamping to the screen;
- scale cell, gap and padding in the same units, because view frame equals
  window frame;
- raw X host windows and drag code use the view's cell size, not literals;
- icon glyph sizes derive from the cell (`base * cell / 64`), no literal point
  sizes;
- window decorations scale separately.

Verify with xwininfo against Menu's bar height (22/28/44 px at 1.0/1.25/2.0):
`DISPLAY=:$N xwininfo -root -tree | grep -iE "Dock|Menu"`. Compare glyph widths
on identical crops with ImageMagick fuzz trim (`-fuzz 6-10%`); at 1.0 the crop
should be byte identical (`compare -metric AE`).

## One dead pixel row or column at the edges

Symptom at fractional scales: throwing the pointer at the top edge and clicking
opens no menu; the bottom row misses the Dock. Invisible at 1.0; not a WM bug.
Two libs causes (check whether your versions still have them):

1. libs-gui `-[NSView hitTest:]`, scaled/rotated branch, uses
   `NSPointInRect(p, _bounds)`, which rejects `y == maxY`: the top pixel row
   of every window is dead. The unscaled branch uses `mouse:inRect:`; the fix
   is `[self mouse: p inRect: _bounds]`.
2. libs-back truncates origin and size of a fractional frame separately
   (`XGServerWindow.m` window creation, placement, size hints): the Dock ends a
   row short, Menu and Desktop are a column narrower than the screen. Fix:
   round BOTH edges and derive the size.

## Pointer probe

Slot at the target resolution and scale, full session:

```sh
DISPLAY=:$N python3 scripts/edge-windows.py 1080 | sort -n   # rows 0,1,H-2,H-1
DISPLAY=:$N xwininfo -root -tree | grep -i inputonly         # rule out overlays
DISPLAY=:$N sh scripts/edge-click-probe.sh 215 0 215 1
sh scripts/count-mousedown.sh $N Filer _i_GWDockView__mouseDown_ 790 1079 1078
```

Always probe the edge row AND the next one (the control). The window under the
pointer is a geometry question (libs-back); a `mouseDown:` count of zero in
the right window is hit testing (libs-gui).

A/B without installing: `scripts/ab-session.sh <N> [libgnustep-gui.so]
[backend]`, which prints what each app really mapped. Changes to upstream libs
are kept as patches under `Library/Patches/<repo>/`.
