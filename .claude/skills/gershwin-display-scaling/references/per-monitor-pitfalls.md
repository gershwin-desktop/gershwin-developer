# Per-monitor bugs by symptom

1. Window loses ~20% width per round trip. Stale ConfigureNotify after a resize
   request (synthetic ones the WM sends while moving, ICCCM 4.1.5; real ones
   generated before the server saw the request) is taken as the new size.
   libs-back: size only from real events; one older than the last resize
   request (request serial) keeps the requested size; while pending, skip a
   different size if a newer event is queued. Debug with `cfgmon`.
2. Content clipped after the titlebar was redrawn for another monitor: the
   extents-driven resize was queued while ConfigureNotify resizes are direct,
   so it restored a stale frame. Deliver it directly, in order. libs-back keeps
   offsets per window (`styleoffsets:::::window:`, refreshed on property
   change).
3. Factor switch loop, X server grows to GBs. Moving a monitor lays windows
   over another scale; or hidden windows straddling screens flip on every
   resize. Rules: hidden windows switch only when ordered in; keep top left;
   8 px margin at the would-be size; a switch's own resize cannot start
   another; once per run loop pass; after 6 switches in 2 s keep the factor and
   warn.
4. Desktop picture/icons cover only part of each monitor. The Desktop is one
   window over all monitors. Windows at or below `NSDesktopWindowLevel` keep
   their factor in libs-gui; the Workspace desktop window always reports
   `GSScaleFactor`, is at desktop level from creation, sized to the root in
   pixels, laid out again on a factor change.
5. Desktop picture blurry on the other monitor: scaled twice. Render once per
   monitor, high quality, into a cache of exactly its pixels, copy 1:1 (also
   centered/tiled). Check PSNR of a crop against the source resized once.
6. Faint lines between rows/cells on a non-primary factor: snapping with the
   main screen factor. Snap with the window's and re-snap on
   `NSWindowDidChangeBackingPropertiesNotification`. A view caching cells must
   redraw EVERY cell into the new backing store and keep rows/columns
   (terminals). Detect with `seams.py`.
7. Wrong cursor size: see per-monitor-model.md; verify with `cursorprobe` on
   each monitor.
8. All apps die at start with "Unable to retrieve list of screens": NSScreen
   asked before the server was current (cursor setup). Use factor 1 until then,
   invalidate when screens are read.
9. After a WM restart a window on the other monitor keeps the wrong titlebar:
   adopted frames were framed before outputs loaded. Re-check all frames once
   outputs are known; test by restarting only the WM with windows on both.
10. Menu bar height/position wrong: it lives on the primary, laid out at the
    primary's OWN factor, and follows rearrangements.
11. Struts: `_NET_WM_STRUT_PARTIAL` ranges reserve only their monitor (top
    counts from the root top, bottom on a shorter monitor from the root bottom,
    left on a right monitor from the root left). `_NET_WORKAREA` is one
    rectangle by spec: compute per-monitor areas from RandR + struts, do not
    bend the workarea.
12. Old root size: Xlib `DisplayWidth/Height` are cached per connection until it
    processes RandR events. Use `XGetGeometry` on root.
13. Wrong screens after quick unplug/replug: first event of a burst used
    instead of the newest.
14. A window class overriding `userSpaceScaleFactor` gets mismatched content:
    the decoration view must ask the window for layout AND conversions.
15. Cursor rects miss the right/top part above 1.0: pointer (pixels) compared
    with decoration BOUNDS (points); compare with the frame.
16. A frame saved on a 2.0 monitor is twice as large on a 1.0 one until ordered
    in (conversion happens then).

## Verify

- A 100 pt square is 200/125/100 px at DPI 192/120/96; a 600x400 px window on
  2.0 becomes 300x200 px on 1.0 with the same top left.
- Per monitor: Desktop covers it; Menu and Dock on the primary; maximize fills
  the window's monitor; pointer crossing; `displayconfig save` + `apply`
  restores; a live DPI change is followed.
- Repeat with all monitors at one DPI: nothing differs from single-factor
  behavior.
- After installing patched core libraries (SYSTEM only), keep rollback copies
  OUTSIDE `/System/Library/Libraries` (no version-like names beside them).
