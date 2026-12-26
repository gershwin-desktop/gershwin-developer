Terminate on SIGTERM and SIGINT from the run loop

The x11 and headless backends call `-[NSApp terminate:]` straight from their SIGTERM/SIGINT handler. That is not async-signal-safe: when the signal lands while the main thread is inside `malloc()` or waiting for an X reply, `-terminate:` re-enters the allocator or Xlib and the application hangs for good instead of quitting. We saw this with `kill <pid>` on an application that was busy drawing (backtrace: `xcb_wait_for_reply` <- `_XReply` <- `-[XGServer windowlist]` <- `-[NSApplication terminate:]` <- signal handler).

The new test `Tests/server/terminatesignal.m` sends SIGTERM to a child while it allocates, on another thread, twice, and inside a modal session, and records where `-terminate:` ran. On master:

```
Failed test:       terminatesignal.m:300 ... -terminate: runs from the run loop, not inside the signal handler (reported "S")
Failed test:       terminatesignal.m:307 ... -terminate: runs on the main thread when another thread got the signal (reported "T")
Failed test:       terminatesignal.m:314 ... a second SIGTERM during termination does not run -terminate: again (reported "S")
Failed test:       terminatesignal.m:321 ... -terminate: runs from the modal session's run loop (reported "S")
```

With this change all 8 tests pass (run twice each, under `xvfb-run -a` with `-GSTheme GNUstep`). The test runs on the x11 server only: the wayland backend installs no handler for these signals, and on the headless backend the process left `-run` instead of exiting after `-terminate:` had run from the run loop, which is outside this change.

The handler now only writes a byte to a non-blocking pipe; the main run loop watches the read end in the default, modal panel and event tracking modes and calls `-terminate:` from there, once, on the main thread.

cc @pkgdemon

