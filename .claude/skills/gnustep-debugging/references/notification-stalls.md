# Distributed notifications that never arrive (gdnc)

## What goes through gdnc

`[[NSWorkspace sharedWorkspace] notificationCenter]` (`_GSWorkspaceCenter` in libs-gui) does not post locally: it posts to `NSDistributedNotificationCenter`, and every app including the sender gets it back from `gdnc`. One broken client therefore silences: `GSHideOtherApplications`/`GSUnhideAllApplications` (Hide Others, Show All), `NSWorkspaceDidLaunch/DidTerminateApplication` (Dock dots), `NSApplicationDidHide/DidUnhide/DidBecomeActive`, everything Workspace observes on its workspace center.

Pattern: a menu item "does nothing" and unrelated inter-app state is stale, in every app at once. One app misbehaving alone is something else.

## 1. Prove the post happened

```
dprintf -[NSApplication hideOtherApplications:],"@@ posted\n"
dprintf <handler symbol>,"@@ handler\n"
```
Category handler symbols: `nm -C <binary>` -> `_i_Class_Category_selector_`. "posted" without "handler" in the same process means delivery is broken. Run gdb in the background and end it with `kill -INT <gdbpid>` (see event-tracing.md).

## 2. Find the stalled connection

```sh
pgrep -u $USER -a gdnc
ps -o pid,stat,wchan:20,lstart -p <gdncpid>
sudo ss -xp | grep "pid=<gdncpid>" | awk '$3>0 || $4>0'     # any queue nonzero
```
A large Send-Q means queued data toward a client that never reads. Find the peer by the inode after `*`: `sudo ss -xp | grep -w <inode>`, then `ps -o pid,ppid,user,lstart,args -p <pids>`. `ppid=1` plus a non-GNUstep program = an inherited descriptor outliving its parent. `scripts/gdncq.sh <user>` does this.

## 3. Bug class: fork() without closing descriptors

A GNUstep process forking a helper (avahi/dns-sd publisher, a shell command for a global shortcut) that only redirects stdout/stderr hands it every other descriptor, including the NSMessagePort socket to gdnc (and X, DriveUI, DO sockets). The child never reads; gdnc's buffer fills; the session's notifications stop, even after the parent restarts.

Rules for any fork/exec from a GNUstep process (model: `GWDetachedCommand` in gershwin-workspace):
- Prepare all C strings (path, argv, "/dev/null") before fork. No Objective-C in the child of a threaded process: only async-signal-safe calls.
- `setsid()`, point 0/1/2 to `/dev/null`, then close every descriptor above stderr with a plain loop to `sysconf(_SC_OPEN_MAX)` (closefrom/close_range are not on every target). Take the limit before fork and fail if sysconf fails.

```objc
long maxfd = sysconf(_SC_OPEN_MAX);
pid_t pid = fork();
if (pid == 0)
  {
    setsid();
    /* 0, 1, 2 to /dev/null */
    for (long fd = STDERR_FILENO + 1; fd < maxfd; fd++)
      {
        close((int)fd);
      }
    execlp(...);
  }
```

NSTask is fine (libs-base closes descriptors in the child). In gershwin-workspace `GNUmakefile.in` is the source of truth for new sources. Commands already running keep their inherited descriptors until they exit, even after installing the fix.

Proving it: (a) A/B probe: a tool that opens a marker socket, calls the launch method, compare `ls -l /proc/<childpid>/fd` old vs new (old has an extra socket); (b) in the isolated session, `defaults write GlobalShortcuts ctrl+shift+9 "sleep 900"`, fire with `xdotool key`, inspect the sleep's fds, then kill Workspace, post with `scripts/poster.m`, watch `gdncq.sh`; (c) ObjectTesting test: put a pipe on a single-digit fd (sh redirection cannot name fd 37), launch `echo leaked >&9`, close your write end, read: must get EOF.

## 4. The gdnc side: one dead-but-open client can kill gdnc

Unpatched gdnc sends to each client synchronously; with a full socket, `-[GSMessageHandle sendMessage:beforeDate:]` runs the run loop in reply mode, which services the next post, which nests another wait, with a 1.0E12 s timeout. One level per post until the stack overflows (SIGSEGV), and every observer in the session is lost. Fix: `Library/Patches/libs-base/gdnc-stuck-clients-and-restart.patch`: posts queue and are sent by one non-reentrant loop, clients get a request timeout (5 s, `GDNCClientTimeout` default overrides) and are dropped, gdnc's standard descriptors point at /dev/null (else logs land in a client socket as "bad data received on port handle"), and clients re-register observers after a gdnc restart. Check the installed libs-base has it before redoing it.

Test it with the patch's tests in `Tests/base/NSDistributedNotificationCenter` (they use a private TEMP and their own `gdnc --no-fork`, so they cannot hurt the session): `GDNC=<gdnc under test> gnustep-tests .`. Any hand-made flood (`poster.m`) talks to the gdnc of the user running it and can kill an unpatched one: run it only as an isolated test user. For a backtrace of a dying gdnc use `scripts/gdnc-crash-bt.gdb` or `gdb -batch -ex "handle SIGPIPE nostop noprint pass" -ex run -ex bt --args <gdnc> --no-fork` (core dumps of gdnc may come out empty), then count nesting with `grep -c '^#'`. To build only gdnc against the installed library, compile `Tools/gdnc.m` with the tree's `-I Headers -I Source` before the system header path, link with `gnustep-config --base-libs`, and prove the loaded library in `/proc/<pid>/maps`.

## 5. Unblock a live session

Ask first: killing the holders stops what they provide (for example Bonjour announcements). Then recheck that queues are 0. gdnc recovers on its own once the peer is gone, unless it already crashed, then every app lost its observers. Restarting gdnc is a last resort.

## Related: what "hide" does with a suppressed app icon

Gershwin sets `GSSuppressAppIcon`. libs-gui `-[NSApplication hide:]` then only calls `-miniaturizeAll:` and `_app_is_hidden` stays NO, so `-unhideWithoutActivation` returns at once and Show All restores nothing (libs-gui limitation). Workspace restores every iconified window itself on `GSUnhideAllApplicationsNotification`, so hand-minimized windows come back too. To tell GNUstep windows from foreign ones use `_GNUSTEP_WM_ATTR` (on every libs-back window); WM_CLASS res_class is the app name.

## Pitfalls

- `pgrep <name>` fails for names longer than 15 characters; match a prefix.
- For repeatable tests post the notification from a tiny tool (NSWorkspace center, userInfo `NSApplicationProcessIdentifier` = own pid) instead of clicking menus.
