# Compositor window effects

All in `gershwin-windowmanager/WindowManager/`.

## Pick the hook

| Need | Hook | Example |
|---|---|---|
| Short effect on one window, then done | `id<URSWindowEffect>` + `-[URSCompositingManager playEffect:onWindow:]` | `URSAttentionHopEffect` |
| Mode showing many windows elsewhere until closed | `id<URSWindowPresentation>` + `-setPresentation:` / `-presentationChanged` | `URSOverviewController`, `URSWindowFlowController` |
| Slide in or out from behind something, also after unmap | effect + `-clipRectForWindowRect:` + `-setKeepsContentAfterUnmap:forWindow:` | `URSSheetSlideEffect` |
| Bend a window | `id<URSWindowDeformation>` | `URSWobblyModel` |

- `URSWindowEffect`: `duration`, `-paintRectAtProgress:forWindowRect:`,
  `-reachOfWindowRect:` (every rect it may paint; damaged with shadow padding
  each frame). Rects are root pixels, y down, borders included, as NSRect.
  Plain Foundation object.
- `URSWindowPresentation`: `-getPaintRect:forWindow:windowRect:` (NO = paint
  normally), `-backdropDimming` (one veil just below the lowest presented window,
  so the desktop dims and menu bar and Dock stay bright), `-isAnimating`
  (repaint every frame), optional `-paintOrderForWindows:` (frame ids bottom to
  top in, paint order out, so a chosen window can paint in front) and
  `-presentationWasReplaced`. While installed every repair is FULL SCREEN (damage
  arrives at real rects, pictures are elsewhere): fine for a mode, not for an
  effect.
- The key is the frame id (`[frame window]`, a root child).

## How the compositor applies them

- `playEffect:onWindow:` refuses windows in a real animation (birth, restore,
  minimize); an effect may cut short a running effect only if it answers YES to
  `-replacesRunningEffect` (otherwise a repeated hop restarts itself). It sets
  `cw.effect` and `animating` and counts `activeAnimations`; a real animation
  clears `cw.effect`; `finishAnimationForWindow:` clears it; `unmapWindow:`
  finishes an effect at once, or the last picture of a gone window stays.
- `paintWindow:...presentedRect:`: a presented rect beats any animation;
  else `cw.effect` gives the destination. Scale transform for `animating ||
  presented`, fade only for real animations.
- Shadows are skipped during real animations, but kept and scaled for
  effects and presentations (the live-resize branch `resizeState ||
  repositioned`; expected size = paint size + `gaussianSize`), placed at the
  paint rect.
- A shadow made for another size is painted in nine slices
  (`compositeShadowSlices:`: corners as is, edges stretched along their length,
  middle skipped, window rect clipped out unless it has a cutout). Never scale a
  whole shadow: the blur rim (`gaussianSize`) scales too and it turns faint.
- `animationUnionRect:` returns the effect's reach; reuse it, do not duplicate.
- The timer runs while `needsAnimationFrames` (active animations or an animating
  presentation).

## Cost of a live resize

The titlebar dominates, not the shadow. Keep these properties:

- Expose must not re-render a titlebar whose pixmap is current:
  `+[URSThemeIntegration titlebar:isCurrentForFrame:active:]` (size last drawn,
  `XCBTitleBar.themedSize`, and active state).
- `renderImageOfSize:` rounds widths up to 256 px steps and reuses images: every
  `-lockFocus` on a new NSImage creates a hidden X window that the compositor
  then looks up (round trips) on destroy. Callers clear and read only their part.

## Controllers for modes

- Settings: `registerDefaults:` in `+initialize`, `extern NSString * const` keys
  in the header, documented under "Settings" in `WindowManager/README.md`,
  domain `WindowManager`. Read per use if it should act live, at set-up if it
  grabs keys.
- Keys: keycode to keysym from `xcb_get_keyboard_mapping`, `XStringToKeysym`
  (`<X11/Xlib.h>` coexists with xcb headers, `-lX11` linked), grab with the lock
  masks 0, Lock, Mod2, Lock|Mod2.
- While open: `xcb_grab_pointer` and `xcb_grab_keyboard` on root; check both
  replies and refuse to open if either fails.
- Intercept in `URSHybridEventHandler processXCBEvent:` (button and key events)
  and `processMotionEvent:` (the single motion dispatch); YES = consumed.
- Activate a picked window with `-[URSFocusManager activateFrame:]`, after
  checking `[connection windowForXCBId:[frame window]] == frame`.
- Hot corner: poll `xcb_query_pointer` at 10 Hz (corner windows would need
  restacking forever), ignore while a button is down, re-arm after leaving.
- Transitions: `from + (to - from) * ease(t)` from a start time; a reversal
  starts from current progress; a one-shot timer ends it and uninstalls at 0.
- Polling the server inside the run loop (e.g. `xcb_query_keymap`) can pull
  events into XCB's queue where the run loop never wakes for them: hand queued
  events to `processAvailableXCBEvents` after each poll (gershwin-performance).

## Labels drawn by the WM

- Borderless NSWindow at `NSPopUpMenuWindowLevel + 10`,
  `setIgnoresMouseEvents: YES`; frames in device pixels, y up
  (`screenHeight - top - h`); point sizes times `userSpaceScaleFactor`.
- Clear with `NSRectFillUsingOperation(bounds, NSCompositeClear)`, not a clear
  color fill.
- The compositor shadows it as a rectangle, showing light notches at rounded
  corners: `setShadowCornerRadius:forWindow:` with the X id from
  `[GSCurrentServer() windowDevice: [self windowNumber]]`
  (`<GNUstepGUI/GSDisplayServer.h>`), or `setSkipShadowForWindow:`.
- The first show waits for first damage; reuse one label window.

## Geometry tests

Foundation-only class, test in `test-<name>/` that `#include`s the `.m`
(preamble: `-I../WindowManager`, `GNUSTEP_INSTALLATION_DOMAIN = SYSTEM`); commit
GNUmakefile, preamble, TestInfo and test. Assert rules (inside the area, no
overlap, aspect kept, never enlarged, left stays left), not coordinates, and
check the assertions discriminate by breaking a constant once.

## Verify and traps

Build-tree WM in a slot, fixtures with `xmessage -title T -geometry WxH+X+Y`,
drive with `xdotool key F9` / `mousemove` / `click 1`, `import -window root`,
then [animation-measurement.md](animation-measurement.md).

- A WM killed with SIGTERM can hang (signal handler, NSApp terminate, a
  distributed-object call in the theme, Xlib lock); two WMs then run. Check
  `kill -0 $PID`, then `kill -9`.
- `pkill -f <pattern>` from a script containing the pattern kills the script.
- A bare `wait` also waits for background fixtures: `wait $FFMPEG_PID`.
