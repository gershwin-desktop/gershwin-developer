# Animating a view that follows the pointer

Example: Dock magnification, gershwin-workspace `Workspace/Desktop/Dock/`
(`DockMagnification.h`; geometry from expired patent US7434177).

## Events

- `mouseMoved:` needs `setAcceptsMouseMovedEvents:YES` (works for never-key
  windows); bubbles to the container.
- Tracking rects give entered/exited (exit from X LeaveNotify,
  `GSAppKitWindowLeave` in NSWindow), but GNUstep ignores EnterNotify: a
  warped pointer (xdotool) gets no `mouseEntered:` until it moves again
  (test artifact).
- Nothing arrives outside the window: approach detection must poll. A larger
  window with X input shape delivers no motion outside the shape; an InputOnly
  window steals clicks.

## Adaptive poll timer

```objc
wait = (distance - near) / 4000.0;           /* px/s */
wait = MAX(1.0/60.0, MIN(0.25, wait));
```

One repeating `NSTimer`, reschedule only on >~25% change; add to Default and
EventTracking modes (else freezes during menus/drags); one
`[NSEvent mouseLocation]` per tick (X round trip); stop when window ordered
out or feature off. It costs some idle CPU: measure and report (skill
gershwin-performance).

## Never resize the window per frame

- Arm once: enlarge for the whole effect while still invisible, shrink when
  gone; disarm farther out than arm (no thrash).
- Lay content at `lead` = max spread inside armed window so rest position
  stays.
- While armed: `isOpaque` NO, fill only the resting rect.
- `_NET_WM_STRUT(_PARTIAL)` on the resting rect.
- Armed area takes clicks: acceptable only while pointer is there.

## Stale coordinates after resize

In-flight events carry the old origin. Do not convert event points:

```objc
CGFloat pos = ([NSEvent mouseLocation].x - NSMinX([[self window] frame])) / scale;
```

Layout is points, window frames device pixels: divide by GSScaleFactor exactly
once (test at scale != 1).

## Easing

- Keep a linear phase driven by elapsed time, apply smoothstep
  `p*p*(3-2p)` on top (late frames move farther, never faster).
- Exponential smoothing jumps on the first frame.
- Clamp and snap at target so redraw stops.
- Ease the amount; position follows the pointer exactly (lag feels sluggish).

## Per-frame work

- One setter for size and frame (`setMagnifiedIconSize:frame:`), not two that
  each re-run `-tile`.
- No tracking rect/tooltip churn while running; remove, restore at rest.
- Skip layout when fraction and position unchanged.
- Container repaints all (GNUstep does not invalidate vacated subview area,
  else trails). If costly, invalidate union of old and new frames per subview.
- `compositeToPoint:` ignores scaled CTM: use
  `drawInRect:fromRect:operation:fraction:`. FSNode `iconOfSize:` caches from
  48 px base: scale at draw, no per-size cache.

## Proof (isolated session, skill gershwin-ui-testing)

- Regularity: temporary `fprintf(stderr,"TICK %.6f %.4f %.2f\n",now,fraction,pos)`,
  drive with one xdotool process, report median/p95/max gap (~16.6 ms, none
  >25). On installed builds and real Xorg use the perf uprobe method of skill
  gershwin-performance.
- Geometry: `drive_ui --pid <pid> get_full_tree` frames (pixel scans are
  polluted by the cursor).
- Curve: 60 fps ffmpeg trace of one edge (skill gershwin-performance): rising
  then falling deltas = smoothstep, equal = linear, one big = snap; repeated
  frames are capture beat.
- Rest: screenshots before/after a hover cycle identical.
- Idle: `drawRect:` counter stays 0; compare CPU on/off (`/proc/<pid>/stat`
  fields 14+15).
- Xvfb renders on CPU: judge correctness there, feel on a real Xorg by a
  person.

Setting knobs: [preferences.md](preferences.md).

## Hover magnification design rules

- Start on hover only, not on approach (fires while passing by); ease ~200 ms.
- Keep the effect while the pointer is within the grown icon height above the
  bar.
- Clamp the cursor position to the row ends, else icons walk away from a
  pointer approaching along the screen edge.
