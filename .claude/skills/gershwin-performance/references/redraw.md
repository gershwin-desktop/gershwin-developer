# Redraw performance: tracking loops and off-screen rendering

## Profile the real session

perf only observes, so it is allowed on the live desktop. Agree a start signal
("reply go, then drag for 30 s"), otherwise you record idle time.

```sh
sudo perf record -F 499 --call-graph dwarf,16384 -a -o real.data -- sleep 50
```

Note CPU times of the app, Xorg and WM before and after. Without dwarf most
GNUstep samples are unknown. Restrict to the main thread
(`--tid <pid> --percentage relative`) and group stacks yourself
(references/tools.md). Useful buckets: `displayIfNeeded`/`displayRect` (own
redraw), `handleAutodisplay` under `checkPerformers` (a second redraw),
`flushWindow` (pixels to X, grows with dirty area),
`acceptInputForMode`/`XPending`/`poll` (GNUstep per-event overhead,
unavoidable), cell `drawWithFrame` (text layout).

## Benchmark in a slot

- Use a realistic object count (tens of icons; a few show nothing).
- One xdotool command with hundreds of `mousemove X Y sleep 0.008` steps in a
  circle; separate processes are too slow and irregular.
- CPU from /proc ticks, 2-3 runs in the same process (the first includes
  startup work).
- Per-frame timing: temporary NSLog (frames, avg, max, wait), removed after.
- A/B a framework without installing with `LD_LIBRARY_PATH=<build>/...` versus
  the installed directory (RUNPATH may win; verify what got loaded).
- Test at the user's GSScaleFactor too (gershwin-display-scaling).

## Causes and fixes

1. Double redraw: `setFrame:` calls a `-tile` ending in
   `[self setNeedsDisplay: YES]`, so the autodisplay performer (it runs in
   event tracking mode too) redraws again after your explicit draw. Find flags
   with breakpoints on `_i_NSView__setNeedsDisplay_` and
   `_i_NSView__setNeedsDisplayInRect_` while the loop runs, then `bt`. Skip
   tile while only the origin changes; tile once at drag end (it also
   re-registers tracking rects).
2. Redraw per mouse report (125-1000 Hz): cap at the refresh rate. Fetch events
   with `untilDate:` = last frame + 1/60 s while a frame is pending so the last
   position is still drawn when the pointer stops.
3. GNUstep keeps one union dirty rect per view, so distant items redraw all
   between them. Merge overlapping rects and `displayRect:` each.
4. Text layout every frame (`sizeWithAttributes:`, cell drawing via
   NSTextStorage). Cache truncated titles per (title, width, font). Draw the
   dragged item from a snapshot taken once at drag start (`lockFocus` on an
   NSImage, flip transform if the view is flipped); lockFocus makes an
   off-screen window, so never per frame.
   Caching a cell's measurement can remove a side effect others relied on: if
   it measured in `-setStringValue:` but NSTableView sets `-setObjectValue:`,
   text gets height 0. After caching in a shared cell check every view type.
5. Seams with per-rect redraws at fractional scale: `NSIntegralRect` in window
   base coordinates (device pixels).

Verify with screenshot diffs of neighbors before and during the drag (PIL
`ImageChops.difference`, threshold 8); eyeballing misses seams.

If an item moves between a view and a floating window and changes look at the
boundary, move one shaped window for the whole gesture instead and redraw
nothing per step (gnustep-app-development).

If the loop keeps up but motion still hitches only under the compositor, see
references/compositor.md (frame pacing).

## Slow off-screen rendering (NSImage, NSBitmapImageRep)

lockFocus drawing on cairo/X11 goes through a hidden X window or pixmap, and
pixel readback is a round trip per image. A view rendering high-resolution
tiles this way and discarding them per keystroke can take seconds; doing it
yourself can be hundreds of times faster.

1. Do not draw analysis text through AppKit: take glyph outlines and fill them
   with a small coverage filler into a byte bitmap at a fixed number of samples
   per cell.
2. One pass for all visible tiles, not one image per tile.
3. Read back from the screen only where something other than text on white is
   (images, fills).
4. Band-limit invalidation: remake only changed lines.
5. Tone-map after sampling instead of rendering bigger.
6. Per-keystroke undo copying the whole document is a separate cost; measure
   it separately.

Timing tests must be relative: feature on versus off in interleaved rounds,
fastest round. Absolute bounds flake on loaded machines. This CPU-bound path is
measurable under Xvfb; GPU and compositor cost is not.
