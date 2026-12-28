# Tests needing the real theme or real events

Some bugs show only through full AppKit dispatch with the theme loaded (`+load` swizzles, key equivalents, modal panels).

- Load the built theme: `./obj/t_Foo -GSTheme /abs/path/Eau.theme`; assert `[[GSTheme theme] name]` first. Do not also link the theme's `.m` files (`+load` would run twice). Reach theme classes with `NSClassFromString` and ivars with `object_getIvar`, importing only headers.
- Send keys through `[NSApp sendEvent:]` with `+[NSEvent keyEventWithType:...windowNumber:]` so the window's `performKeyEquivalent:` pass runs. A modal panel needs `[NSApp beginModalSessionForWindow:]` to count as modal.
- A GUI test needs a display: your own isolated slot (gershwin-ui-testing), run as that slot's user from a world-readable copy (`/tmp/<dir>` mode 1777), or a bare `Xvfb :N` if no window manager is needed (pointer-only). A bare Xvfb started as another user is unreachable once the slot's session owns the display.

## Event-tracking loops (e.g. `NSMenuView -_trackWithEvent:startingMenuView:`)

- Position the real pointer with `[GSCurrentServer() setMouseLocation: p onScreen: 0]` (the loop reads `mouseLocationOutsideOfEventStream`, not event locations).
- Queue two `NSLeftMouseUp` with `postEvent:atStart:NO` (the first only arms the finish), then call the loop. Replace the method IMP via `method_setImplementation` with a recorder that runs the original for the start view only and records any other receiver, returning at once: shows the hand-over without nested loops. Drain the queue between cases. Always include a control case that passed before the fix so a wrong pointer position cannot fake a RED.
- **Whole loop** (when the bug needs state the loop builds, e.g. `justAttachedNewSubmenu`): call `-mouseDown:` (it starts the periodic events that make the loop re-read the pointer) and act from an `NSTimer` in `NSEventTrackingRunLoopMode`, one step per firing: fire 1 warps, fire 2 posts `NSLeftMouseUp`. Warp and release must be separated by run loop turns; blocking in the callback stalls the loop. Record results with the item's target/action; assert nil for "nothing ran".
- A non-transient menu finishes on the first release; a transient one (`popUpContextMenu:` with menu-transient.patch) needs a second, as does a submenu entered on the very item then clicked. A test hanging there is the test's fault. Guard with `signal(SIGALRM, handler); alarm(20)`, the handler printing `Failed test:` and `_exit(1)`.
- A/B against the unfixed library: build the tree with the patch reversed, point `LD_LIBRARY_PATH` at a directory holding it under its SONAME (`libgnustep-gui.so.<version>`), then restore and rebuild. Run `gnustep-tests <dir>` both ways and paste both.
- xdotool keys often do not reach a modal `NSRunAlertPanel` in the isolated session (clicks do): prove key handling in-process and let the user confirm on the real desktop.
