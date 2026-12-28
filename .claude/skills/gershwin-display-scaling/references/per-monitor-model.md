# Monitors of different density: the model

Shipped as `screen-scale-per-monitor.patch` in `Library/Patches/libs-gui` and
`libs-back`, plus `libs-back/randr-newest-event.patch`.

## Basics

- Frames, events and backing stores stay in pixels; libs-gui scales. A window
  keeps its content size in POINTS across monitors, its pixel size changes.
- A monitor's factor = RandR output property `DPI` / 96 (INTEGER/32). XLibre
  creates it on every output; Xorg does not but accepts a client creating it
  (displayconfig, the Display pane, `setdpi` in tests). It is the override
  hook. Opt-in fallback: default `GSScreenScaleFromSize` (CRTC size over mm,
  target 110 dpi for 20 inch and up, 135 below, rounded to `GSScaleFactorStep`
  0.25, never below 1.0). Opt-in because server DPI is not trustworthy.
- Per-screen factors are used ONLY WHEN MIXED (two screens report different
  resolutions). Otherwise `GSScaleFactor` exactly as before.
- `backingScaleFactor` stays 1.0 (backing is 1:1 with the pixel frame).

## libs-back

`resolutionForScreen:` (takes the monitor index NSScreen passes) returns
72 x factor; a `DPI` change (RROutputPropertyNotify) is handled like a screen
change: re-read, `resetScreens`,
`NSApplicationDidChangeScreenParametersNotification`. Of a burst of RandR
events only the newest counts.

## libs-gui

- The window stores its layout factor (`_scaleFactor`, the former reserved
  ivar, no ABI change); `userSpaceScaleFactor` returns it. Never derive the old
  factor from the decoration view's bounds.
- Frame/content conversion is per window: class methods
  `contentRectForFrameRect:styleMask:scaleFactor:` and
  `frameRectForContentRect:styleMask:scaleFactor:`; old ones use the main
  screen.
- On move: update origin and `screen`, then `_updateScaleFactor`: convert the
  content rect to points at the old factor and back at the new, convert
  min/max sizes, keep the TOP LEFT corner, `placewindow:` (re-layout, backing
  recreated), post `NSWindowDidChangeBackingPropertiesNotification`
  (userInfo `NSBackingPropertyOldScaleFactorKey`), redisplay.
- Also runs after screen parameter changes and on order-in. Menus, tooltips
  and popups are windows too and follow their screen.
- A WM that ignores client ConfigureRequests during an interactive move leaves
  the old pixel size: content is laid out at the new factor in the old frame
  until the next resize (no loop).
- Switch rule: only when the window would cover MORE of the other screen by
  8 px, judged at the size and corner it would have there (hysteresis).
- Caveats: code caching the main screen factor (title bar offsets, tooltips,
  NSImage) must ask the window; a WM that scales its titlebar changes
  `_NET_FRAME_EXTENTS` on a move; font hinting stays process wide.

## displayconfig and the Display pane (gershwin-components)

- Scale is saved per set of connected connectors (key like
  `connector:A,connector:B`); `displayconfig apply` writes every output's
  `DPI`; `print --json` shows saved vs current; a second `apply` must print
  `unchanged`.
- Global `GSScaleFactor` = the primary's scale and follows a new primary.
- `GlobalDefaults/Display.plist` beside the system GNUstep.conf:
  `{GSScaleFactor = 1.5; GSScaleFactorSource = recommended|user;}`.
  LoginWindow rewrites `recommended` (from the primary's physical size) on each
  start; the pane writes `user` as root
  (`displayconfig write-system-scale`) and it is kept. Root owned 0644
  (libs-base ignores files others can write). Tests move it with
  `GNUSTEP_CONFIG_FILE`.
- Live tests: `Display/Tests/live-multihead.sh` + `Display/Tests/Live`;
  "looks like WxH" and scaled mirroring use RandR transforms (real drivers or
  VM only).

## WindowManager and Eau

- Factors in one place: `URSOutputScale` (Foundation only, `test-outputscale`)
  and `URSOutputScales` (RandR rects + DPI, re-read on changes). Each
  `XCBFrame` stores its output and `decorationScaleFactor` (0 = global = old
  path). Read title heights through the frame.
- Frame output = largest area at map time; later kept unless a candidate,
  evaluated with its OWN title bar height (top fixed), wins by
  `8 px * min(w,h)`, so the switch cannot undo itself. A frame fully off its
  output switches without margin; on none it keeps its factor. Client switches
  at 50%, so about 8 px disagreement mid-drag is expected.
- On switch: reframe (title height, client repositioned, top left kept),
  republish `_NET_FRAME_EXTENTS`, resize zones, shape, titlebar.
- Eau `-setDecorationScaleFactor:` (0 ends the scope) swaps the process-wide
  scale the AppearanceMetrics macros read; caches are keyed by factor. A theme
  without it turns mixed mode off.

## Cursor size

libXcursor's default is min(root w, h)/48 rounded to a theme size: identical on
every monitor and unrelated to scale (so a tall combined root enlarges it).
Rule: 24 px x factor of the monitor UNDER THE POINTER (the Desktop window spans
monitors); image cursors: points x factor. All factors 1.0 = nothing changes.

- libs-back keeps each cursor's source (theme name or image + hot spot), makes
  X cursors per factor on demand, re-sets the current one on Motion/Enter into
  another factor.
- Without this, GNUstep image cursors are pixel for pixel (never scaled, not
  even by `GSScaleFactor`).
- WM: frame, titlebar and resize zones at the frame's factor; root cursor
  follows the pointer (POINTER_MOTION | ENTER_WINDOW on root).
- Non-GNUstep apps read the size once: the WM writes `Xcursor.size` for the
  primary into RESOURCE_MANAGER (only when scaled; removes only what it wrote).
  Do not set `XCURSOR_SIZE` in the session: it pins the 1x path too.
- Related limits to check: cursor rects may not activate in a window on a
  monitor with factor != 1; libs-back `Tests/x11` needs `-lXmu`.
