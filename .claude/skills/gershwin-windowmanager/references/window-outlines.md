# Window outlines (`_WM_SHAPE_PATH`)

For windows that are not rectangles (curved edge, rounded or cut corners).
Symptoms of a wrong one: stepped edges, frame pixels outside the shape, shape
lagging during resize, rectangular while wobbling, fringes in the overview or
open/close animations, shadow not following, resize grip cut off.
`SHAPES.md` in gershwin-windowmanager is the protocol and file map. Worked
example: `PlayerWindow` and `PlayerBottomCurveShapePath()` in
`gershwin-components/Player/PlayerViews.m`.

## Why a vector path in a property

- XShape is one bit per pixel (stepped) and set by the client, so it lags every
  resize step.
- ARGB windows: libs-back makes no ARGB visual for ordinary windows (only GL
  views), the client must draw edge and shadow, the whole window is blended on
  every repaint, and the edge smears on resize.
- No X11 convention exists for vector outlines. So the client states the path
  (fraction of size plus pixels) and the WM rasterizes it synchronously on every
  geometry change. The atom is advertised in `_NET_SUPPORTED`.
- Anything nonlinear in the size cannot be expressed: keep every control point
  linear in width and height. Example parabola between two rounded corners:
  endpoints `(1,-r,1,-d)` and `(0,r,1,-d)`, controls `(2/3,-r/3,1,d/3)` and
  `(1/3,r/3,1,d/3)`; quarter-circle control distance 0.5523 r.

## Client side

- Check `_NET_SUPPORTED` before setting; otherwise stay rectangular.
- Xlib takes format-32 items as `long`: copy int32 values into longs.
- Set it once (size independent); delete it for full screen.
- Pixels, not points: multiply by the window's scale (`convertRect:toView:nil` of
  the content view bounds).

## WM side

- `URSShapePath` rasterizes by signed-area accumulation (per edge the area to the
  right in each cell, then a running sum per row): exact coverage, testable
  headless (`gnustep-tests test-shapepath`; the test is MRC because `Testing.h`
  does not compile under ARC, the ARC source gets `_FILE_FLAGS += -fobjc-arc`).
- Frame shape = titlebar rect plus outline rects (runs of equal rows merged).
  With compositing include every pixel with coverage > 0, grown by 2 px; without,
  coverage >= 128.
- Compositor: A8 coverage mask per window size; the fully covered interior is
  copied unmasked, only the edge strip goes through the mask. EVERY path that
  paints a window picture must use it: normal paint, wobbly mesh
  (`compositePicture:mask:...`, same per-triangle transform on the mask) and
  scaled paints (overview, open/close: same transform AND the same `good` filter
  as the picture, or the edges part).
- The 2 px grow: a filtered, scaled picture samples outside the coverage, and
  outside the frame shape the pixmap holds undefined content (fringe).
- Shadow footprint = outline coverage, cut out of the shadow image
  (`shadowHasCutout`).
- The resize grip stays in the corner, clipped by the outline like its drawing
  (do not lift it above the outline).

## Verify

Headless path test, then a slot with the build-tree WM: busy wallpaper, wobbly
setting as used, 30 fps recordings of resize, move and overview, zoomed corner
crops, and one run with `-dc`. Dump shapes with a small
`XShapeGetRectangles` tool; check the property with
`xprop -id <client> _WM_SHAPE_PATH`. Record the same with the installed WM to
prove the fix.
