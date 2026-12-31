---
name: in-process-menu-export
description: Use when a program's menus do not reach a global menu bar (Gershwin Menu.app or similar) - Firefox or Thunderbird show no menu, a menu export needs D-Bus and there is no session bus, or the user wants the menus sent another way (Distributed Objects) - or when writing or debugging an in-process module that reads a libdbusmenu tree or another toolkit's menus. Covers checking the session bus, catching the DbusmenuServer without a bus, finding which window a tree belongs to, the crash from menus rebuilt during a walk, testing with a stand-in program and a stand-in menu server, and checking a real Firefox on a private Xvfb.
---

# Reading a program's menus from inside its process

Worked example: gershwin-components `Menu/ToolkitModules/gtk/dbusmenu.c`
(commit 9e48065c), loaded by the GTK module, serving Firefox.

## First rule out the simple cause

A program that exports menus over D-Bus shows none without
`DBUS_SESSION_BUS_ADDRESS`. Look at the menu bar's log and the program's
environment. `eval "$(minibus-launch)"` sets a shell variable only, since the
output has no `export`; use `export $(minibus-launch)`. Toolkits with their own
module (GTK menu bars) work without a bus, so "GTK works, Firefox does not"
points at the bus.

## Firefox without a bus

- It builds the whole libdbusmenu tree **before** it looks for a bus, once
  `widget.gtk.global-menu.enabled` is on (`MOZ_DEFAULT_PREFS=pref("...", true);`).
- `dbusmenu_server_set_root` sets the `root-node` property of the
  `DbusmenuServer`. Override `set_property` in the server's GObject class (dlopen
  the same soname, `libdbusmenu-glib.so.4`), and take only servers whose
  `dbus-object` starts with `/com/canonical/menu/`: tray icons use libdbusmenu
  too.
- `LD_PRELOAD` interposition does not work: the functions are looked up with
  `dlsym` on the library's handle.
- A tree names no window (that mapping only happens over D-Bus). Firefox builds
  it right after mapping the window: give it to the last mapped `GtkWindow` of
  type toplevel without a tree. Verify with several windows.
- Activation: `dbusmenu_menuitem_handle_event(item, "clicked", variant, 0)`.
  Menus such as History fill only on `"opened"`; send `"closed"` afterwards.

## Tray menus

Without a bus, appindicator and Qt tray icons fall back to the X system tray
(XEmbed) and draw their menus themselves. For the desktop to draw them, read
them in-process too (gershwin-components `Menu/ToolkitModules/{gtk,qt}/tray.c`)
and send them over the status item channel of `Libraries/StatusBar`.

- appindicator: override `set_property` and the `fallback` class slot. Programs
  load the library after the GTK module: poll with `RTLD_NOLOAD`, first from a
  high priority idle, which runs before the fallback timer.
- Qt: `findChildren<QSystemTrayIcon>` below qApp and the top level widgets.
  Hide Qt's tray window with the `_XEMBED_INFO` mapped flag; a plain hide
  leaves an empty slot in the tray.
- Test with the library loaded after `import Gtk`, not before.

## Pitfalls

- Sending `"opened"` makes Firefox rebuild menus, also ones the walk is inside
  of: freed items, SIGSEGV. Walk twice: first send `"opened"` over `g_object_ref`
  held copies of the child lists, then read the finished tree without sending
  events.
- Opening changes which items are visible, so item indices differ before and
  after a refresh. Compute activation paths from the refreshed menu.
- An empty `REFRESH` answer means "structure unchanged", not failure. A test
  that replaces items must give them new titles.
- Mock server output to a file is buffered and lost on kill: run it with
  `stdbuf -oL`.

## Testing

1. Red/green end to end: a stand-in program (Python, ctypes) that builds a
   libdbusmenu tree for two windows and replaces items on `"opened"`, run with
   `DBUS_SESSION_BUS_ADDRESS=unix:path=/nonexistent` against
   `tests/mock-menu-server.m`.
2. Real Firefox: fresh `-profile` per run with `--no-remote` (a reused one can
   exit at once), `HOME` private, `MOZ_ENABLE_WAYLAND=0`, under `xvfb-run -a`
   (keep `XAUTHORITY`). Prove a click arrives by activating File > Quit and
   checking that Firefox exits.
3. A desktop session preloads its installed modules: run tests with
   `env -u LD_PRELOAD -u GIO_EXTRA_MODULES -u QT_PLUGIN_PATH`, otherwise two
   versions of the same classes load.
4. Exit code 11 with a mock attached: run under
   `gdb -batch -ex run -ex bt --args /usr/lib/firefox-esr/firefox-esr ...`.

## Firefox in an overlay bundle (NextBSD)

The bundle's `libdbusmenu` exists only through overlay-run. Check that it loads
there with a small `dlopen` program run with the launcher's `OVERLAY_MAP`,
`LD_LIBRARY_PATH` and `OVERLAY_PROGRAM` pointing at the program.

## Installing while programs run

Install a loaded module as a new file and `mv` it over the old one; the user
reopens the program afterwards.
