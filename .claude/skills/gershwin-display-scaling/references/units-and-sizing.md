# Units and window sizing

`-[NSScreen userSpaceScaleFactor]` follows `GSScaleFactor` (stored as a real,
e.g. 1.1) unless monitors are mixed (per-monitor-model.md).

## Which unit

- Window base coordinates are device pixels:
  `[view convertRect:r toView:nil]` multiplies by the scale.
- To align a redraw rect to pixels: `NSIntegralRect` in WINDOW coordinates,
  convert back. Do not multiply by the scale again (wrong grid, seams remain).
- A superview's `frame` is in ITS superview's units; for the view under the
  content view that is pixels. Size subviews from `[[self superview] bounds]`.
  Stored positions measured from a view height computed in pixels shift on
  every re-layout.
- `-[NSScreen frame]` is pixels. Convert to points
  (`/ [window userSpaceScaleFactor]`) before bounding a point layout.

## Window sizing

- `setFrame:display:` takes pixels INCLUDING decorations: a point layout sized
  with it is too small by the factor and clips top and right. Use
  `setContentSize:` or `frameRectForContentRect:`.
- `-frameRectForContentRect:` scales the content SIZE but not the ORIGIN:
  pass size in points, origin in screen pixels; result is pixels. Feeding it a
  size already in pixels (measured from X or `[window frame]`) is too big by
  the factor: divide first.
- After `setFrame:` (pixels), set the content view's frame in points
  (size / factor), or it overhangs (lost right/bottom outline, clipped icons).
- A window that grows itself must convert: needed points x
  `userSpaceScaleFactor`, round up to whole pixels, keep the titlebar in
  place. Put the math in a Foundation-only helper with a test.
- The WM may drop a client resize request of a fixed-size (min == max) window:
  a self-resizing one stays clipped even with correct math.
- Position from the screen every time, never by re-centering on the current
  frame: outside nudges (strut constraint, rounding) accumulate as drift.
- A shaped window (`restrictWindow:toImage:`) is shaped pixel for pixel from
  the bitmap while the window is points x scale: build the bitmap at device
  size.
- Saved frames are pixels. Workspace viewer geometry (`.DS_Store` `fwi0`/`bwsp`,
  the folder's `user.com.apple.FinderInfo` xattr,
  `~/Library/Preferences/com.apple.finder.plist`, viewer prefs `geometry`) is
  in SCREEN PIXELS: place it unscaled. Scaling on open while saving measured
  pixels grows the window on each reopen. Keep the stored format; scale only
  point defaults. To test a first open delete all copies
  (`os.removexattr` works where getfattr is absent).
- Workspace's default viewer is 750x600 points; on an 800x600 test screen
  shrink it (`defaults write org.gnustep.Workspace browserColsWidth 100`), then
  delete the default.
- Quick unit check: a 20-line probe (borderless window, view logging bounds,
  `[w frame]`, `[[NSScreen mainScreen] frame]`) run with `-GSScaleFactor 2`.

## OpenGL views

An `NSOpenGLView` in a scaled window raises in libs-back without
`Library/Patches/libs-back/gl-subwindow-scaled-window.patch` (the window never
appears). Size the GL viewport in pixels (`convertRect:toView:nil`).

## Setting the scale in a test slot

Never for another slot's user.

```sh
sudo -u $U env HOME=/home/$U GNUSTEP_USER_ROOT=/home/$U/.GNUstep \
  GNUSTEP_MAKEFILES=/System/Library/Makefiles \
  /System/Library/Tools/defaults write NSGlobalDomain GSScaleFactor 1.25
```

- No `-float` flag: `-float 1.1` stores the string "-float", scale becomes 0
  ("determinant of matrix is 0", empty desktop).
- For one app without touching defaults: `App file... -GSScaleFactor 1.1`
  (files first). An app that reads it at launch (Dock) only needs restarting;
  anything laid out at session start needs the WHOLE session restarted
  (restarting only Workspace gave BadWindow errors and no Desktop).
- Aim with X pixels: point p is pixel p*scale, y from the top
  (`y_px = H_px - y_pt*s`). Do not reuse coordinates from a downscaled image.
- Positions saved at 1.0 land on a different grid at 1.1: a cluttered start is
  expected.
- Undo: `defaults delete NSGlobalDomain GSScaleFactor` and restart.
