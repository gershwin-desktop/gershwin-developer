# X round trips and flushes

Every round trip wakes the client and the X server, so idle Xorg CPU mostly
comes from clients polling or asking again. Attribute, fix, measure after.
All steps are passive. `$T` is a private scratch dir.

## Who waits for replies

Xlib and xcb round trips both end in `xcb_wait_for_reply`:

```sh
W=$(readlink /proc/$(pgrep -u $USER -x WindowManager)/exe)
L=$(ldd $W | awk '/libxcb.so/{print $3}')
sudo perf probe -q -x $L xcb_wait_for_reply
sudo perf record -q -e probe_libxcb:xcb_wait_for_reply -g --call-graph dwarf,16384 \
  -p $(pgrep -u $USER -x WindowManager) -o $T/rt.data -- sleep 20
sudo perf report -q -i $T/rt.data --stdio --no-children -g caller,0.5,callee --percent-limit 5
sudo perf probe -q -d 'probe_libxcb:*'
```

The first level below the probe is the method to fix. GNUstep method symbols
show up without debug builds. A probe on libxcb may create two points (PLT
stub and function), so compare callers by share, not absolute count. For
requests without replies record `syscalls:sys_enter_writev` with stacks.

## Who calls poll (flushes)

Every `xcb_flush()` ends in poll + writev, waking the server with no reply.

```sh
sudo perf record -q -e syscalls:sys_enter_poll -g --call-graph dwarf,16384 -o $T/pc.data -p $PID -- sleep 5
sudo perf report -q -i $T/pc.data --stdio --no-children -g caller,0.5,callee --percent-limit 3
```

Flushes that outnumber the paints that should carry them are the signature of
a flush inside a per-event handler.

## How often a method runs

Method symbols are local, so probe by address:

```sh
A=$(nm $W | awk '/_i_URSCompositingManager__findParentFrameWindow_$/{print $1}')
sudo perf probe -x $W -a "fpfw=0x$A"
sudo perf stat -e 'probe_WindowManager:fpfw' -p $PID -- sleep 5
sudo perf probe -q -d 'probe_WindowManager:*'
```

## A/B in a slot

Alternate old and new (old, new, old, new) under a fixed synthetic load: e.g.
a few hundred unmapped root windows, one InputOnly window, a client damaging
at a steady rate (scripts/damager.c:
`cc -O2 damager.c -o damager -lX11`), a client retitling a few times a second,
windows created and destroyed at a steady rate. Report client CPU, Xvfb CPU
and round trips per paint. Build the old side from a detached worktree
(`git worktree add --detach $T/old <commit>`). Xvfb shows round-trip and CPU
wins but not GPU cost; real Xorg numbers need an install on the live desktop,
which needs the user's permission.

The built WindowManager exits at once on a bare Xvfb outside a session. Start
a whole isolated session (Library/Scripts/uitest-session.sh) and swap the WM
in it, run it in the foreground into a log, and check `pgrep -u uitest<N>`
before measuring. If that is impossible, prove the change with a call-counting
unit test (references/compositor.md) and say that only the live "before" was
measured.

## Patterns that caused idle traffic

- Polling because the event path is dead. `XGetWindowAttributes`,
  `XQueryTree`, `XGetClassHint`, `XGetWMName` return NONZERO on success;
  `== Success` (0) inverts the check. Look for inverted checks wherever a poll
  "keeps things working".
- Retrying an untrackable window on every paint (InputOnly): remember
  negatives, clear them on DestroyNotify (ids are reused).
- `GetAtomName` per PropertyNotify: atoms never change while the server runs,
  cache both directions.
- Re-rendering an unchanged title: one retitle arrives as several notifies
  (WM_NAME, _NET_WM_NAME, frame copy). Compare first.
- `XSync` after every request. If the last request waited for its reply, all
  earlier errors have arrived (replies are ordered):
  ```objc
  if (LastKnownRequestProcessed(dpy) != NextRequest(dpy) - 1)
    {
      XSync(dpy, False);
    }
  ```
- A QueryTree per tracked window on every DestroyNotify. Answer from tracked
  state: untracked window means empty group; keep parent ids current from root
  SubstructureNotify; for a destroyed window only the cache can still link it.
  Ids of a dead client are reused by the next one, so drop stale entries.
- A flush at the end of a per-DamageNotify handler although the event loop
  already batches events and flushes once, then paints and flushes again.
  Check that every other caller still schedules something that flushes.
- A full redraw from a timer per item: one query round per window per icon.
  Take one snapshot per round (references/x-request-ab.md).

## Events stranded in XCB's queue

While `xcb_wait_for_reply` waits, libxcb reads everything the server sent,
including events, into its queue. The socket is then empty, so `poll()` on the
fd never reports them; they sit until unrelated input arrives (symptom: maps or
damage handled seconds late, e.g. while a timer polls the keymap).

Rule: after every round trip made outside the event loop (timers), drain with
the loop's `-processAvailableXCBEvents` (it uses `xcb_poll_for_event`, which
returns queued events without touching the socket). Find candidates by
grepping timer callbacks for `_reply(`.

Different symptom: a closed connection is at EOF, `poll()` reports it readable
forever and `xcb_poll_for_event` returns NULL at once, a 100% spin. Check
`xcb_connection_has_error` first and treat it as fatal in every such loop.
