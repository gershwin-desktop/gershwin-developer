# Session pitfalls

Read before trusting a result from the isolated session.

## Startup

- Run the session script from a cwd the test user can read, or WM and
  Workspace die with an `NSInvalidArgumentException ... NSFilePath=<cwd>`.
- It returns long before the desktop is ready. Early screenshots are black,
  and killing Menu/Workspace too early kills nothing: the session's own copy
  starts afterwards and you get two.
- Check the session is complete before believing a WM failure: without Menu
  there is no `_NET_WM_STRUT`, so snapped/maximized windows put titlebars
  under the later menu bar. `xprop -root _NET_WORKAREA` should not be full
  screen (top offset = menu bar height, 22 at scale 1).
- Sessions can lose apps mid-run; rerun the session script for a clean slate.

## Differences from a real desktop

- Apps started with the session miss the WM's EWMH support: no
  `_NET_WM_PID`, and libs-back sets no `_NET_WM_WINDOW_TYPE` (only windows
  that set it themselves, like Dock, Desktop, menu bar). Apps launched later
  (`openapp`) do carry `_NET_WM_PID`. WM logic must not depend on the pid
  alone; the ICCCM group leader (`WM_HINTS` window_group) is always set.
- The Dock never marks apps as launched (no running dot): check launch state
  elsewhere. Icon count and bouncing do work.
- Xvfb has one RandR output, so multi-output bugs do not reproduce (code that
  works only when `noutput == 1` passes here and fails on a laptop). It has no
  touchpad, pointing stick or battery, so panes hide those views.
- The test user's application list can be stale
  (`fullPathForApplication:` returns a path that no longer exists, giving a
  generic icon): check `fileExistsAtPath:` before blaming code.
- `openapp` does not search subfolders such as `.../Applications/Utilities`:
  pass the full bundle path.

## Input

- Under the compositor a window's first frames are its open animation (scaled,
  see-through): wait two seconds before capturing.
- `xdotool keydown alt; xdotool key Tab` does not deliver Alt+Tab (`key`
  clears held modifiers): use `keydown Tab; keyup Tab` while Alt is down.
- `xdotool click 1` is too quick for the Dock and some menus:
  `mousemove X Y sleep 0.3 mousedown 1 sleep 0.15 mouseup 1`.
- Aim inside a custom titlebar: a press on its last pixel row hits the content.
  Re-read the window position before every drag.
- In the slot, Option and Command (super) both arrive as Mod1, and Menu grabs
  Mod1+space for Action Search, so Option-Space/Cmd-Space never reach apps
  while Menu runs.
- Keys not reaching a window: check `[NSApp keyWindow]` with a one-shot gdb
  read. libs-back drops key events without a key window (an app that skips
  `[super finishLaunching]` never gets one).

## Processes and state

- Never start a second WindowManager or second copy of a session app as the
  same user: it replaces the first or quits silently (NSUseRunningCopy).
- After swapping WMs, `pgrep -u $U -ax WindowManager` must show exactly one.
  `kill -0` as yourself fails on the test user's process, so
  `kill -0 $P && sudo kill -9 $P` never fires: use `sudo pkill -9 -u $U -x`.
- One WM in `pgrep` does not mean it never crashed: the supervisor restarts
  it. `sudo dmesg -C` before, `dmesg -T | grep -ic "WindowManager.*segfault"`
  after (clearing dmesg affects the whole machine; skip that on a shared box
  and compare counts). Symbolize the printed offset:
  `addr2line -f -C -e <binary> 0x<off>`. A small fault address is a NULL
  dereference at that struct offset.
- `/tmp/Menu.app.crash.log` has two "fatal signal" lines per crash; count
  `Menu.app fatal signal` and match each to the preceding "Installing crash
  handlers" line.
- A Workspace or other app that hangs or respawns when killed on the real
  desktop: ask its owner to restart it.
- Attaching gdb to the session's Menu for long can get it killed and
  respawned: prefer a probe app or a Menu you started.
- Defaults of a bundled app live in its `CFBundleIdentifier` domain (not the
  process name and not necessarily `org.gnustep.<Name>`); Workspace uses
  `org.gnustep.Workspace`. A wrong domain looks like "the default is ignored".
- A running app writes its settings back on quit: change defaults only while
  it is stopped.
- GNUstep `defaults write` takes a plist value only. `-float`/`-bool`/`-int`
  are stored as that string (reads as 0/NO, looks like a broken feature).
  Check with `defaults read`.
- Data written by an earlier buggy build (databases, defaults) survives
  restarts: delete it before re-testing.
- Test data must be under the test user's reach.

## Probes and scripts

- A probe without a main menu loads the theme lazily during its first window,
  so theme `+load` swizzles arrive too late. Call `[GSTheme theme]` right after
  `[NSApplication sharedApplication]`.
- `eval "$(xdotool getwindowgeometry --shell $W)"` overwrites the shell
  variables `WINDOW X Y WIDTH HEIGHT SCREEN`.
- A bare `wait` also waits for background fixtures (`xmessage &`): `wait $PID`.
- `set -e` with `grep -c` aborts on a count of 0 (and `make | grep -c ... &&
  install` silently skips the install): use `|| true` or `grep -q`, and keep
  build check and install separate.
- Screenshot with `DISPLAY=:$N import -window root x.png`; crop and scale
  (`convert x.png -crop WxH+X+Y -scale 400% c.png`) for pixel detail.
  Writing into another user's directory fails: use `png:- > file`.
