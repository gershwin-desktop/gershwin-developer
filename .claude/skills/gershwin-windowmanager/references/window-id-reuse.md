# X reuses window ids: drop per-window state on destroy

## The bug class

Symptom: a titlebar button, active chrome, drop shadow, corner radius or other
per-window decision is right at first and wrong later, after other clients opened
and closed. A closed connection's id base goes to the next client, so a WM
dictionary, set or static keyed by `xcb_window_t` that survives DestroyNotify
silently applies to an unrelated window.

Unframed windows (splash, menu, notification, Dock) are the usual victims: the
compositor keys them by the client's own id, and the first window of a new client
reuses the gone client's id. Framed clients are keyed by WM-allocated frame ids.
Do not hunt for "who creates the notification window": window types are generic
EWMH and any client can set them; reproduce with the probe.

## Review every per-id cache together

When one is wrong, its siblings usually are too. Before adding a new one, check
all of these:

- `URSCompositingManager.m`: `cwindows`, `parentFrameCache`, `shadowOverrides`,
  `shapePaths`, `inputOnlyWindows`, cleared in
  `-unregisterWindow:destroyed:` and `-removeWindow:`. Visual and depth format
  caches are a bounded set, not per window.
- `URSShadowOverrides` (Foundation-only) holds all per-id shadow state;
  `-forgetWindow:` is the single end. New per-id shadow settings belong there.
- `shapePaths` is removed in `-removeWindow:` and after animations but not on the
  `-unregisterWindow:` group path (low risk, frame ids are rarely reused); move
  it next to `-forgetWindow:` when touching that code.
- `URSThemeIntegration.m`: statics keyed by frame id (frame borders with an
  `xcb_gc_t`, published button rects, drawn-active states), cleared by
  `+forgetFrameBorder:`; `fixedSizeWindows` (unregistered in the DestroyNotify
  case of `URSHybridEventHandler.m`); `primaryActiveFrameId`;
  `URSTitlebarRegistry`. `themeDidChange` clears only drawn-active and button
  rects.
- Locals such as `byFrame` in the overview are not caches.

Grep recursively, including `WindowManager/xcb/`: cleanup calls also live there
(`XCBConnection.m`), and a `WindowManager/*.m` grep will call them dead code.

```sh
grep -rnE "NSMutableDictionary|NSMutableSet|NSMapTable|NSHashTable" \
  --include=*.m --include=*.h WindowManager | grep -v /obj/ \
  | grep -iE "cache|map|byWindow|forWindow|windows|shadow|shape|border|titlebar|frame"
grep -rn "<cleanupSelector>" --include=*.m WindowManager | grep -v /obj/
```

Each structure needs removal reached from `XCB_DESTROY_NOTIFY`: only
destruction is guaranteed to happen once for every window; "hints changed" or
"focus changed" branches are not enough.

## Reproduce

Static reading is not proof. In a slot, with `DISPLAY` set explicitly on every
command:

1. Create a probe window that sets the marking property (e.g.
   `WM_NORMAL_HINTS` min = max for "fixed size"), map it, destroy it.
2. Attach gdb to the slot's WM with `dprintf` on the register, unregister and
   DestroyNotify paths to see whether the id is ever dropped.
3. Start the suspect real window and check for the inherited state (e.g.
   `drive_ui titlebar_buttons "<App>"` misses a button).
4. Repeat with the fix.

For compositor state no app is needed:

```sh
cc -O1 -o typedwin scripts/typedwin.c -lxcb
DISPLAY=:<display> ./typedwin SPLASH 100 100 200 150 4
```

On a fresh Xvfb every run gets `0x600000`, so SPLASH (control), NOTIFICATION
that exits, SPLASH again all share one id.
`scripts/repro-shadow-id-reuse.sh <build-tree WindowManager>` runs that on a
private Xvfb, screenshots control and reused id, samples the pixels below the
window edge and counts differing pixels. A shadow gives darker gray than the bare
background and 0 differing pixels from the control; no shadow shows background
gray and a large difference. Check the WM is running before trusting a shot.

## Test headless

The compositor cannot go under ObjectTesting, so first (own commit, no behavior
change) move the per-id state into a Foundation-only class with a
`-forgetWindow:`, then test that: new `test-<name>/` copied from
`test-showdesktop` (`GNUmakefile`, `GNUmakefile.preamble` with
`ADDITIONAL_INCLUDE_DIRS += -I../WindowManager`, empty `TestInfo`), `#include`
the `.m`, use id `0x600000` and neighbor `0x600001`, assert that a reused id is
clean after forget and the neighbor keeps its state. Add the new `.m` to
`WindowManager/GNUmakefile`.

A green CI run proves a fix only if the test reaches the code path. Report
"reproduced live" and "CI green" as separate claims.
