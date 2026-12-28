# Hangs and deadlocks between (and inside) GNUstep processes

Typical CI picture: one test fails, then every later test touching the same app fails too, because an instance that never exited blocks the next one. Look for that before touching the tests, and run the failing script alone first (the cascade is often only a consequence).

## Inspect the live state

```sh
pgrep -u <user> -a <App>                  # two instances = old one never quit
sudo gdb -p <pid> -batch -ex 'thread apply all bt 25' | grep -E '^#|^Thread'
sudo ss -xlp | grep -i <app>              # NSMessagePort listeners and queues
sudo ls -l /proc/<pid>/fd/<n>             # map an fd from a backtrace to a socket
```

Backtrace every participant: both app instances, Menu, Workspace, `gdnc` (`pgrep -u <user> -a gdnc`).

Reading `ss -xlp`: sockets are `/tmp/GNUstepSecure<uid>/NSMessagePort/ports/<pid>.<n>`. LISTEN with Recv-Q > 0: connections nobody accepts, the owner's run loop is stuck. Recv-Q 0 while the owner sits in `accept()`: a blocking accept with nothing pending, hung forever.

## Known patterns

- `-[NSMessagePort receivedEvent:...]` -> `accept()` on the main thread: a blocking listener got a stale readiness report. Fix: `Library/Patches/libs-base/nsmessageport-nonblocking-listener.patch` (see reentrancy-nested-runloops.md).
- `-[GSServicesManager registerAsServiceProvider]` -> `rootProxyForConnectionWithRegisteredName:`: the new instance waits on an older one that still owns the app's registered name.
- `terminate:` -> `replyToApplicationShouldTerminate:` -> NSWorkspace -> `NSDistributedNotificationCenter post...`: quitting does synchronous DO; a wedge here keeps the app alive.
- DriveUI requests run on the main thread, so a wedged main thread shows up as a drive_ui timeout ("stalled DriveUI socket").
- A main thread idle in `-[NSApplication runModalForWindow:]` polling `NSModalPanelRunLoopMode` is a live modal loop, not a hang.

## `-rootProxy` ignores `setRequestTimeout:`

Symptom: an app (for example Menu calling Workspace) wedges on the main thread although the peer is idle and healthy. Every sample shows `poll` (with a per-iteration chunk timeout, not the real deadline) <- `NSConnectionReplyMode` <- `-[NSConnection(Private) _getReplyRmc:for:]` (request "rootproxy") <- `-[NSConnection rootProxy]`.

Cause: `-rootProxy` waits on the *reply* timeout, which defaults to 1.0E12 s; `setRequestTimeout:` only bounds a request in flight. A cached connection (`isValid == YES`) may still have a peer that silently died or replaced its endpoint; `isValid` does not mean "will reply".

Fix: set both `-setRequestTimeout:` and `-setReplyTimeout:` before use, so a stale connection fails fast.

Recovery on a live session: `kill -TERM` may not budge it (the poll just restarts); `kill -KILL` and let the `gershwin-session` supervisor restart it, if it supervises the app (Workspace, Menu, WindowManager, gs-crashd). Ask before killing anything on the user's desktop.

## In-process deadlock: NSUserDefaults lock vs `+initialize`

Symptom: app freezes right after launch while doing network requests.
- Thread 1: `objc_sync_enter` <- `dtable_for_class` <- `-[NSNotificationCenter _postAndRelease:]` <- `-[NSUserDefaults setObject:forKey:]` (for example window frame autosave).
- Background thread: `-[NSRecursiveLock lock]` <- `-[NSUserDefaults objectForKey:]` <- `+[GSTcpTune defaultsChanged:]` <- `objc_send_initialize` <- `-[GSSocketInputStream open]` <- synchronous URL request.

`-setObject:forKey:` posts `NSUserDefaultsDidChangeNotification` while holding the defaults lock; GSTcpTune observes it, so the post waits for GSTcpTune's `+initialize`, which waits for the lock. It is a libs-base bug (should post after unlocking). App workaround: initialize on the main thread before any other thread starts:

```objc
Class tcpTune = NSClassFromString(@"GSTcpTune");
NSCAssert(tcpTune != Nil, @"libs-base no longer has GSTcpTune");
[tcpTune class];
```

Verify with `break +[GSTcpTune initialize]` and `printf "%d", $_thread`: it must fire on thread 1 early. General pattern: a class whose `+initialize` takes a lock that the main thread may hold while messaging that class.

## gpbs (pasteboard server) wedged mid-INCR transfer

libs-back `Tools/xpbs.m` waits in the INCR selection-transfer loop with `XNextEvent` and no timeout; if the selection owner stalls, gpbs is gone for good. Symptoms: copy and paste dead desktop-wide, but the gpbs DO socket stays connectable, so a fresh gpbs cannot register. Xorg and gpbs outlive a logout, so the wedge carries into the next login.

Diagnose: gdb backtrace of gpbs shows the INCR loop in `xpbs.m`; a second pasteboard client hangs too. Fix: `Library/Patches/libs-back/gpbs-incr-timeout.patch`. Before blaming a new cause, check that the installed gpbs binary was rebuilt after the patch. Session-start mitigation: `gershwin-session` (`GWPasteboardRecovery.m`) does a bounded DO round trip to gpbs in a forked child and kills a wedged gpbs of that user by name. Interactively, `killall -9 gpbs` clears it.

## Stray `close()` of someone else's descriptor

Signature: app dies with "X connection to <display> broken" (or an X I/O error "fd N not open" on a background thread), often preceded by "bad data received on port handle" or "No handle for event ... on descriptor N". Code closed a number it no longer owned after it was reused by an X connection or message-port socket.

- Tracer: `Library/Scripts/xfdwatch.c` prints the backtrace of every close/dup2 of an X server socket outside libxcb. Locally `cc -shared -fPIC -o x.so xfdwatch.c -ldl` and start the app with `LD_PRELOAD=x.so` (do not change the host `core_pattern`). In CI, `UITEST_CRASH_DIAGNOSTICS=1` preloads it into Workspace (`=== UITEST XFDWATCH`).
- Look for "close(fd) ... @finally close(fd)" and handles that close on dealloc.
