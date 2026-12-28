# State that changes behind your back

Selection gone before Copy, wrong cursor, click not raising, dialog buried. Do not reason about who does it: trap the mutator and print its caller (`scripts/who-calls.gdb`), then read the state once (`scripts/read-string-method.gdb`).

## Data handlers clearing view state

A handler for incoming data (Terminal reading the pty, called on every echoed key or prompt redraw) must not clear view state such as the selection wholesale. Invalidate only from the primitives that move the reference point (vertical scroll, after their no-op guards). Verify: trap shows zero hits during idle blinking and typing, and a real scroll still clears. Test in-process by including the view's .m, with a pipe standing in for the pty. Live proof in an isolated slot: drag-select with `xdotool mousemove X Y mousedown 1 mousemove X2 Y mouseup 1` (short sleeps between), trap the mutator while blinking and typing, then `drive_ui --pid <pid> menu_select "Edit/Copy"` and read the pasteboard. To check stacking use `xdotool search --name <title>` and `windowactivate --sync`.

## Cursor rects

`NSTextView -resetCursorRects` covers its visible rect with an I-beam, the deepest view's rect wins, and cursor rects only update while the window is key, so a parent's arrow rect over a resize grip never shows. Fix: one grip-rect method shared by `-hitTest:` (return self inside it, the text scroll view reaches into the corner) and a tracking rect (`addTrackingRect:owner:userData:assumeInside:`, re-added in `viewDidMoveToWindow`/`setFrameSize:`, removed in `dealloc` since it does not retain its owner); set the cursor in `mouseEntered:`/`mouseExited:`. Tracking rects fire even when not key.

## Clicks do not raise a borderless window

AppKit does not raise on click and the WM's titlebar logic does not apply (e.g. all at `NSFloatingWindowLevel`). Override `-sendEvent:` to call `makeKeyAndOrderFront:` on `NSLeftMouseDown` before `[super sendEvent:]` (covers titlebar, grip and content).

## The window manager re-stacks siblings

If the client raises but the stack is still wrong (`xwininfo -root -tree`, listed topmost first), suspect the WM re-raising all UTILITY/transient windows of an app by iterating a dictionary, on every restack: a clicked note stays behind, or a DIALOG with `_NET_WM_STATE_MODAL` ends up under its own app's UTILITY panel. Rule: never let dictionary or set enumeration decide z-order; use the server's order (`xcb_query_tree`), raise the requested window last among plain windows, then modals, and read `_NET_WM_STATE` live. Check every loop that restacks (one may run on every restack, not only on raise requests). In gershwin-windowmanager: `-restackDockWindowsAbove` (XCBConnection.m) takes candidates keyed by window id, orders them via `-currentStackingOrderForWindowIds:` (ids that are not root children are appended, never dropped) and `URSUtilityRestackOrder`, reads modality with `-[EWMHService windowDeclaresModalState:]`; test `gnustep-tests test-utilityrestack`. See gershwin-windowmanager.

Reproduce without the app: `scripts/utility-siblings-probe.c` (three same-pid windows; `./p 1` raises the first) and `scripts/modal-under-utility-probe.c` (modal dialog then panel; panel asks to be raised, must not bury the dialog). Build `cc -O1 -o p <file>.c -lxcb`, run with `DISPLAY=<test display>`. The probes use `_NET_WM_WINDOW_TYPE_NOTIFICATION` because the WM classifies it undecorated on its own, in the same transient set as UTILITY.
