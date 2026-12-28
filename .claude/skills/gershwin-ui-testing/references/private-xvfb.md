# One app on a private Xvfb

```sh
Xvfb :180 -screen 0 1280x1024x24 & echo $!        # keep the pid
until DISPLAY=:180 xdpyinfo >/dev/null 2>&1; do sleep 0.2; done
DISPLAY=:180 <App> -NSUseRunningCopy NO &
```

- Kill app and Xvfb by the pids you started.
- For scale 1.5 use 2560x1600, or large windows are clamped to the screen.
- For a pointer-driven test run the app as a test user when it could replace a
  live instance (session apps always).

## Without a window manager

- The first click into a window only activates it and is swallowed.
- The grow box cannot be dragged: `xdotool windowsize <wid> W H` (real
  ConfigureNotify, the app's `-setFrame:` path), in several steps for a drag.
- Wheel: `xdotool click 4`/`5` over the widget, or
  `drive_ui --pid P scroll <id> up N`.
- Window positions can differ by some pixels between launches: take pointer
  coordinates from a fresh capture.
- Overlapping windows leave repaint artifacts: judge layout numerically.
- Cannot be verified: WM placement, key window/focus changes, titlebar
  heights, utility panel offsets, "jumping" palettes, performance,
  compositing. Say so in the report.
- Menu items may stay disabled with the built-in theme because NSApp never
  gets a key window.
- Theme: Eau can hang waiting for a menu server; `-GSTheme GNUstep` avoids it
  but can crash apps that call Eau-only category methods (for example
  `isEnabled` on NSTabViewItem). Prefer Eau when the app launches with it.
- Print to PNG comes out all black on Xvfb: export through PDF.

## Ask instead of looking

If the project has an ask tool (Renaissance `tools/ren-ask <App> --pid PID
"<question>"`), it returns frames, tool, selection, menu enabled, caret and
zoom as text; then `xdotool mousemove X Y click 1`. Screenshot only the region
in question.

Toggle before/after: open a fixture, set the state through the menu or ask
verb, export PDF/PNG through the app, compare with the other state.

Palette jumps need a slot with a WM: `tools/ren-nojump watch --display :<n>
--pid PID` compares each window's first viewable and final position;
`ren-nojump scenario --app <App> --binary PATH --display :<n> --slot-user
uitest<n>` runs launch/open/move/reset (project test:
`<App>/Tests/live/no_jump.py`).

## Probe window for a custom view

When a view (graph, canvas, handles) cannot be shown, compile a probe with the
same nesting as the real UI, whose delegate prints every change and which
prints handle positions in window content pixels from the top left.

```sh
clang $(gnustep-config --objc-flags) -I<src> main.m <src>/TheView.m \
  -o probe $(gnustep-config --gui-libs)
DISPLAY=:<n> ./probe > probe.out &
```

- Keep the window in an ivar/property (under ARC a local is released and no
  window appears). Use `-NSUseRunningCopy NO` if the app name is registered.
- To test a real class, link the built framework (verify via `/proc/<pid>/maps`),
  host the view in the same container (NSScrollView, or panel plus controller
  with its collaborators stubbed).
- `xdotool search --name` also returns frames: take the id whose `xwininfo`
  size equals the content size, add the handle offset to its absolute origin,
  and drag slowly:

```sh
xdotool mousemove $X $Y sleep 0.3 mousedown 1 sleep 0.2 \
        mousemove $X $((Y-10)) sleep 0.2 mousemove $X $((Y-40)) sleep 0.3 mouseup 1
```

Assert on the delegate output. libs-gui sends `mouseDragged:` to the view that
got the mouse-down, so if the probe drags, the bug is in the controller (for
example a mode that disables the view).
