# Compositor performance (URSCompositingManager, gershwin-windowmanager)

Behavior and architecture: gershwin-compositor. Verify the names below against
the current source.

## Frame pacing: lock painting to the refresh with Present

Symptom: scrolling hitches a few times a second only while compositing; the
app alone is smooth. Cause: painting on a free 1/60 s clock drifts against the
panel (e.g. 16.65 ms), so some refreshes repeat the previous frame.

Traps that make Present pacing silently do nothing:
- The output window must call `xcb_present_select_input`, or no
  CompleteNotify is sent.
- Present sends only GENERIC events (`XCB_GE_GENERIC`): match
  `ge->extension` against the Present major opcode from
  `xcb_get_extension_data(conn, &xcb_present_id)`, kind in `ge->event_type`.
  Comparing `response_type` against `first_event + COMPLETE_NOTIFY` never
  matches.

Design (`URSFramePacer`, Foundation-only, test-framepacer/): at most one frame
in flight; paint the next as soon as CompleteNotify for the output window
arrives; damage meanwhile stays coalesced; the clock cap applies only when the
server has no Present. Painting right after the refresh samples every client's
newest frame and leaves a whole period to paint.

## Measuring it

```sh
sudo sh scripts/compositor-uprobes.sh <WindowManager binary actually running>
sudo sh scripts/scroll-burst-measure.sh <display number> <tag> <wm pid> <outdir>
python3 -I scripts/scroll-burst-analyze.py <outdir/tag>
python3 -I scripts/present-msc-analyze.py <dir with present.txt>
```

Needs an isolated slot with a scrollable window under the pointer position and
numpy. Look at paints/s, paint gap p50/p90/max, DamageNotify and xcb_flush per
paint, and refreshes without a new frame.

- The Present msc probe is the proof: a watcher client selects CompleteNotify
  on the compositor's output window and logs `time msc ust mode`; msc steps
  above 1 between shown frames are repeated frames. The watcher is not
  included; write it from this description.
- A 30 fps x11grab samples every second refresh and cannot show one repeated
  60 Hz frame; use it only for gross stalls.
- Xvfb's vblank is a fake timer: it proves the mechanism; judge smoothness on
  real Xorg.
- The region fetch (`xcb_xfixes_fetch_region`) is a per-paint round trip.

If the app's own tracking loop is the slow part, see references/redraw.md.

## Repair from the damage, not from the extents

Two halves that only work together:
1. Clip each window's composite to `damageBBox` intersected with the window
   rect, not the full window rect.
2. `repairWindow:` adds the delta read from `xcb_damage_subtract`, not the
   full window extents (X Damage may report sub-rects).

Invariant: the clip must never be smaller than what the background fill erased
(`damageBBox` intersect winRect always covers region intersect winRect).
Clipping to the raw damage sub-rect lets the frame's back pixel bleed through
as a border. Use a region clip (`set_picture_clip_region`), never
`set_picture_clip_rectangles`, which does not reliably replace a region clip.

Needed with it:
- Set `cw.damaged` unconditionally; inside `if (parts)` an empty delta reads
  as "client never painted" and trips the first-content gate.
- The delta is in window space: `xcb_xfixes_translate_region(parts, cw.x, cw.y)`.
  The subtract also re-arms the damage object.
- A window never repaired yet gets full extents once (that lifts the first
  content gate and lets transparency detection read a defined backing store).
  Paths that bypass Damage (titlebar spinner) need full extents too.
- A missing shadow must not force full extents. Damage the extents where
  shadows are created or replaced (paint, menu shadow, no-shadow override,
  adoption of a mapped window).

This cuts fill area and pixels drastically but may not move WM CPU
measurably (and adds a few requests per damage event). Claim what you measured.

Traps:
- Never block on a reply inside a damage handler: the round trip pumps the
  event loop, re-enters the handler and mutates its state (segfaults). Log and
  read afterwards.
- An intermittent rendering difference is not a regression until a larger
  interleaved sample confirms it.
- The WM builds at `-O0`. Before proposing `-O2`, know that it once gave no
  total gain and exposed a crash in the window switcher; verify both again.

## Pinning a request count in a unit test

test-repairflush/ in gershwin-windowmanager is the pattern: run the real
connection and compositing manager against a private Xvfb, swizzle the method
that sends (`-flush`) with a counting one (`method_exchangeImplementations`, so
the new name calls the original), set compositing state directly instead of
activating it, create a real window and Damage object, call the method, assert
the count.

- Testing.h's PASS macros expand to explicit retain/release, which ARC
  rejects: put the macros in a non-ARC test main and everything touching WM
  classes in an ARC file that `#include`s the unit (gives access to private
  classes) and returns plain C values.
- `GNUmakefile.preamble` lists the collaborator sources (not main.m nor the
  included unit) with per-file ARC flags
  (`$(foreach f,...,$(eval $(f)_FILE_FLAGS += -fobjc-arc -fblocks))`) and the
  xcb/X11 libraries.
- It needs its own free Xvfb; never let it fall back to an inherited DISPLAY.
