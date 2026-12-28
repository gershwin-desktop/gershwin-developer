# Hung test tools

Symptom: a suite stops at one tool: no output, near 0% CPU. Typical for AppKit tests on a private Xvfb, where nobody can click a panel away.

1. `pgrep -af 'obj/t_'`; pick the PID by command line.
2. `gdb -p <pid> -batch -ex 'set pagination off' -ex 'thread apply all bt 30' 2>&1 | grep -v '^\[New\|^Reading' > bt.txt` (sudo if ptrace is refused; `kernel.yama.ptrace_scope`).
3. Read the main thread bottom-up to the first frame of your code.

| Stack shows | Cause and fix |
|---|---|
| `-[NSApplication runModalForWindow:]`, `NSRunAlertPanel`, uncaught exception handler | An assertion or `[NSException raise:]` fired and AppKit waits on its alert. Fix the assertion or code, not the panel |
| `-[NSRunLoop runMode:beforeDate:]` from test code | Waiting for an event that never comes; add a deadline and FAIL on it |
| `XNextEvent`, display open | First AppKit call without a display (see gnustep-testing) |
| `_ensureMenuServerConnection` -> `rootProxy` | Eau theme waiting for Menu; run with `-GSTheme GNUstep` (gnustep-testing) |
| `pthread_cond_wait`, `NSConnection` | See do-deadlocks.md |

Make the runner fail instead of hanging: `timeout -k 10 120 ./obj/$t` (a modal loop may ignore TERM; KILL follows). Report exit 124/137 as a failure naming the tool.

After the fix run the tool alone, then the suite, and check no stray test process remains; kill only PIDs you identified.
