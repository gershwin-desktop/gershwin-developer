# On/off state in menus and toolbars

An invisible setting is a bug. Typical case: a view BOOL (snapping, grid,
magnifier) toggled by menu, toolbar and a bare key in `keyDown:`.

## One observable property

The setter is the only writer (`keyDown:` calls it, never the ivar);
indicators observe with KVO and a private context. A `getter=isX` property is
observed as `@"x"`.

```objc
[view addObserver: self forKeyPath: @"snappingEnabled" options: 0 context: ctx];
```

## Toolbar item (no on/off look exists)

- State = icon + tooltip ("... is on - click to turn it off"). Off icon: same
  glyph with a slash and an SVG `mask` gap (ImageMagick `convert` renders it).
- Keep the label constant (width jumps); Play/Pause excepted.
- In `toolbar:itemForItemIdentifier:willBeInsertedIntoToolbar:` set current
  state on every item; retain only `willInsert == YES` ones (YES also for
  `insertItemWithItemIdentifier:atIndex:`).

## Menu checkmark

Set in validation: `[item setState: on ? NSOnState : NSOffState]`.

Target of a nil-target item (`-[NSApplication _targetForAction:]`): key
window chain, key delegate, `NSApp`, NSApp delegate, main window chain,
`NSDocumentController`. So in document apps the app delegate is often the
validator: forward to the current document's window controller, returning NO
and `NSOffState` if there is none.

## Dead menu items / currentDocument nil

- `currentDocument` = `documentForWindow:[NSApp mainWindow]`, nil unless the
  window has an `NSWindowController`. A controller keeping its window in its
  own ivar without `setWindow:` breaks every app-delegate forwarder (Undo, Cut,
  Paste, toggles) and is never asked to validate.
- Fix: `[self setWindow: w]; [w setReleasedWhenClosed: NO];` in that order
  (`setWindow:` sets YES when a document is attached, which on close releases
  the window, removes the controller and may close the document).
- A `drive_ui menu` item disabled with an app-delegate action = document lookup
  failed, not your validation logic.

## Stale by one

- `performKeyEquivalent:` calls `update` before dispatch: reading right after
  a key equivalent is one toggle behind.
- Toolbar clicks and `keyDown:` post no menu notification.
- Eau pushes state to Menu.app only on `NSMenuDidSendActionNotification` /
  `NSMenuDidEndTrackingNotification` (`_pushMenuEnabledStates`, recursive
  `update`); Menu.app pulls via `validateMenuStateForWindow:`
  (`refreshMenuStateForWindow`).
- The bar is right when opened; never fake menu notifications to "fix" it.

## Headless tests (skills gnustep-testing, gershwin-ui-testing)

- Property/view tests need no display (`keyEventWithType:`, `windowNumber: 0`).
- Anything creating `NSToolbarItem` needs a display (fonts):
  `[NSApplication sharedApplication]` on a private Xvfb.
- Uninstalled tools load icons from `Resources/<toolname>` next to `obj/`:
  `<tool>_HAS_RESOURCE_BUNDLE = yes`,
  `<tool>_RESOURCE_FILES = ../../Resources/Icons`; gitignore
  `Tests/*/Resources/`.
- Assert `item.image == [controller toolbarIconNamed: @"snap-off"]` and tooltip
  (private methods via test category).
- Cover action method, property setter and synthesized key in one tool.

## Live checks

- DriveUI cannot see toolbars (frame view): use `drive_ui capture` cropped to
  the strip, before/after.
- `drive_ui menu` shows stored state (lags): drive, then read again.
- Shared uitest session busy: own Xvfb (`uitest-session.sh` begins by killing
  all the test user's processes).
- Second app copy exits silently: `-NSUseRunningCopy NO`.

## Teardown crashes on window close

- Remove KVO observer before releasing the observed view.
- `[window setToolbar: nil]` before release: otherwise `-[NSWindow dealloc]`
  tears it down via `GSValidationCenter`, which retains the half-dead window in
  an autoreleased array.
- Clear every delegate back pointer (split view): a surviving NSSplitView sends
  `splitView:resizeSubviewsWithOldSize:` to the freed controller; `objc_msgSend_fpret` (from `dividerThickness`) means
  message to freed object, not a float bug.
- Test must `setFrame:display:` after release, drain the pool inside the
  captured section, run with `NSZombieEnabled`, require zero zombie lines.
