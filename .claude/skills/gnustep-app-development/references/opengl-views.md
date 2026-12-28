# NSOpenGLView on X11 (libs-back)

It is an X subwindow (`XGXSubWindow`, `libs-back/Source/x11/XGGLContext.m`)
over the view rect, not composited into the backing store. Everything below
follows. Example view: ItemFlow cover carousel.

## Window never appears at GSScaleFactor != 1

- Cause: stock libs-back refuses views that are `isRotatedOrScaledFromBase`;
  `openGLContext` (attaches lazily) and `_lockFocusInContext:` raise, aborting
  `applicationWillFinishLaunching:`/`makeKeyAndOrderFront:` (DriveUI shows the
  window hidden=1).
- Diagnose: log (`$HOME/Library/Logs/<App>.log` from desktop) "Problem posting
  ... GL Context has no view attached"; gdb `break objc_exception_throw` shows
  `XGXSubWindow initWithView:visualinfo:`. Error text "Cannot attach an
  Xwindow to a view that is rotated or scaled".
- Fix: `/Developer/Library/Patches/libs-back/gl-subwindow-scaled-window.patch`
  (places by base coordinates in device pixels, minus content base origin when
  WM decorates; refuses only rotation).
- Viewport in pixels: size of `[self convertRect:[self bounds] toView:nil]`,
  else scene is off center, lower left.
- Regression: `Player/Tests/player_scaled.uitest` (`-GSScaleFactor 1.1`).

## Hidden but still covering

`setHidden:YES` does not unmap (libs-back has no unmap). Park with frame
`NSMakeRect(-2,-2,1,1)`, restore when visible. Never put views (spinners,
labels) over a GL view.

## Does not follow its frame

It moves only after it has drawn (`prepared`), and not when only the window
resized (full screen). After a frame change:

```objc
NSOpenGLContext *gl = [glView openGLContext];
if ([gl view] == glView) {   // else no subwindow: makeCurrentContext raises
  [gl makeCurrentContext];
  [glView update];
  [glView reshape];
}
[glView setNeedsDisplay:YES];
```

Do not touch the context during window construction (may raise).

## Black flashes on live resize

- Cause: subwindow has `background_pixel = 0`; the server paints black on each
  `XMoveResizeWindow` before any client draw (drawing in `-reshape` cannot
  help).
- Fix: background None. libs-back gives no handle: list window children with
  `XQueryTree` on `[window windowRef]` (display `serverDevice`) before and
  after the context attaches (`setView:` if needed), then
  `XSetWindowBackgroundPixmap(..., None)` on the new child; `-lX11`
  (`-[ItemFlowView openGLContext]`).
- Prove first: an Xlib tool setting None on all client children (from
  `xwininfo -root -tree`) removes the black frames.

## Blank after minimize/restore or hide/unhide

- Cause: GL picture is not in the backing store and remap never redraws.
  Reproduce with playback paused (track changes mask it).
- Fix: in `viewDidMoveToWindow` observe
  `NSWindowDidDeminiaturizeNotification` (object window) and
  `NSApplicationDidUnhideNotification`; `setNeedsDisplay:YES`.
- Deminiaturize is posted only if libs-back saw `WM_STATE` Iconic AND
  `_NET_WM_STATE_HIDDEN` at the `WM_STATE` PropertyNotify
  (`XGServerEvent.m`): the WM must update `_NET_WM_STATE` first
  (`setIconicState`/`setNormalState`, gershwin-windowmanager). Check
  `xprop -id <id> WM_STATE _NET_WM_STATE`; gdb
  `dprintf -[NSWindow miniaturize:]`.
- Test: click the minimize button, `xdotool windowactivate <id>`, screenshot
  each (busy wallpaper).

## Measuring resize smoothness (isolated session `:$N`, skill gershwin-ui-testing)

```sh
ffmpeg -loglevel error -f x11grab -framerate 30 -video_size 800x600 \
  -i :$N -t 4.5 rec_%03d.png &
sleep 0.5; DISPLAY=:$N xdotool $(cat drag.txt); wait
```

- `drag.txt`: one xdotool command (`mousemove X Y sleep 0.3 mousedown 1`, ~120
  `mousemove .. sleep 0.016` sine steps, `mouseup 1`) on the frame corner
  `x+w-4, y+h-4` from `xwininfo -root -tree`.
- Recompute the corner each run (app saves its frame) and reset saved
  defaults; confirm a real drag with dprintf counts
  (`-[NSWindow _processResizeEvent]`, `XMoveResizeWindow`, ~80 each).
- Wait for real content (network): require dark background plus mid-gray
  cover pixels, "not black" passes on white loading.
- Bad frame: crop inside the view, max luminance < 25
  (`convert('L').crop().getextrema()`); also `montage -tile 4x5`.
- Flashes are intermittent: 3-4 runs per build, A/B via `LD_LIBRARY_PATH`, also
  at the GSScaleFactor in real use. Unknown windows in frames = display in use;
  take another.

## Testing uninstalled

libs-back bundle: copy to the test user's
`$HOME/Library/Bundles/libgnustep-backtest-032.bundle` (version suffix must
match installed backend), run `-GSBackend backtest`. Framework:
`LD_LIBRARY_PATH` to `X.framework/Versions/Current` after GNUstep.sh; check
`/proc/<pid>/maps`.
