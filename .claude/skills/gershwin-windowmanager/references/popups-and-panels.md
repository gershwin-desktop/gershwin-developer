# Transient pop-ups and utility panels

## Anchored pop-up window

For Dock stacks, pickers and the like. Worked example:
`gershwin-workspace/Workspace/Desktop/Dock/DockStack.m`.

- Borderless `NSWindow` subclass: `canBecomeKeyWindow` YES,
  `canBecomeMainWindow` NO, `NSPopUpMenuWindowLevel`,
  `setReleasedWhenClosed: NO`, `setAcceptsMouseMovedEvents: YES` for hover.
- `setContentSize:` takes points, `setFrameOrigin:` screen pixels. Anchor:
  `[[v window] convertRectToScreen: [v convertRect: [v bounds] toView: nil]]`,
  multiply point offsets by `userSpaceScaleFactor`, clamp to
  `[[win screen] frame]` / `visibleFrame` (pixels).
- Shown from inside another view's mouse handling it can be mapped yet never
  drawn: call `[window display]` right after `makeKeyAndOrderFront:`.
- Non-rectangular outline: `restrictWindow:toImage:` with
  `FSNShapeableImage()` ([shaped-drag-windows.md](shaped-drag-windows.md)).
- Fit content to the room between anchor and screen edge before sizing, or
  clamping pushes it over the menu bar.

## Closing it

The WM gives no keyboard focus to pop-up-level windows, so
`NSWindowDidResignKeyNotification` never fires. Use:

- `sendEvent:` hooks in the app's window classes (desktop, Dock) that forward
  every event; a mouse down outside the pop-up closes it. GNUstep has no local
  event monitor API, so an app-wide hook needs an NSApplication subclass.
- Ignore a press on the pop-up's own anchor (walk up from `hitTest:`): the
  mouse up toggles it, and closing on press would reopen on release.
- `NSWindowDidBecomeKeyNotification` (object nil) for other windows and
  `NSApplicationDidResignActiveNotification`.
- Escape via `keyDown:` / `cancelOperation:` works only while truly key.
- From `draggedImage:endedAt:operation:` close with
  `performSelector:afterDelay: 0` (the view is on the stack). Order it out when a
  drag leaves it, so it does not cover drop targets.

## Scroll views inside

Autohiding scrollers with a document about as tall as the visible area can
recurse (`NSScrollView tile` -> `reflectScrolledClipView:` ->
`NSClipView setFrame:`) until stack overflow. Decide
`setHasVerticalScroller:` once from the content size; do not autohide.

## List pop-ups as NSMenu

- `[NSMenu popUpContextMenu:withEvent:forView:]` runs and returns when done.
- Fill submenus lazily in the delegate's `menuNeedsUpdate:`; keep per-menu data
  keyed by `[NSValue valueWithNonretainedObject: menu]`, not in the visible title.
- Items with a still-empty submenu are auto-disabled: `setAutoenablesItems: NO`
  and enable yourself.
- Menus longer than the screen cannot scroll: cap items and add "N more ...".

## First click swallowed in palettes

A click on a non-key window is consumed by activation unless the view under the
pointer returns YES from `-acceptsFirstMouse:`. NSButton and text fields do,
`NSTabView` does not. Subclass it (and any custom view in a palette) wherever the
panel builds one:

```objc
@interface PGSettingsTabView : NSTabView
@end
@implementation PGSettingsTabView
- (BOOL) acceptsFirstMouse: (NSEvent *)event
{
  return YES;
}
@end
```

Test with real events: calling the action directly passes while the live panel is
broken. Put the panel in a NON-key window, post mouseDown and mouseUp (built with
`+mouseEventWithType:...` inside the tab label) through
`-[NSWindow sendEvent:]`, assert the selected tab changed, and see it fail before
adding the override. Open panels with a selection present; panels built only
against an empty selection hide bugs.

## Panel shows its empty state while a document is open

Clicking a utility panel leaves no main document window, so
`[[NSDocumentController sharedDocumentController] currentDocument]` is nil. The
opener passes the document in (`setDocument:`); update on document switch, clear
on close. Never read `currentDocument` in a refresh triggered by a panel event.
