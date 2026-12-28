# A window that never shows again

## Symptom and cause

A menu extra or other menu, dropdown or panel worked, then only highlights its
item or does nothing until the app restarts (or clicks alternate open and close
with nothing visible). AppKit reports `isVisible` / `isAttached` YES while no X
window is mapped. Something outside AppKit (theme code, raw Xlib, another
client) destroyed, withdrew or unmapped the X window of a live NSWindow; AppKit
keeps the old id.

Rule: never destroy an X window you did not create. Code that must hide menu
windows withdraws them (libs-back sees the UnmapNotify and can map again), as
`_gb_withdrawX11MenuWindows` in the Eau repository's
`Behaviors/NSMenu+GB.m` does after menu tracking; destroying them there broke
every open menu-bar dropdown.

## Diagnose

1. App log: bursts of `BadWindow` with request code 8 (MapWindow), plus 12
   (ConfigureWindow) and 18 (ChangeProperty). That alone proves a dead id.
   A desktop session may log to the console, test slots to their log files.
2. Passive X side: `xwininfo -root -children`, filtering viewable top-level
   windows just below the bar with height > 40. `xdotool search --pid` finds
   nothing where `_NET_WM_PID` is missing.
3. Track one dropdown id across the trigger: `xwininfo -id $W` goes from
   `IsViewable` to "No such window".
4. AppKit side, read-only gdb (one-shot `-batch`, `detach`), with typed casts:
   ```
   set $send = (void*(*)(void*,void*,...))objc_msgSend
   set $sel  = (void*(*)(const char*))sel_registerName
   set $m = $send($view, $sel("menu"))
   ```
   then `$send(sub, $sel("isAttached"))`, `$send(win, $sel("isVisible"))`.
   NSRect returns need `objc_msgSend_stret` into a malloc'd buffer:
   ```
   call ((void(*)(void*,void*,void*,long))objc_msgSend_stret)($b,$v,(void*)sel_registerName("rectOfItemAtIndex:"),$i)
   ```
   Frames are points: multiply by GSScaleFactor to compare with X pixels.
5. Break on `-[NSWindow _terminateBackendWindow]`: if it never fires, someone
   else destroyed the window. Grep theme, app and WM for
   `XDestroyWindow|xcb_destroy_window|XWithdrawWindow|XUnmapWindow`.

If the wrong item seems to open, compare `rectOfItemAtIndex:` with the click x
before blaming geometry; a wedged dropdown can look like that.

## Reproduce in a slot

1920x1080 Xvfb; see gershwin-ui-testing. Probe:

```sh
xdotool mousemove $X 11 sleep 0.2 mousedown 1 sleep 0.2 mouseup 1; sleep 1.2
# count viewable top-level windows at y 20..30 with height > 40
```

Run sequences each starting with nothing open (click the desktop): extra, app
menu, extra, extra; extra, desktop, extra; switching between extras. A broken
build gives zero forever after the trigger.

Test an uninstalled theme by copying it to a directory the test user can read,
`defaults write NSGlobalDomain GSTheme <dir>/Eau.theme` as that user only,
restarting the session and proving it loaded (`grep <dir> /proc/<pid>/maps`);
delete the default afterwards. A/B each part of a fix separately; extra cleanup
steps often prove unnecessary.

## Caution on a live desktop

Only click what was asked for; do the rest in a slot. gdb breakpoint sessions
(e.g. interrupted by `timeout`) can kill the inferior, so keep them to your own
processes. A session app started by hand may no longer be supervised and will not
restart if killed; be ready to start it again, e.g.
`cd / && /System/Library/CoreServices/Applications/Menu.app/Menu >/dev/null 2>&1 &`.
