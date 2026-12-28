# Repairing xib -> nib conversion defects

For ported nib-based UIs (`keyedobjects.nib` made by `gormtool`) that load but
do nothing.

## Symptoms

- Menu item or button does nothing, no exception.
- `-[NSWindowController isWindowLoaded]` YES but `-window` nil; panel empty.
- Blank tables, preferences not stored, pop-up crash in `NSMenuItemCell`.
- Workarounds in the port ("outlet not connected, find it in the subviews") are
  a symptom, not a fix.

## Known gormtool defects

1. **Placeholder endpoints are nil** (File's Owner, First Responder,
   Application): outlets stay nil, buttons have no target.
2. **Windows used as endpoints are duplicated:** a copy `NSWindowTemplate`
   outside `NSObjectsKeys` shares the real `NSWindowView` and steals it, so the
   real panel is empty. Some action connectors lose their control.
3. **customClass dropped** on views, cells, table columns. Restoring a class
   needs the matching cell class (`NSSecureTextField` needs
   `NSSecureTextFieldCell` or loading raises on `setEchosBullets:`).
4. **Bindings dropped**; shared `NSUserDefaultsController` loses
   `representsSharedInstance` (controls neither show nor store).
5. **Empty prototype cell view lists on every table column** make GNUstep treat
   all tables as view-based: no cells drawn.
6. **Localized xibs with `autoresizesSubviews="NO"`** on content views:
   self-resizing panels lose controls.
7. **Every window marked visible at launch** (`NSVisibleWindows`).
8. **A stand-alone top-level menu is named `MainMenu`** in xibs without a main
   menu; loading installs it as app main menu, replaces its NSMenuView and
   leaves pop-up buttons with a dangling one: use-after-free in
   `-[NSMenuItemCell calcSize]`.
9. `<webView>` and `recentsAutosaveName=""` make gormtool fail; it also writes
   incomplete nibs when a window manager runs on its display (use a private
   Xvfb).

Do not blindly point nil endpoints at File's Owner: First Responder actions
legitimately have nil targets. Only the xib knows which was meant.

## Diagnose

Inspect the nib (binary plist, Python `plistlib`): root is `$objects[1]`;
`NSRoot` is the File's Owner placeholder; `NSConnections` the connectors;
`NSObjectsKeys` the object graph; connector class is `$class` -> `$classname`
(`NSNibOutletConnector`, `NSNibControlConnector`); `NSLabel` is the outlet or
selector. UIDs appear as `plistlib.UID` or `{'CF$UID': n}`; 0 is nil.

Prove it on the running app (read ivars by offset; `object_getIvar` is
unreliable from gdb without prototypes):

```sh
gdb -p $PID -batch -ex 'set confirm off' \
 -ex 'set $C = (void*)objc_getClass("MyController")' \
 -ex 'set $c = (void*)objc_msgSend($C, (void*)sel_getUid("sharedController"))' \
 -ex 'p *(void**)((char*)$c + (long)ivar_getOffset((void*)class_getInstanceVariable($C,"myOutlet")))'
```

Check the language: the app loads the `.lproj` of the user's language, so
patching only the English nib shows nothing in a German session.

## Repair from the source xib

Write a converter script that runs gormtool in a private Xvfb and then rewrites
the archive:

1. Preprocess a temporary xib: remove `webPreferences`, turn `webView` into
   `customView`, drop empty `recentsAutosaveName`.
2. Judge gormtool by the produced `keyedobjects.nib`, not its exit status (it
   can crash on teardown).
3. Map xib object ids to nib indexes by walking both trees in parallel: keyed
   children; lists by order; matrix cells (xib lists by column, archive stores
   by row); windows by contentRect size (gormtool moves them vertically);
   custom objects by class; top-level objects are not in xib order, so pick the
   candidate whose subtree matches best. xib ids starting with `-` are
   placeholders (map File's Owner to `NSRoot`).
4. Rewrite every outlet and action connector from the xib (First Responder stays
   nil).
5. Restore custom classes only when they exist (app `@implementation`s, plus
   `nm -D` of libgnustep-gui), with cell classes; add
   `NSNibBindingConnector`s; set `NSSharedInstance`; set the content view
   autoresize flag (`NSvFlags |= 0x100`); delete empty `NSPrototypeCellViews`;
   keep only `visibleAtLaunch` windows in `NSVisibleWindows`; rename a
   non-system `MainMenu`.
6. Exit non-zero on anything unmatched.

Commit the generated nibs next to the xibs and make the build fail when a xib is
newer than its nib, rather than converting at build time.

Also: a title kept for an image-only or disclosure button ("Button") is drawn
when the image is missing. Verify statically (connections resolve to
ivars/setters, actions exist) and at run time; static checks miss defect 8.

## Verify in the UI

- `drive_ui menu_invoke <i> <j>` is reliable; `menu_select` with non-ASCII
  titles may silently miss.
- `get_full_tree` columns: depth, class, text, tag, frame, screen_frame, hidden,
  enabled, object_id, window. An `NSPanel` with no children lost its content
  view.
- Without a window manager there is no keyboard focus, so `type` does not land;
  an alert from a button's validation still proves its connection.
- Kill helpers by PID, not `pkill -f` (it matches your own shell).
