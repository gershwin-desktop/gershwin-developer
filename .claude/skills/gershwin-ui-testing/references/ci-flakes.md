# Suite failures in CI (Linux and FreeBSD jobs)

## Read the log first

- Collect every failed job of the last runs and list `UITEST FAIL` per job. A
  build error is not a flake.
- Failures cascade: find the FIRST one. `[windows after X.uitest]` lists all
  windows; an unrequested one (Terminal, System Preferences) means that test
  launched it by accident and later tests type into it or it covers the
  Desktop. `write attempt failed - Broken pipe`, `port was invalidated`,
  `NSPasteboardCommunicationException` mean a DO peer (gpbs, a quitting app)
  went away.
- CI prints only the tail of session logs; derive timing from step timestamps.
- A passing test can hide the cause: check what it really proved.

## Replay locally

- Take the order from the log
  (`grep -o 'UITEST \(PASS\|FAIL\) [^ ]*'`), run it in that order in your slot
  with `run_uitest --drive-tool <tree>/drive_ui`, and record stray processes
  after each test.
- In-tree DriveUI.bundle: set the test user's `GSAppKitUserBundles` to it after
  the session is up and relaunch Menu and Workspace with `kill -9` (the session
  script forces the SYSTEM one); restore afterwards.
- Force English (`export LANG=C.UTF-8 LC_ALL=C.UTF-8`): sudo keeps `LANG`.
- Mimic 2 vCPUs (Linux): `taskset -c <a>,<b>` the session start and
  `taskset -a -p` all test-user processes and the loop.
- A patched tool or app can run from a world-readable copy without installing;
  build from an `rsync --exclude .git` copy when the shared tree has WIP.
- Others installing into `/System` during the run make apps crash in libobjc:
  check `find /System -newer <marker>`.

## Use-after-free without gdb changing the timing

gdb often hides the race, and a Workspace under gdb can make Menu abort (Xlib
"Unknown sequence number").

- Start the app with cwd in a directory the test user owns,
  `sudo prlimit --pid $PID --core=unlimited:unlimited` (sudo gives a hard core
  limit of 0), `core_pattern` `core`; loop the suspects until it dies, then
  `gdb -batch -ex bt <app> core`. (On BSD use `kern.corefile`.)
- `NSZombieEnabled=YES` names the class:
  "message sent to deallocated instance".
- Non-fragile ivars: gdb reads `obj->ivar` wrong. Use the offset symbol
  (`nm App | grep __objc_ivar_offset_Class.ivar`, base = `&main` - nm(main),
  `*(int*)(base+off)`, then `x/8gx`). GSMutableArray layout: isa, contents,
  32-bit count.
- In `-[NSNotificationCenter _postAndRelease:]`, `info locals` array `i[]`
  gives observer and selector.
- Object no longer in its owning container: removed and freed between lookup
  and use, meaning re-entrancy through a nested run loop (DO call, proxy
  release), not a simple over-release.

## Crash diagnostics in CI

`run-uitests.sh` uses `su -m` when root because `sudo -u` forces a hard core
limit of 0, so "no backtrace" proved nothing under sudo. With
`UITEST_CRASH_DIAGNOSTICS=1` apps get `CRASH_ON_ABORT=YES`, each launched
app's output goes to an `app-<App>.log` among the test results, run_uitest
prints how a vanished app ended, and `crash-backtraces.txt` is in the junit
artifact. Read these first when an app "is gone".

## Recurring cause patterns (check before rediscovering)

- Tests checking the file system right after a move confirmation: the move
  runs on a thread.
- Missing CI dependency (XTest library `libxtst` for drags).
- gpbs `--auto` exiting while clients are still connected (see
  `Library/Patches/libs-back/gpbs-auto-stop-count-all-clients.patch`).
- Re-entrancy in Workspace app termination through Dock update / proxy release.
- FreeBSD kqueue watchers report only "directory changed": new files missed.
- A background thread sharing an Xlib `Display` with the main thread
  ("[xcb] Unknown sequence number"): one connection per thread. In Menu a
  background thread never touches `[MenuUtils sharedDisplay]` (use the
  `...onDisplay:` variants).
- A short-circuited condition that skips reading a value (frame extents),
  causing stalls and position jitter.
- ARC apps: an NSWindow held by an ARC ivar needs `setReleasedWhenClosed:NO`
  (NSPanel and NSWindowController-owned windows already are NO), else crash on
  close/quit.
- A theme category that swizzles an inherited method (`keyDown:`) recursing
  until stack overflow. Prove with a tiny tool using `-GSTheme <path>` that
  sends the event.
- An app dying within a second of launch while Menu fetches its menu: Menu
  "forcing menu load", BadWindow on its monitor thread, WM "Could not resolve
  window ... for focus event", Dock progress never clears.
