# Hover cursors

## Tool cursor stays over a palette or inspector

- Cause: `-[NSWindow sendEvent:]` (`libs-gui/Source/NSWindow.m`) evaluates
  cursor rects (mouse moved, entered, cursor update) only for the KEY window;
  tracking rects always. Panels with `becomesKeyOnlyIfNeeded` never become
  key, so the canvas's crosshair wins. App cursor code looks correct.
- Fix: the panel's content view owns a tracking rect
  (`_checkTrackingRectangles:` calls `mouseEntered:` regardless of key) and
  sets the cursor. Install it as `contentView` in the shared palette base
  class initializer (find one before editing each panel).

```objc
- (void)resetCursorRects
{ [self addCursorRect: [self bounds] cursor: [NSCursor arrowCursor]]; }
- (void)updateTrackingRect
{
  if (_tag != 0) { [self removeTrackingRect: _tag]; _tag = 0; }
  if ([self window] != nil) {
    _tag = [self addTrackingRect: [self bounds] owner: self
                        userData: NULL assumeInside: NO];
  }
}
- (void)mouseEntered: (NSEvent *)e { [[NSCursor arrowCursor] set]; }
/* call updateTrackingRect from viewDidMoveToWindow and setFrameSize: */
/* dealloc: remove the rect, it does not retain its owner */
```

- The rect is fixed in view coordinates: re-register on resize, window change,
  zoom. GNUstep skips `setFrameSize:` when only `setFrame:` is called: hook
  both.
- `setAcceptsMouseMovedEvents:` not needed (only gates `mouseMoved:`; libs-back
  selects PointerMotionMask unless `ignoreMouse`, `XGServerWindow.m`).
- Canvas side: restore arrow in `mouseExited:` unless a gesture is in flight.

## Other traps (example: Composer CPCursors / CPCursorView)

- A visible tooltip swallows mouse-moved for the window: re-check ~80 ms after
  last move; a view covered by its tooltip polls the pointer (~50 ms).
- A queued cursor-update from the view just left puts the arrow back: same
  delayed re-check.
- Non-key panels: one tracking rect over the visible rect; re-check after move,
  scroll, frame change.
- libs-back `standardcursor:` has no closed hand (arrow) and not-allowed has a
  corner hot spot: ship small PNG cursors with explicit hot spot.
- Drag cursor: push/lock for the gesture, pop on mouse-up, re-evaluate for the
  new position.

## Prove against the X server

Unit tests of a cursor policy cannot see stale rects, wrong window or the key
gate. Read `XFixesGetCursorImage` after warping the pointer on an isolated
display (skill gershwin-ui-testing):
- fingerprint the image and map to names;
- probe points as fractions of the current window size (or cells of a grid
  filling it), window resolved fresh
  each run;
- put the app in state inside the test row (select tool, then sample palette:
  "arrow over palette" passes trivially with no tool);
- a passing `expected_failure` marker must hard fail.

## Scale factor

libs-back `-imagecursor:` compares hot spot with bitmap pixels unscaled;
`-[NSCursor hotSpot]` is points. Tests with literal hot spots pass only at 1.0:

```objc
CGFloat s = [[NSScreen mainScreen] userSpaceScaleFactor];
/* expected = NSMakePoint(x * s, y * s) */
```

Same for any pixel literal (skill gershwin-display-scaling). Green at 1.0 and
red at 1.2 is a bug, not a flake.

## DISPLAY

Shells inherit the desktop's `DISPLAY` and connect silently (unset fails
cleanly). Every X-reaching command, including read-only ones and `drive_ui`
(no display option), gets an explicit `DISPLAY=:<n>`.

## Checklist

1. Window under pointer key? If not, tracking rect.
2. Panel content view owns one, re-registered and removed in dealloc?
3. Checked with a tool active?
4. XFixes probe, not only headless test?
5. Holds at the GSScaleFactor in real use?
