# Idle CPU

Measure first (references/measuring.md).

## The syscall rate names the problem

```sh
sudo perf stat -e 'syscalls:sys_enter_poll,syscalls:sys_enter_writev,syscalls:sys_enter_recvmsg,syscalls:sys_enter_connect' -p $PID -- sleep 20
```

A sleeping run loop wakes at most a few hundred times a second. Thousands of
`poll()` per second is a busy-wait; thousands of `recvmsg` means something asks
the X connection "anything pending?" on every pass; any `connect()` on an idle
app means connections are opened in a loop. About 100 poll/s plus 40 writev/s
with nothing changing on screen means a timer or feedback loop.

## Trace poll timeouts, then group into bursts

```sh
sudo perf record -e syscalls:sys_enter_poll -e syscalls:sys_exit_poll -o poll.data -p $PID -- sleep 2
perf script -i poll.data | grep -o 'timeout_msecs: [0-9a-fx-]*' | sort | uniq -c
perf script -i poll.data | grep exit_poll | awk '{print $NF}' | sort | uniq -c
```

`timeout 0` returning 0 over and over: "check and return at once", nothing,
again. (-1 is a real idle wait.) Group zero-timeout calls into bursts (a gap of
a few ms ends one) and look at burst length, count and spacing. Short bursts at
exactly a timer's rate, separated by healthy sleeps, mean the loop spins just
before each timer fires: suspect the timeout computation, not the timer's work.

## App or library?

Run a second, unrelated GNUstep app in the same session and measure it the
same way. Plain app quiet while yours spins: the app. Both spin: the library.
Then write a minimal reproducer (one NSTimer and a port on the run loop); it
turns "App X is slow" into "every program with a repeating timer pays this".

To isolate one class, instantiate it directly against a private Xvfb with a
fixture it can never satisfy (a tracked pid that never shows a window) and
compare `strace -c` for 10 s before and after.

## Known causes and fix patterns

- Sub-millisecond waits truncated to zero in NSRunLoop
  (`(int)(ti * 1000.0)`), so every timer fire is preceded by a busy burst.
  Fix: round up with `ceil`
  (/Developer/Library/Patches/libs-base/nsrunloop-subms-wait-no-spin.patch;
  check it is in the installed library).
- A new thread and `XOpenDisplay` per query (Xauthority read, handshake,
  extension queries) on a fast timer. Fix: one persistent worker thread with a
  run loop fed by `performSelector:onThread:` so the Display is opened once;
  bound the number of scan attempts; stop the thread with the timer. Replace
  the lost `XCloseDisplay` with a flush, or requests that only reached the
  server through the close are lost.
- A worker run loop with no input source spins a whole core:
  `runMode:beforeDate:` returns at once when the mode has no sources or timers,
  and `performSelector:onThread:` hand-offs are never delivered. Fix: add an
  unused port before the loop:
  `[[NSRunLoop currentRunLoop] addPort: [NSPort port] forMode: NSDefaultRunLoopMode];`
  Symptoms: one thread at 100% after a trigger, handed work silently not done,
  and a "traffic dropped to zero" measurement that only means the work
  stopped. Verify the work still happens (counter, log, result on the main
  thread).
- A scan that never stops ("has this app shown a window yet") for apps that
  never will: back off (0.5, 1, 2, 4, cap 10 s), give up after a bound, stop
  on success. Watch for an app registering itself and scanning for its own
  windows.
- Pointer polling whose interval grows with distance from a target
  (`distance / speed`): a parked pointer keeps it fast. At rest the interval
  must reach the idle value a short way past the trigger radius. Make it a
  pure function of distance and unit-test it headless.
- Mount watching by timer re-reads mtab and statfs on every tick. Prefer
  events: `poll(POLLPRI)` on /proc/self/mounts (Linux), kqueue `EVFILT_FS`
  (FreeBSD); OpenBSD needs a plain, slow poll.
- Other patterns to look for: a message pump timer not invalidated by its Stop
  function; a `NSUserDefaults synchronize` poll armed in a shared framework and
  so running in every process that links it.
- A view redrawing at rest: `+[NSWindow _handleAutodisplay:]` high with a
  `drawRect:` under it and no pointer nearby. A uprobe on that drawRect counts
  it exactly. Every GNUstep app re-adds the autodisplay performer on each pass
  by design; a pending performer does not keep the loop awake, the limit date
  does.
- Dead timers in a mode the loop never runs: see gnustep-memory-debugging.
- Coalesce redraws: several sources ticking in one pass each queue a display;
  `cancelPreviousPerformRequests...` before `performSelector:afterDelay:0`.

## Replacing a poll timer with an input source

A private X connection pumped by a 50 ms `XPending()` timer is a self-made
busy-wait. Register an `ET_RDESC` input source on `XConnectionNumber(dpy)` and
drain while `XPending()` in `receivedEvent:type:extra:forMode:`.

- Do not also implement `runLoopShouldBlock:`: it is consulted on every pass
  and brings the floor back.
- XFlush trap: `XGrabKey`/`XUngrabKey` only queue. The old timer's
  `XPending()` flushed them as a side effect; without it, call `XFlush` after
  every grab and ungrab.

## Which request is in a writev

The first byte of an X `writev` buffer is the opcode (0x26 = QueryPointer, the
usual idle spam). Map the fd through /proc/<pid>/fd when a process has several
connections. Counting requests exactly: references/x-request-ab.md.

## Isolation trap

gdnc and gpbs are per user, not per DISPLAY. A test build started as the same
user on a private display shares live notifications and pasteboard with the
real session. Use a uitestN user.
