# Default window layout and palettes that do not jump

For Renaissance document windows with palettes (Page, Bezier). The rules are in
`Page/spec/features/objects.md` (WL-1..WL-10); the geometry is
`Shared/Palette` `RENWindowLayout` (Foundation-only, headless test
`Shared/Palette/Tests/t_RENWindowLayout.m` on several screen sizes and scale
factors), applied by `RENWindowArranger`.

## Rules
- First document window: left edge of the work area (screen minus menu bar, Dock, reserved strips as the WM reports it), full work-area height, 80% of its width. Later windows cascade one title bar height right/down.
- Tools palette flush at the left under the title bar, inside the window. Other docked palettes in columns along the window's right inner edge, never past the vertical center line, never reaching the Tools palette; a wide strip palette (Page Control) along the bottom.
- Palettes are free utility panels: opening/switching documents never moves them.
- Place a palette BEFORE it is shown; first visible position = final within 1 px.
- Remember a place only when the user moved it (launch with no moves remembers nothing); a remembered frame is used only if wholly inside the work area.
- Window > Reset Window Layout forgets all places and re-applies the defaults.
- Frames are screen pixels; margins and cascade step are points x scale factor, rounded (see gershwin-display-scaling).

## Why palettes jump

The window manager frames a window after map, so the first mapped position is a
guess and then moves. Both sides are needed; the jump only disappears when both
are installed:

- WindowManager: report the title bar height (frame offsets) before the window
  is mapped.
- libs-back: ask the WM for the frame offsets of a style before the first map
  (`_NET_REQUEST_FRAME_EXTENTS`, via an unmapped probe window), so the first
  window of that style is not mapped at a guessed place, and keep the offsets
  table wide enough for utility-panel style masks (32 buckets). Local patches
  live in `/Developer/Library/Patches/libs-back/`
  (`utility-panel-offset-bucket.patch`); check whether the pinned libs-back
  already contains the offset request before looking for a second patch.

## Verify

Run `tools/ren-nojump` under a window manager in an isolated session (see
gershwin-ui-testing). A bare Xvfb cannot show the jump.
