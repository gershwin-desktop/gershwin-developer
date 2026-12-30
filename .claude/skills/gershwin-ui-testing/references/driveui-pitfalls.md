# Driving pitfalls

## Clicks that do nothing

`click` can exit 0 with no effect. Causes:

- Widget off screen (an 800x600 Xvfb is smaller than many windows): compare
  `screen_frame` with `xdotool getdisplaygeometry`; drive via menu and judge
  layout from frames.
- `screen_frame` offset from reality after the WM moved the window: then every
  click hits the wrong widget. When tree and capture disagree, the capture is
  ground truth; click with xdotool and verify each effect (a stray click can
  start a destructive toolbar action). Check the real frame with
  `xwininfo` against `screen_height - (y + h)`.
- Some buttons in secondary windows react only to
  `xdotool mousemove X Y mousedown 1 mouseup 1`.
- Without a WM the first click only activates.
- For a destructive action read the target back first (info field, sheet text
  in the tree under the alert panel) and click the confirm button by id.

## Keys

- Keys go to the X focus window, not to `--pid`. Before key actions check
  `xdotool getwindowpid $(xdotool getwindowfocus)` equals the target.
- `press key "Cmd+X"` is `.uitest` syntax only; the CLI takes `chord control x`
  / `chord alt x`, or `menu_select "Edit/Cut"` to test the action.
- Command is the physical left Alt: Command-A is `alt+a`; `ctrl+a` silently
  does nothing, and a Select All that never ran looks like one that selected
  little. Prefer menus over synthesized equivalents.
- A compound chord can release the modifier before the letter:
  `xdotool keydown alt; xdotool key x; xdotool keyup alt`.
- Arrow keys go to whatever has focus (often a sidebar table) and silently
  change selection. Never drive popups with keys before destructive actions.
- libs-gui offers every KeyDown to the key window's and main menu's
  `performKeyEquivalent:` before the first responder, with no Command check: a
  menu item with a bare key (mask 0) fires while typing into text fields, and
  menu equivalents shadow a view's `-keyDown:`. For duplicate shortcuts, an
  uppercase equivalent means Cmd+Shift, yet the readable `menu` column shows
  "Cmd+S": compare the raw key column.

## Menus

- `menu_select` on a disabled item does nothing and may exit 0: check the
  enabled column of `drive_ui menu`.
- The enabled column can be stale (the app did not update the submenu), and
  then `menu_select` says "not found" while `menu_invoke` by index performs
  it. That is a real app bug: the global menu bar drops actions for items it
  believes disabled. Fix:
  `for (item in [[NSApp mainMenu] itemArray]) [[item submenu] update];`.
- `menu_select` can fail on a listed item (trailing ellipsis, spaces): use
  `menu_invoke` or the key equivalent.
- Localized apps rename menus and buttons (German "Ok", not "OK"): match
  case-insensitively and pass titles as variables.

## Popups and context menus

```sh
xdotool mousemove $X $Y mousedown 1; sleep 1       # popup opens on press
import -window root shot.png                       # read item positions
xdotool mousemove $X $ITEM_Y; sleep 0.5; xdotool mouseup 1
drive_ui --pid $P get_full_tree | awk -F'\t' '$2=="NSPopUpButton"{print $3}'
```

- The open popup places the CURRENT item over the button, so item positions
  change with the selection: capture every time. It may open up or down.
  Grayed items are not selectable.
- Context menus: the first right click into an inactive window only activates;
  a second one closes an open menu. Use
  `mousemove X Y sleep 0.3 mousedown 3 sleep 0.3 mouseup 3`, capture, then pick
  with `mousedown 1 sleep 0.2 mouseup 1`. Enter submenus in small steps
  (~30 px, sleep 0.1). To force a submenu to open leftwards over its parent,
  open a three-level menu about 250 px from the right screen edge.

## Custom drawn views

Maps and graphs have no subwidgets: compute positions from the view's frame and
the app's geometry rules, drag with sleeps
(`mousedown 1 sleep 0.2 mousemove X2 Y sleep 0.3 mouseup 1`).

## Effects outside the widget tree

The tree proves widget state, not what reaches the display. Read the real X
cursor with XFixes, pixels with a capture. A correct decision in the app can
still fail silently in the conversion to X.

## Opening, closing, choosing

- Go To Folder in Filer: `chord alt shift g`, then type into the
  `GWCompletionEditor` and `press`.
- Open a folder in a RUNNING Filer over DO (check the name exists in
  `/tmp/GNUstepSecure<uid>/NSMessagePort/names`, base64 file names):

```objc
id p = [NSConnection rootProxyForConnectionWithRegisteredName: @"Workspace"
                                                         host: @""];
[p setProtocolForProxy: @protocol(GSAppListener)];
[p application: nil openFile: @"/usr/share/man/man1"];
```

  Not `-[NSWorkspace selectFile:inFileViewerRootedAtPath:]` (launches
  Filer, which replaces the running one) and not `gopen <dir>` (folders
  get an "Open with" panel).
- Never `xdotool windowclose`: it destroys or unmaps the X window without the
  app knowing; the NSWindow stays in an impossible state (and the app may stop
  opening windows). Close through the app: `xdotool windowactivate --sync`,
  `menu_select "File/Close Window"`, wait until the id leaves
  `_NET_CLIENT_LIST`; one window at a time. Without a key window, call
  `performClose:` from gdb (own slot only).
- NSOpenPanel: typing a full path only works with a libs-gui that has
  `nsopenpanel-typed-path.patch`. Independent of that: start the app with
  `-NSDefaultOpenDirectory <dir>` holding only that file, click the first row
  of the rightmost `NSMatrix` (about `x + 40`, `H - (y + h) + 7`, rows ~15 px),
  then OK. The panel is reused and stays in the tree, so
  `wait_until --not-exists` on OK times out: check the effect. To type into the
  `NSForm`, click inside its cell (about +60 from its left) first.
- Filer draws its Dock and its folder views as one view each. Single icons are
  in the tree as `DUIIcon` rows, from the view's `-accessibilityChildren`:
  only those in sight, by the name as shown, with ids `element:...`.

## Reading state with gdb

`scripts/objc-oneshot-read.gdb` attaches, calls getters through
`objc_msgSend`, prints, detaches. Run as the slot user under `timeout 20`,
never on `:0`. A singleton BOOL needs one `-ex` (cast to `char`, or garbage
in the upper bytes):

```sh
sudo timeout 60 gdb -p $P -batch -ex 'set confirm off' -ex 'p (int)((char(*)(void*,void*))objc_msgSend)((void*)((void*(*)(void*,void*))objc_msgSend)((void*)objc_getClass("ActionSearchController"), (void*)sel_registerName("sharedController")), (void*)sel_registerName("isSearchVisible"))' 2>&1 | grep '^\$'
```

A getter that makes X calls can block if the stopped thread held the Xlib
lock.

## Doubled or bold text in captures (app bug)

Smudged labels that a resize cleans up are stale pixels:
- transparent NSTextField over a never-redrawn background: use opaque fields
  with `controlBackgroundColor`;
- a plain NSView content view draws nothing, so removed views stay: use an
  opaque subclass;
- damage from timer callbacks is flushed only with the next X event: after
  structural changes `[[window contentView] setNeedsDisplay:YES]; [window display];`.

If a resize does not explain it, or it only shows at a fractional scale, see
skill `gershwin-display-scaling`.
