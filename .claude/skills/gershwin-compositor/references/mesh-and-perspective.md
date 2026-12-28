# Mesh deformation and perspective

## Wobbly windows

`id<URSWindowDeformation>` + `-setDeformation:forWindow:`: a (columns+1) x
(rows+1) mesh, `-stepToTime:windowRect:` (NO = flat for good, dropped),
`-reach`. `URSWobblyModel` (tested in `test-wobbly`) is driven by
`URSWobblyWindowsController` from the drag hooks.

- XRender has no mesh texturing, but each TRIANGLE is an exact affine map: per
  triangle set the picture transform (dest to source, from 3 point pairs), clip
  the root buffer to the triangle's spans (`URSTriangleSpans`: watertight, shared
  edges give identical crossings, half-open rows, pixel centers) and do a plain
  `xcb_render_composite` of the span bbox with source origin == destination
  origin (`-compositePicture:source:dest:columns:rows:`).
- NEVER use `xcb_render_triangles` or trapezoids: glamor has no GPU path and
  copies the whole screen buffer to the CPU per call (about 1 fps on real
  hardware, perfect on Xvfb). Check the Xorg log for glamor.
- Step deformations in `performRepair` BEFORE taking the damage
  (`stepDeformations`) and damage old plus new reach; stepping at paint time
  draws outside the damage.
- Bend the shadow over the same mesh (shadow point = mesh point plus its offset
  from the lattice point), or it detaches.
- Physics: 5x5 masses with springs to home and neighbors; damp mainly motion
  RELATIVE to the window (home velocity from the per-step move) with a little
  absolute drag (absolute damping alone trails and pins a peak at the grab);
  Catmull-Rom between masses, not bilinear; cap the step after stalls, clamp the
  bend.

## Window flip

When changing it, also exercise reversal mid-flip, shape-path outlines, ARGB
windows and a wobbly drag of a flipped window.

`URSWindowFlipEffect` turns a window about its vertical axis ("Flip Window",
`-flipWindow:`, `URSWindowFlipEnabled`) and holds its back. Pure classes, tested
in `test-flip`: `URSFlipGeometry` (homography, shading, swept damage rect: the
near edge grows PAST the window rect; eased angle via `URSPresentationEase`,
do not copy easing), `URSProjection` (3x3 helpers, 16.16 conversion,
`URSProjectiveInsideSpans`).

- Optional effect methods: `-getProjection:atProgress:windowSize:` (3x3 dest to
  source) and `-holdsFinalFrame` (kept in `cw.heldEffect`, last frame painted
  until replaced). Other effects and presentations must check `cw.heldEffect` (a
  held flip blocks a hop from popping the window back).
- Per frame: shadow projected with the SAME matrix (a flat shadow detaches), face
  or back panel, shading; one projective transform per composite, identity
  restored after each; bilinear filter while turning, nearest after. At exactly
  180 degrees the back is affine: take the affine path.
- Sizes are device pixels including the frame.

### 16.16 fixed point

Fit the PER-PIXEL values, not just the matrix entries: the server computes x, y,
w per pixel and after the divide they overflow at a few degrees (screen smears
into stripes). `URSProjectiveMatrixForFixedPoint` takes the target rect and keeps
entries and per-pixel values within `URSProjectiveFixedPointLimit`.

### pixman samples garbage for negative projective source points

Under a projective (not affine) transform, dest pixels whose source point is
negative get garbage instead of transparency (seen on pixman 0.44: stray one
pixel columns above and left of the turning window). Test a pixman with:

```sh
cc -O1 -o pixman-probe scripts/pixman-probe.c $(pkg-config --cflags --libs pixman-1) -lm
./pixman-probe; AFFINE=1 ./pixman-probe
```

Workaround: `URSProjectiveInsideSpans` gives per row the span whose source stays
a quarter pixel inside the picture; clip every perspective composite with
`xcb_xfixes_set_picture_clip_region` to those rows intersected with the repaint
clip, then restore. The cost is unantialiased top and left edges while turning.
