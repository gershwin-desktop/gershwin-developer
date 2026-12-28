# Triage a flaky UI test

A test failing one run in three is rarely one bug: typically a wrong state
proxy, interference, a real use-after-free and a tooling crash stacked. Work
through in order; never widen timeouts.

## 1. Get off the live desktop

There typed keys land in whatever the test just focused. Run in an isolated
slot. For scripts that talk D-Bus:

```sh
B=$(cat /tmp/uitest${N}_dbus.txt)
cp the-test.sh /tmp/t.sh      # the test user must read it
cd /tmp && sudo -u $U env DISPLAY=:$N HOME=/home/$U \
  DBUS_SESSION_BUS_ADDRESS=$B PATH=/usr/bin:/bin:/System/Library/Tools sh /tmp/t.sh
```

- App pid through the bus name owner, not `pgrep`:
  `dbus-send ... GetConnectionUnixProcessID string:<name> | tail -1 | awk '{print $NF}'`
  (without `tail -1` the reply serial digits get glued on).
- Relaunch one app with explicit env (`DISPLAY`, `HOME`, `GNUSTEP_USER_ROOT`,
  `DBUS_SESSION_BUS_ADDRESS`, `FONTCONFIG_FILE`, source GNUstep.sh). Copying
  `/proc/<pid>/environ` breaks (exported shell function, empty DISPLAY).
- Only one Workspace per test user and display.
- A SIGTERM'd Workspace can hang while terminating (modal "Problem Loading",
  DO call to a dead gdnc) with its socket already gone: `kill -9`.

Deterministic in isolation = you have a reproducer. Gone = interference:
document "run isolated" and stop.

## 2. Dead or restarted?

```sh
sudo dmesg | tail                    # "traps: <App>[pid] general protection fault"
ps -o pid,lstart,args -u $U          # all restarted together = someone reset the session
```

Only a fault line for your pid is your crash.

## 3. Catch the crash

```sh
printf 'set pagination off\nhandle SIGPIPE SIGUSR1 SIGUSR2 SIG34 SIG35 nostop noprint pass\ncontinue\nbt 30\n' > cmds
(sudo gdb -p $PID -batch -x cmds > gdb.txt 2>&1 &)
# loop the test until: grep -q "received signal" gdb.txt
```

Signatures:
- `objc_msgSend` crash in a notification handler via `GSPerformHolder fire`: a
  queued notification reached an object whose non-retained ivar target was
  freed. The owner must clear the pointer and `removeObserver:` on dealloc.
- `-[DriveUI serviceConnection:]` in the stack: the test tool is involved
  (very old builds dereferenced stale object ids; re-dump before acting).
- Endless `eau_keyDown:` <-> `-[NSButton keyDown:]`: a swizzle exchanged an
  inherited method.

Desktop apps log to `/dev/console`: for temporary tracing write to a file and
remove it before committing; no `callStackSymbols` in teardown paths. Trace a
caller without rebuilding: `break File.m:123` with
`commands; silent; bt 8; continue; end`.

For use-after-free that gdb hides, see ci-flakes.md.

## 4. Prove the proxy before blaming the app

Capture at the failure moment (any app's socket can `capture`, use Menu if the
target hangs). Known wrong proxies:
- `FSNIconNameEditor` as "selected": removed by `-[GWViewer windowDidResize:]`
  when the WM frames a new window. Use `props` `state=1`, and skip icons under
  `GWViewerIconsPath` (the path bar mirrors the selection).
- A window row as "open": closed windows stay listed. Use `_NET_CLIENT_LIST`
  and `_NET_WM_NAME` (GNUstep windows may lack `_NET_WM_PID`, so
  `xdotool search --pid` finds nothing).
- An empty D-Bus reply as success.
- Scroll position: "at top" means document view top equals scroll view top.

## 5. Finish

Several consecutive full passes (5/5) in isolation; remove tracing; rebuild
without warnings; install to SYSTEM only; `/Local` empty; write the isolated
invocation into the test header; clean folders, gdb/dbus-monitor processes,
logs and windows you made.
