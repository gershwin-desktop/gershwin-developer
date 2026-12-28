# Tracing events of a running app

Question answered: does input reach the code, and where does it stop? Works on a live desktop because it only reads; the user performs the input.

## Look first

- `drive_ui --pid P get_full_tree | awk -F'\t' '$1==1 && $7==0'` lists visible top-level windows (`EauAlertPanel` = themed NSAlert). Columns: 5 frame, 6 screen_frame (bottom-up), 7 hidden, 8 enabled, 9 object_id. A widget whose text has newlines spans lines, so its id is not on the first one. `xdotool getactivewindow getwindowpid` gives the owner.
- Take an all-thread backtrace. Look below `runModal` for a performer (modal from a performer) or `-[NSTask waitUntilExit]`/a DO handler (modal inside a nested loop), see reentrancy-nested-runloops.md.

## The trace script

Every dprintf must be a plain string: no argument expressions, no `condition`. An expression gdb cannot evaluate ("value has been optimized out") stops the inferior and aborts the script, freezing the app.

Line numbers drift; find them first: `grep -n "case ButtonPress:\|case ButtonRelease:\|case KeyPress:" libs-back/Source/x11/XGServerEvent.m` and in libs-gui `NSApplication.m` `-runModalSession:` the `ASSIGN(_current_event, event)` line (accepted) and the `[self sendEvent: _current_event]` block (dispatched). gdb prints where each dprintf landed.

```
set pagination off
set confirm off
set breakpoint pending on
handle SIGINT stop print nopass
dprintf XGServerEvent.m:<press>,"X ButtonPress\n"
dprintf XGServerEvent.m:<release>,"X ButtonRelease\n"
dprintf XGServerEvent.m:<key>,"X KeyPress\n"
dprintf NSApplication.m:<accept>,"MODAL accept\n"
dprintf NSApplication.m:<dispatch>,"MODAL dispatch\n"
dprintf '-[EauAlertPanel sendEvent:]',"EAU sendEvent\n"
dprintf '-[NSControl mouseDown:]',"NSControl mouseDown\n"
dprintf '-[NSTextField mouseDown:]',"NSTextField mouseDown\n"
dprintf '-[NSScroller mouseDown:]',"NSScroller mouseDown\n"
dprintf '-[NSScrollView scrollWheel:]',"NSScrollView scrollWheel\n"
dprintf '-[NSCell trackMouse:inRect:ofView:untilMouseUp:]',"NSCell trackMouse\n"
dprintf '-[EauAlertPanel buttonAction:]',"EAU buttonAction\n"
dprintf '-[NSApplication stopModalWithCode:]',"APP stopModalWithCode\n"
dprintf '-[NSApplication abortModal]',"APP abortModal\n"
info breakpoints
continue
detach
quit
```

Adapt the handlers to the suspect widget (its window's `sendEvent:`, `keyDown:`, the action). Name-only dprintfs (`dprintf -[NSView scrollRect:by:],"..."`) show which code path runs at all.

## Running it

```sh
sudo timeout -s INT 300 gdb -p $P -batch -x trace.gdb > trace.log 2>&1 &
sleep 6; grep -E "^Dprintf|Error" trace.log     # all breakpoints placed?
```

- `timeout -s INT` makes gdb interrupt, then `detach` and `quit` from the script. Without `handle SIGINT stop print nopass` the app receives SIGINT on detach and quits.
- Stop early by signaling the gdb process once: `sudo kill -INT <gdbpid>`. Not `pkill -f "gdb -p $P"` (also matches the sudo wrapper, which forwards a second interrupt that reaches the app even with nopass). Do not kill every `gdb` by name; others may be debugging.
- dprintf output is buffered: the log is empty until gdb exits.
- Ask the user for a fixed input sequence, then stop gdb.
- A gershwin-session app that dies meanwhile is restarted (new pid); a gdb-stopped process is not affected by the supervisor's CPU watchdog.

Collapse mouse noise:
```sh
grep -E "^(X |MODAL|EAU|NS|APP)" trace.log | awk '
  $0=="MODAL accept"||$0=="MODAL dispatch"||$0=="EAU sendEvent" {n[$0]++; next}
  { if (length(n)) printf "   (%d accept, %d dispatch, %d eau)\n",
      n["MODAL accept"], n["MODAL dispatch"], n["EAU sendEvent"]; delete n; print }'
```

## Reading the trace

| Trace shows | Meaning |
|---|---|
| no `X ButtonPress` | never reached the app: WM grab, another window on top, input shape |
| X event, no `MODAL accept` | modal session discards it: not the modal window and not `worksWhenModal` |
| accepted, no handler | hit test, first responder, routing in the window |
| handler fires, nothing changes on screen | model changes, window not redrawn (see reentrancy-nested-runloops.md, performers) |
