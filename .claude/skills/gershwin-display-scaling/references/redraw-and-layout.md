# Redraw and layout at fractional scales

## Seams and bold text

- A redraw clip at a fractional pixel edge blends half old, half new: thin
  lines across whatever the rect cut through (hidden before by double draws).
- Bold or smeared text: a view drawn twice without its background. libs-gui
  can leave a view dirty when its drawn rect misses the dirty rect by ~1e-14
  after scaling (`Library/Patches/libs-gui/view-redraw-scale-factor.patch`).

## Streaks in a strip the document does not cover

Symptom: ragged gray streaks between a list and its vertical scroller, growing
with scrolling. An NSTableView as narrow as its single column inside a wider
clip view leaves a strip nobody paints; scrolling copies it at fractional
offsets. Check widths with `drive_ui get_full_tree`.

Fix (app side): keep the column exactly as wide as the clip view. In the
table/outline subclass override `-superviewFrameChanged:` (NSClipView sends it
on every resize, including scrollers appearing):

- do NOT call super: `-sizeLastColumnToFit` measures from a fractional frame
  origin and leaves the column ~0.2 pt too wide, bringing back the horizontal
  scroller;
- `[column setWidth:NSWidth([clip bounds])]`, then
  `[[self enclosingScrollView] reflectScrolledClipView:clip]` (autohiding
  scrollers are re-evaluated only there);
- repeat at most 3 rounds until stable, guarded against re-entry. Overriding
  `-tile` or `-resizeWithOldSuperviewSize:` instead recurses until the stack
  overflows.

`setHasHorizontalScroller:NO` is undone by `reflectScrolledClipView:` when
autohiding is on and the document is wider. Headless test: resize the owner,
call `[table tile]` (autoresizing hides the bug until then), compare widths.
Measure by counting non-white pixels in the strip after several wheel rounds
(use a scratch fixture with enough rows). Smear versus misplacement: scroll N
down and back, diff with the first render; best shift 0 but changed picture =
resampling blur.

## Jitter during live resize

Symptom: every item in a scrolled view jumps 1-2 px on many resize frames,
only at fractional scales. A non-flipped document view that lays out from the
top reaches the top by scrolling (document height minus visible height), and
NSClipView rounds scroll origins to whole window units.

Fix: make the document view flipped and lay out from row 0 at the top. Then
adjust everything assuming bottom-up y:
- Up/Down and Page keys, scroll-to-top (origin 0), document height;
- images: `drawInRect:fromRect:operation:fraction:respectFlipped:YES hints:nil`;
  rotated text the other way; pattern colors with `setPatternPhase:` anchored
  top left;
- hit testing, rubber band, drag and drop;
- save/restore graphics state per item (a clip otherwise clips later items).

Make layout a pure function of width and unit test that fractional resize steps
move items only when the column count changes. Detect: record 60 fps lossless
(`ffmpeg -f x11grab`) while dragging the corner in ~16 ms steps, compute item
centroids per frame; with unchanged column count nothing may move >= 1 px.
Check `isFlipped` when reviewing new custom document views.

A second cause can sit in the compositor: stretching the old picture to the new
frame size during live resize although the pixmap already has the new size.
Test with fixed WM plus unfixed app and vice versa to separate them.

## Fractional visible size and integral frames (layout loops)

A document view sized to the visible area then rounded up (`NSIntegralRect`,
`ceil`, SETRECT macros) ends up a fraction wider than the clip view: scroller
appears, area shrinks, relayout, scroller goes, forever. CPU pinned, memory
grows, stack overflow; only at fractional scales.

- `floor()` the visible size before making it an integral frame.
- Do not let layout depend on whether an autohiding scroller shows: subtract
  `[NSScroller scrollerWidth]` when hidden and lay out for the narrow width.
- `reflectScrolledClipView:` has no re-entrancy guard in libs-gui: guard your
  layout.
- Compare sizes with tolerance 0.01, not 0.5 (skipping a 0.27 pt correction
  keeps an unneeded scroller). Rows within a point of fitting take the clip
  height; document width is the clip bounds width, never a constant.

## Hairline where sibling views meet

Symptom: a dark 1 px column/row between two siblings. They split at a
fractional device pixel; one clears its rect with a copy fill (`NSRectFill`
with `clearColor`), wiping the partly covered pixel which the neighbor never
repaints. Snap the split with the window's factor,
`floor(x * s + 1e-6) / s`, give both frames that x (pure function, headless
test). Find by scanning columns of a capture for one differing from both
neighbors on most rows; check 1.0, 1.1, 1.25, 1.5, 2.0. Look for the pattern
wherever siblings are laid out from `bounds - margin - width`.

## Small screens: every window must fit

Design minimum 1280x800 at 1.5 = 853x533 points, about 853x483 after menu bar
and titlebar.

- `setMinSize:` is the FRAME minimum in device pixels: use
  `setContentMinSize:` (points) for layouts.
- A fixed-size design cannot fit: make it resizable and scroll pages instead of
  squeezing rows: natural size as `setContentMaxSize:`, open at natural size
  capped to `[screen visibleFrame] / factor` minus chrome. Put a fixed page in
  a FLIPPED holder document; a top-down layout may stay unflipped if document
  height is `max(clip, need)` and the distance from the top is restored after
  relayout.
- Vertical-only pages: no horizontal scroller at all, or widen by the scroller
  width (at fractional scales the clip is a fraction narrower than the page).
- `-hitTest:` takes the receiver's SUPERVIEW coordinates; on scaled displays
  window coordinates differ: `[v convertPoint:p toView:[content superview]]`.
- `-[NSCell cellSizeForBounds:]` measures a wrapping text field on one line:
  use `boundingRectWithSize:NSMakeSize(w - 4, 1e4)
  options:NSStringDrawingUsesLineFragmentOrigin` plus insets.
- Test display at 1.5: `Xvfb -screen 0 2560x1600x24`; guard size checks on the
  window really having that size.
- Automated sweep: for every visible control (tables counted as their scroll
  view) check inside window or scrolled area, no overlaps, no cut button titles
  or labels; walk all pages and tabs at min/medium/natural/large sizes, assert
  the minimum fits 853x483; run with `-GSTheme Eau|GNUstep -GSScaleFactor
  1.0|1.25|1.5` under a scratch home. Collect all findings before enabling
  fail-fast.
