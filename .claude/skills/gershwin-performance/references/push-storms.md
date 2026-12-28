# A desktop process busy from Distributed Objects pushes

For Menu, Workspace or WindowManager burning steady or bursty CPU while idle.
Typical chain: a client animates its window title (terminal spinner), NSApp
renames the Windows menu item, the theme (Eau) pushes the whole application
menu to Menu over DO (`updateMenuForApplication:clientName:`), and Menu builds
and frees a full menu/window tree per push.

## 1. Size it

```sh
P=$(pgrep -u "$USER" -x Menu)
top -b -n 6 -d 2 -p $P | grep -E "^ *$P"          # bursty or steady
ps -L -o tid,pcpu,comm -p $P | sort -k2 -nr | head
ps -u "$USER" -o pid,ppid,etime,pcpu,args          # to notice restarts later
```

## 2. Find the hot path with perf, not gdb sampling

perf does not stop the process, so the session watchdog never fires.

```sh
sudo perf record --call-graph dwarf,16384 -p $P -o perf.data -- sleep 10
sudo perf report -i perf.data --no-children --stdio --sort symbol -g none | grep -E '^ +[0-9]' | head -25
sudo perf report -i perf.data --no-children --stdio --sort symbol -G \
  -S 'objc_loadWeakRetained,emptyPool(arc_tls*, void*)' | head -80
```

Signatures:
- objc_loadWeakRetained + emptyPool + NSNotificationCenter removeObserver +
  nested NSMenu, NSWindow, NSMenuView dealloc: menu trees rebuilt and thrown
  away (observer purge is linear).
- `NSConnection handlePortMessage -> GSFFIInvocation -> -[X foo:]`: triggered
  by an incoming DO call; find the sender.

## 3. Count entry points with dprintf

Attaching stops the process briefly; keep runs short and let gdb detach itself:

```
set pagination off
set confirm off
handle all nostop noprint pass
dprintf -[GNUStepMenuImporter processApplicationMenuUpdateWithPayload:],"HIT processAppMenu\n"
dprintf -[GNUStepMenuImporter refreshMenuStateForWindow:],"HIT refreshState %lu\n",$rdx
continue
```

```sh
timeout -s INT 12 gdb -p $P -batch -x count.gdb > count.out 2>&1
grep -o 'HIT.*' count.out | sort | uniq -c | sort -nr
```

Reaching `storeApplicationMenu:` means the duplicate check (`isEqual:` on the
menu data) missed: the content really differs each time.

## 4. Find the flooding client

Only GNUstep apps with the Eau theme push menus. Count in each candidate:

```
dprintf -[Eau _pushApplicationMenu],"HIT push\n"
dprintf -[Eau macintoshMenuDidChange:],"HIT change\n"
dprintf -[Eau applicationDidBecomeActive:],"HIT active\n"
dprintf -[Eau verifyMenuClientRegistration],"HIT verify\n"
```

verify fires periodically by design; hundreds of change per 10 s is the flood.
Storms can be intermittent, so resample while Menu is busy. See what changes
without stopping the app:

```sh
for i in 1 2 3 4 5 6 7 8; do for w in $(xdotool search --pid APP_PID); do
  xprop -id $w WM_NAME | grep -v 'not found\|"Window"'; done; sleep 0.2; done | sort | uniq -c
```

`-[NSWindow setTitle:]` already skips identical titles, so stabilizing the
string in the client is enough (strip leading spinner symbols, ignore
unchanged titles).

## Pitfalls that kill session processes

- Never `kill -INT` the target to stop gdb: after detach the signal reaches
  the app and kills it. Use `timeout -s INT N gdb ...`, which signals gdb.
- Repeated `gdb -batch -ex "thread apply all bt"` sampling disturbs DO clients;
  prefer perf.
- Background `gdb ... &` with `continue &` prints nothing; run `continue` in
  the foreground under timeout. Write to a file before grepping: output of a
  killed gdb in a pipe is lost.
- Afterwards check `etime` of Menu, Workspace and WindowManager and report
  restarts.
- Do not restart a terminal to test: it may host your own session.

## Fix options, lowest risk first

1. Stop the pointless change in the client.
2. In Menu: store pushed menu data, build NSMenu only when shown (every reader
   of `menusByClient` must then build on demand).
3. In Eau: skip app-level pushes while the app has a key window (affects every
   app; relies on Menu asking for a re-push when the last window closes).

## The same storm costs memory

A rebuilt NSMenu brings an NSMenuView and two NSMenuPanel windows. An object
census (gnustep-memory-debugging) names it: NSMenuPanel:NSMenu = 2:1 is menu
building; thousands of GSMutableString with hundreds of NSMenuItem per minute
is menu data arriving from clients. It may only show on a busy desktop, not in
an empty test session.
