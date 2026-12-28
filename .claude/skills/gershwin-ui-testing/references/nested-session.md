# Nested session (a desktop in a window)

`Library/Scripts/gershwin-nested-session` in gershwin-system, installed in
`/System/Library/Scripts`:

```sh
gershwin-nested-session [-s WxH] [-n SLOT] [-u USER] [-d]
gershwin-nested-session -k SLOT|all
gershwin-nested-session -l
```

In the foreground the session lives as long as the window (close, Ctrl-C,
TERM, HUP clean up once); `-d` detaches. Slot = display `:N`, user
`uitest<N>`, state and logs in `/tmp/gershwin-nested/N`; slots 98 down to 80
(99 is the suite's).

Design points to keep when changing it:

- No `setsid` for Xephyr. `uitest-session.sh --nested` uses it and can fail
  with "X server did not come up"; use this script then.
- Xephyr runs as the watching user (no XAUTHORITY handling); only user
  creation, `pkill -u` and the desktop need root.
- Claim the slot with `mkdir` (atomic), also check lock, socket and user
  processes; reclaim dead state directories.
- State root is sticky 1777; the per-slot `logs` directory must be writable by
  the session user, or redirections fail while the session still comes up.
- Ask `Xephyr -help` before passing `-resizeable`, `-no-host-grab`,
  `-host-cursor`: an unknown option makes it exit at once.
- Teardown: `pkill -u <session user>` (TERM then KILL), remove that user's
  `/tmp/GNUstepSecure<uid>`, stop the recorded Xephyr pid, remove lock/socket
  only when the display is gone. Never a name pattern, never uid 0.
- Portability: `pw useradd` on FreeBSD/NextBSD/DragonFly, `useradd` on
  Linux/OpenBSD/NetBSD; `getent passwd` or `/etc/passwd`.

## The window does not appear

`xdpyinfo -display :N` works but nothing shows on the host:

```sh
DISPLAY=:0 xwininfo -root -tree | grep -i xephyr
DISPLAY=:0 xwininfo -id <id> | grep "Map State"     # IsUnMapped
DISPLAY=:0 xprop -id <id> WM_STATE                  # not found
```

Unmapped, no `WM_STATE`, not in `_NET_CLIENT_LIST`: the host WM never carried
out the MapRequest, usually because it died while adopting the window. A new
WM adopts only mapped windows, so restart the Xephyr client. Baseline first,
since others may be restarting WMs:

```sh
ps -eo user,pid,lstart,args | grep WindowManager
for i in $(seq 1 40); do date +%T; pgrep -u <user> -x WindowManager; sleep 3; done
```

A WM started one second after your action is your doing.

To study what a Xephyr window does to a WM, start another Xephyr INSIDE the
slot (`DISPLAY=:N Xephyr :M -screen ... -ac -noreset -title probe`) with the
host user's theme/WM defaults applied, and watch the slot's WM pid. A missing
`WM_HINTS` log line for Xephyr is handled and not a cause.

## Host server refuses new clients

`Maximum number of clients reached` / `unable to open display` means server
client slots leaked (not an fd limit). Compare
`sudo ss -xp | grep X11-unix/X0 | wc -l` with windows of long-gone clients
still in `xwininfo -root -tree`. It may clear by itself; otherwise only an X
session restart helps. Check `xdpyinfo` on the host before starting.

## Running a second WindowManager next to the live one

A second WM of the same user can exit with status 0 within a second, logging
nothing: `NSRegisterServicesProvider` finds the app name taken, the
`<App>Copy<n>` fallbacks are rejected (no matching `NSServices` entry), and it
terminates. Diagnose with
`gdb -batch -ex "catch syscall exit_group" -ex run -ex "bt 30"`
(`b exit` does not resolve before libraries load). Workaround: rename the
executable inside a copy of the bundle (`.../WindowManagerAB`), keep
Resources, give it its own `HOME` and `TMPDIR` (separate `GNUstepSecure` and
defaults). Verify on your version.

Pick processes by owner and parent (`pgrep -u "$USER" -x WindowManager`,
parent `gershwin-session`), never `pgrep -x ... | head -1`.

Older WindowManager builds killed every process with the same executable,
across displays and (as root) users. Current code replaces only the selection
owner on the same display, same user and same executable, and Workspace only
its instance on the same display (`GW_NO_KILL_INSTANCES=1` skips that, for
running under a debugger). Check what is installed before relying on it.
