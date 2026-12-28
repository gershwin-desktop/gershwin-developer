# Windows that belong to another window

Popovers, drawers and sheets move, wobble, stack and cast their shadow with
their parent. Sheet animation and focus details are in the gershwin-compositor
skill.

## Split across repositories

| Repo | Part | Popover example |
|---|---|---|
| gershwin-eau-theme `Behaviors/` (GershwinBehaviors.bundle, works with any theme) | behavior: placement, closing, keys, X properties | `NSPopover+GB.m`, `GBPopover*.[hm]`, `GSDisplayServer+GB.m` (role and shape path on order-in), `GBSheetX11.m` (role names) |
| gershwin-eau-theme root (Eau.theme) | look only, via optional hooks | `Eau+Popover.m`, metrics in `AppearanceMetrics.h`, hook header `Behaviors/GBThemeHooks+Popover.h` |
| gershwin-windowmanager | moves, wobbles, stacks, shapes the shadow | `URSPopoverController`, `URSWindowRole`, controller list in `URSHybridEventHandler.m`, `POPOVERS.md` |

Behaviors must not import Eau headers. Eau imports `Behaviors/GBThemeHooks+*.h`
and header-only helpers (`GBPopoverOutline.h`), so theme and behavior draw the
same outline without linking each other.

## Client contract (before the first map)

- `WM_TRANSIENT_FOR` = parent client window: call
  `[panel setParentWindow: parentWindow]` before the first order-in (libs-gui
  forwards it to the server).
- `WM_WINDOW_ROLE` = `sheet` | `drawer` | `popover`. `GBAttachedRoleOfWindow()`
  in `GSDisplayServer+GB.m` decides per window on every order-in; add new roles
  there and to the list of own roles in `GBX11ClearAttachedRole`. Remove the role
  when the window is reused as an ordinary dialog.
- `_WM_SHAPE_PATH` = the outline (format in `SHAPES.md`: int32 version 1,
  move/line/curve/close commands, points as 16.16 `fx, ox, fy, oy`, pixels, y
  DOWN from the top left). Fixed pixel offsets (`fx = fy = 0`) are fine if the
  client rewrites the property whenever size or outline changes. Convert an
  `NSBezierPath` by walking `elementAtIndex:associatedPoints:` and flipping y
  (`GBPopoverShapePath()`).
- The WM reads an attached window's outline once at attach
  (`applyOutlineOfWindow:`). If the outline changes (popover arrow), the
  controller re-reads it in `sizeOfWindow:forRequest:currentSize:` and the client
  writes the property BEFORE `setFrame:` (the configure request triggers the
  re-read).
- Without role and shape path the compositor draws a rectangular shadow around
  the whole X window: the "gray box / extra shadow" symptom.

## A new attachment kind in the WM

Subclass `URSAttachmentController` (see `URSDrawerController`): `role`,
`stacksAboveParent`, `takesParentFocus`, `slidesWindow:`,
`prepareAttachmentOfWindow:rect:parentFrame:parentContent:` (read the offset from
the rect the client mapped), `sizeOfWindow:forRequest:currentSize:`,
`rectForWindow:...` (parent frame origin plus offset),
`forgetAttachmentOfWindow:`. Register it in `self.attachmentControllers`. Wobble
and following the parent come from the base class. Accept client positions only
while no drag or resize is active (`[connection dragState]`, `resizeState`):
during a drag the client computes from a parent position one round trip old.

## NSPopover in libs-gui is unusable as shipped

Dark square panel beside the rect, no arrow, never closes by itself,
`setContentViewController:` raises for a code-built controller (looks for a nib
named after the class), `_realPanel` released on close but kept (crash on second
show), `windowShouldClose` calls an unimplemented delegate method. Behaviors
replaces `showRelativeToRect:ofView:preferredEdge:` completely (state in an
associated object, own panel, `_shown` set through the ivar) and chains
`close`, `performClose:`, `setContentViewController:` to the originals. When
storing into libs-gui ivars from ARC code, `objc_retain` the new value and
`objc_release` the old: libs-gui is manual retain/release.

Cocoa semantics to keep: `preferredEdge` is in the positioning view's
coordinates, so on a flipped view (a GNUstep NSButton is flipped) `NSMaxYEdge`
is BELOW. Transient closes when the popover panel resigns key or the app
deactivates; semitransient when its parent becomes key. Also: one popover per
control, and a second click on the opening control closes it (a transient one
closes on that click's mouse-down, so remember "closed by a click inside the
anchor" and skip the reopen on mouse-up).

## Verification traps

- A bare Xvfb or test slot may not paint windows opened after launch (mapped, on
  top, `xwd -id` correct, `xwd -root` not). Do not chase the feature code;
  confirm on a real desktop. A test app can load build-tree theme and bundle
  without installing: `-GSTheme <abs>/Eau.theme -GSAppKitUserBundles
  '("<abs>/Behaviors/GershwinBehaviors.bundle")'`.
- Without a compositor, shape with `restrictWindow:toImage:` (see
  [shaped-drag-windows.md](shaped-drag-windows.md)). With one, the window must
  also be non-opaque with a clear background, or gray fills the rectangle.
- Popovers shown from `applicationDidFinishLaunching:` in a test app end up under
  the main window (the app raises its windows after launch); open them by click.
- Swapping the running WM: install to SYSTEM; the new binary takes over when
  started. Under `gershwin-session`, killing only the WM's pid restarts the
  installed binary. Check which one runs with `strings /proc/<pid>/exe` (Linux).
  Ask before restarting the WM of a session in use.
- Replacing Eau or Behaviors while apps run: stage with
  `gmake install DESTDIR=<stage>`, then `mv` the old bundle aside, `mv` the new
  one in and remove the old directory (new inodes). Never `cp` or `tar` over a
  loaded bundle. A running app keeps the theme it started with.
