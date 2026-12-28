# Nested run loops and re-entrancy

A synchronous DO call waits for its reply in a nested run loop (`-[GSMessageHandle sendMessage:beforeDate:]` -> `runMode: NSConnectionReplyMode`) that also delivers other DO messages, distributed notifications and X input on the same thread.

## Re-entrancy: look up, create, insert

Code that looks up, creates, then inserts breaks if the create step can wait on DO (icon and metadata loading, NSWorkspace, fswatcher, ddbd): a nested handler for the same event runs in between, finds nothing and inserts its own object (example: two Dock icons for one launch).

Signs in a breakpoint trace: all hits on thread 1, yet a notification handler runs between the outer call's steps.

Fix: look again right before inserting, after everything that can wait, and reuse what is there. A flag blocking the nested call just loses its work.

Prove it deterministically by making the nested call yourself at the waiting point (isolated session only); waiting for DO timing does not reproduce reliably:

```
set $state = 0
break _i_<Class>__<outerSelector_parts_>
commands 1
  silent
  if $state == 0
    set $obj = $rdi
    set $p = $rdx
    set $n = $rcx
    set $state = 1
  end
  continue
end
break _i_<Class>__<createSelector_parts_>
commands 2
  silent
  if $state == 1
    set $state = 2
    disable 1 2
    call ((void(*)(void*,void*,void*,void*,int))objc_msgSend)($obj, ((void*(*)(const char*))sel_registerName)("handlerSelector:..."), $p, $n, 0)
  end
  continue
end
continue
```

Disable the breakpoints before the `call`, or gdb stops inside the called function. Method symbols are `_i_Class__sel_parts_` (`nm <binary> | grep`). The old build shows the duplicate, the fixed one does not.

## Three bugs from the nested loop

**First click after launch lost** (row highlights, selection only on the second quick click). `-[XGServer processEvent:]` called `initializeMouse` on the first ButtonPress, which registers with the distributed notification center (DO); the nested loop queued the mouse-up before the press appended its mouse-down. Fix: `Library/Patches/libs-back/first-click-order.patch` (initialize at server init). Proof: breakpoints at ButtonPress/ButtonRelease with `call (void)$M((void*)GSCurrentServer(), $S("_printEventQueue"))` (logs to the app's stderr) and `bt`: the release's backtrace runs through `NSConnection _sendOutRmc`. Reproduce with `xdotool mousemove X Y sleep 0.3 click 1` some seconds after a fresh launch; mousedown/sleep/mouseup does not reproduce.

**App stuck in `accept()`** in `-[NSMessagePort receivedEvent:type:extra:forMode:]`: the outer poll saw the listener readable, a nested loop accepted, then the outer loop handled its stale result on a blocking listener. `ss -xlp` shows the port with Recv-Q 0; every peer talking to that app over DO hangs too (even Quit). Fix: `Library/Patches/libs-base/nsmessageport-nonblocking-listener.patch` (test `Tests/base/NSMessagePort/listener.m`, must pass with no `LD_LIBRARY_PATH` to show the installed library has it).

**Shared proxy protocol clobbered:** `+connectionWithRegisteredName:host:` returns the process-wide cached connection and the same root proxy, so `setProtocolForProxy:` from two places overwrites each other; the app then fetches method signatures synchronously every time. Symptom: `-[NSDistantObject methodSignatureForSelector:]` in a hung backtrace. In a client use a private connection (`initWithReceivePort:[NSPort port] sendPort:[[NSPortNameServer systemDefaultPortNameServer] portForName:...]`), `oneway` methods and both timeouts. A local mirror of a remote protocol must copy `oneway`, or every call waits for the other process.

## Modal panel opened from a run loop performer: nothing redraws

Symptom: dialog looks dead (no scrolling, no button highlight, only Esc works) although events arrive and actions fire. Backtrace: below `runModal` sits `-[GSRunLoopPerformer fire]` <- `-[NSRunLoop(Private) _checkPerformers:]`. libs-base removed the whole pending batch from all modes before firing the first performer; `+[NSWindow _handleAutodisplay:]` sat in that batch and only re-queues itself when it fires, so no window redraws until the modal loop ends. Fix: `Library/Patches/libs-base/nsrunloop-nested-performers.patch` (test `Tests/base/NSRunLoop/nestedPerformers.m`). App code: never open a modal panel from a performer; use a timer or `performSelector:withObject:afterDelay:0 inModes:`.

An alert waiting as a timer or performer can also open inside a nested run loop (for example under `-[NSTask waitUntilExit]` during a DO request). The DO client then logs "waiting for reply" until the alert is closed.
