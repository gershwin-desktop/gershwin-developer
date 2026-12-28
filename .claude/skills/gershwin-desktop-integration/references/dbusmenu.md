# Apps that fill dbusmenu submenus on demand

## Symptom

Menu titles appear in the menu bar but every dropdown is empty and none of the app's shortcuts work there. Typical of Electron apps; other libdbusmenu users can do the same. Chrome and Qt export full trees.

## Probe the exported menu, never guess

```sh
xprop -id <win> | grep -E "APPMENU|GTK_|WM_CLASS|_NET_WM_PID"
# _KDE_NET_WM_APPMENU_SERVICE_NAME = ":1.N", _KDE_NET_WM_APPMENU_OBJECT_PATH = "/com/canonical/menu/..."
D="--session --print-reply --dest=:1.N /com/canonical/menu/<id>"
dbus-send $D com.canonical.dbusmenu.GetLayout int32:0 int32:-1 array:string: | grep -c 'string "label"'
```

If a full-depth GetLayout returns only the top-level labels, the app creates children only after `AboutToShow <id>`, again at each level (e.g. Open Recent). Confirm:

```sh
dbus-send $D com.canonical.dbusmenu.AboutToShow int32:<item>
dbus-send $D com.canonical.dbusmenu.GetLayout int32:<item> int32:-1 array:string:
```

Do not trust AboutToShow's "needs update" reply: Electron answers false right after creating the children.

## Why a lazy delegate is not enough

`DBusSubmenuManager` calls AboutToShow in `menuWillOpen:`, but GNUstep's NSMenuView never calls `menuWillOpen:` for those submenus (see the comment above `mainMenuDidBeginTracking:` in `Menu/AppMenuWidget.m`). Do not rely on it.

## Where it is handled

`Menu/DBusMenuLayout.{h,m}` (Foundation only) fills the raw layout before `DBusMenuParser` sees it: every item with `children-display=submenu` and no children gets AboutToShow then GetLayout, recursively up to `DBusMenuLayoutMaxDepth`. Items with children are untouched, so full-tree apps cause no extra traffic. `DBusMenuImporter` calls it after the root GetLayout; shortcuts are then registered as usual. Test: `Menu/Tests/Unit/t_DBusMenuLayout` (fake connection, headless).

## Verify on a live desktop without clicking

Menu loads a window's menu when it gets focus and caches it per window, so restart Menu after installing (it ignores SIGTERM; SIGKILL it and the session supervisor restarts it) - with the desktop owner's consent.

```sh
(timeout 45 dbus-monitor --session "destination=':1.N'" > mon.log &)
prev=$(xdotool getactivewindow); xdotool windowactivate --sync <win>; sleep 6
xdotool windowactivate $prev
grep -c member=AboutToShow mon.log     # one per empty submenu, plus nested ones
```

Window activation is an EWMH request, not injected input, and focus returns to the previous window.
