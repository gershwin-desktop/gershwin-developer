# Layout feedback loops (tile <-> frame <-> scroller)

A view sizing itself from its scroll view, inside a scroll view that re-tiles when the view's frame changes, is a feedback loop. At fractional scale factors sizes often differ by a fraction of a point each pass and it never settles.

## Recognize

- **Crash:** `sudo dmesg -T` shows `segfault at X ... sp Y` with X a few bytes from Y, in libcairo, libXrender or libgnustep-gui = stack exhausted by recursion. The last frame is whoever happened to draw; it is not a drawing bug.
- **Livelock:** once recursion is bounded, 60-100% CPU, growing memory, unresponsive; the supervisor SIGKILLs it (no core, no dmesg). A DO call into it (tellws, drive_ui) hangs.
- **Drift:** content moves a fraction of a point per pass; rows creep while a column is dragged, or jump when an autohiding scroller appears and disappears.

## Backtrace

In a test slot run the app under gdb from the start: script with `set pagination off`, `handle SIGSEGV stop print nopass`, `run`, `bt 60`; run it as the test user with `timeout`, script world readable. On a live desktop only a read-only attach. Expect SIGKILL instead of SIGSEGV on some runs.

A loop is a repeating block of 10-15 frames, e.g. `-[FSNIconsView tile]` -> notification -> `-[NSClipView viewFrameChanged:]` -> `-[NSScrollView reflectScrolledClipView:]` -> `_autohideScrollers`/`tile` -> `-[NSClipView setFrame:]` -> `resizeSubviewsWithOldSize:` -> tile again. If an app class is in the block the app can break it; if only libs-gui frames repeat, fix libs-gui. `self` in optimized libs-gui frames prints nonsense; do not use it.

## Measure sizes per pass (no rebuild)

```objc
@interface DbgScrollView : NSScrollView @end
@implementation DbgScrollView
- (void) reflectScrolledClipView: (NSClipView *)cv
{
  static int n;
  NSSize doc = [[self documentView] frame].size;
  NSSize clip = [[self contentView] bounds].size;
  NSPoint org = [[self contentView] bounds].origin;
  if (n++ < 100000)
    {
      fprintf(stderr, "reflect %d doc %.3fx%.3f clip %.3fx%.3f org(%.3f,%.3f) v=%d h=%d\n",
              n, doc.width, doc.height, clip.width, clip.height, org.x, org.y,
              (int)[self hasVerticalScroller], (int)[self hasHorizontalScroller]);
    }
  [super reflectScrolledClipView: cv];
}
@end
```
Swap it in for the app's NSScrollView (ARC needs `(__bridge void *)` for `%p`) and read the tail of the log; an oscillating scroller flips `v=` as the clip width changes. Override `scrollPoint:` on a table subclass to see who scrolls. If needed, `fprintf` in a libs-gui build at the pinned commit and `LD_PRELOAD` it. A static reproducer (window, scroll view, table with real column widths, hundreds of rows) is worth writing early: if it converges and the app does not, the difference (changing row count, saved window size, second scroll view) is the lead.

## Causes

1. **Fractional visible size rounded up into an integral frame** (`NSIntegralRect`, SETRECT-style macros): content never fits. Fix: `floor()` the visible size before building the frame.
2. **Layout width depending on an autohiding scroller:** wider means fewer rows, scroller goes, area grows. In the view, lay out as if the scroller is there (subtract `[NSScroller scrollerWidth]` when `hasVerticalScroller` is NO); in the app `setAutohidesScrollers:NO`; in libs-gui `Library/Patches/libs-gui/scrollview-autohide-subpixel.patch` treats under a point of overhang as fitting (a tolerance, not a root cause: the clip width can still wobble by fractions).
3. **`-[NSClipView constrainScrollPoint:]` re-rounding the current origin** toward +infinity in window coordinates when the clip view is not on a whole point: the origin moves every pass (even at scale 1.0 with clip x = 0.5). Fix: return the current origin when the proposed point equals it (`Library/Patches/libs-gui/clipview-no-scroll-drift.patch`).

Causes are independent: fixing one may not stop the crash; test each separately.

## Fixes that look right and are not

- A boolean re-entry guard in `-tile` stops the crash but changes the result: nested passes are load-bearing (layout uitests such as window placement fail). Check layout uitests before trusting a guard.
- A depth cap alone turns a real oscillation into a livelock. Keep it only as a backstop and remove the oscillation.

## Reproducing off the user's desktop

A fresh test home lacks what triggers it: the scale factor (e.g. 1.1), the Eau theme, app defaults such as a viewer type. Copy the app's domain plist (`~/Library/Preferences/<domain>.plist`) into the slot user's home while the app is stopped, set the scale, open the same content. Restore everything before running a uitest suite in that slot.

Verify three ways: reproducer (no crash, CPU near zero, maps show the intended library), layout uitests on a clean home, and the real content on the user's desktop (large folders such as `/usr/bin` or man page directories).
