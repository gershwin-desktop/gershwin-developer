# Main-thread stalls

## Symptoms

UI dead for a while (often after start or after an action), then fine; low CPU
(not a spin) and it recovers (usually not a DO deadlock). Reports blame the one
control clicked while the whole app is frozen.

## Procedure

1. Reproduce in an isolated slot (gershwin-ui-testing); stalls often happen at
   startup.
2. Sample the main thread (attaching pauses briefly):

   ```sh
   P=$(pgrep -u uitest$N -x Menu)
   for i in 1 2 3 4 5 6; do sleep 5
     echo "$(date +%T) $(sudo gdb -p $P -batch -ex 'thread apply 1 bt 40' 2>/dev/null \
       | grep -oE 'in -\[[A-Za-z_]+ [A-Za-z:]+\]|hostWithName' | head -4 | tr '\n' ' ')"
   done
   ```

   Idle is `pollUntil:within:` / `NSApplication run`. The same other frame in
   consecutive samples is the stall.
3. After fixing, `thread apply all bt`: slow work on another thread, thread 1
   in the run loop.
4. Click with `xdotool mousemove X Y mousedown 1 sleep 0.2 mouseup 1`. A plain
   `click` on an open GNUstep menu can leave it tracking with the item
   highlighted and nothing performed (test artifact).

## Known cause: synchronous networking on the main thread

`NSURLConnection` (even the asynchronous delegate API) calls
`+[NSHost hostWithName:]` on the calling thread in
`-[_NSHTTPURLProtocol startLoading]`, and NSHost reverse-resolves every
address. A slow resolver costs seconds per request.

Fix without GCD: snapshot the inputs, fetch with `sendSynchronousRequest:` in a
`detachNewThreadWithBlock:` running a class method that touches no instance
state, return results with
`performSelectorOnMainThread:withObject:waitUntilDone:NO`, guard against
overlapping polls (a `_polling` and `_pollAgain` flag). BuildMonitor menu extra
in gershwin-components is the reference. Unauthenticated APIs rate-limit
quickly under repeated testing; that is not a bug.

## A panel that flashes and vanishes

Same report ("Configure does nothing"), different cause: something destroys the
window. `gdb -p <pid>`, `break XDestroyWindow`, `commands; bt 25; continue; end`
(check `xcb_destroy_window` in the WM too) while the user reproduces. Known
case: theme cleanup after menu tracking destroying every tall window of
Menu.app instead of only borderless dropdowns (read `_GNUSTEP_WM_ATTR` with
`xprop`). It may reproduce only on the real compositing desktop. A GNUstep
window whose X window is gone still reports `isVisible` YES: check
`xwininfo` on `[GSCurrentServer() windowDevice:<windowNumber>]`.

## Installing a menu extra

`gmake install` inside one extra's directory installs to
/System/Library/Bundles, leaving a stray duplicate. Install from the Menu
directory: `sudo gmake install GNUSTEP_INSTALLATION_DOMAIN=SYSTEM`.
