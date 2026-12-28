# Debugging on the target

## Xorg busy on a NextBSD Pi 5

Xorg at high CPU on an idle desktop, main thread only, `truss -c -p <pid>`
shows almost no syscall time, Xorg.0.log says "Refusing to try glamor on
llvmpipe": FreeBSD's mesa-libs/mesa-dri (pulled in by xlibre-server) have no
v3d/vc4. Fix: `pkg install -r NextBSD NextBSD-mesa NextBSD-mesa-x11` (installs
to /usr/X11; FreeBSD mesa can stay), then `kill -TERM <Xorg>` (LoginWindow
respawns it and the session). Expect "glamor X acceleration enabled on V3D".

## Debuggers and crashes

- `lldb -b -p <pid>` attaches, but the process can die on `process continue`
  ("lost connection"): catch crashes another way. `lldb -b -s <cmdfile> --
  <prog>` for scripted runs. `nm` shows nothing for stripped base binaries.
- Use-after-free in a session app: `launchctl setenv NSZombieEnabled YES`, kill
  the app (launchd respawns it with that environment), unset afterwards. Look
  for "message sent to deallocated instance" in its log.
  `GNUSTEP_STACK_TRACE=YES` adds a stack to logged NSExceptions.
- Logs: `$HOME/Library/Logs/` (Menu.log; a respawn shows as a new pid). Crash
  logs in `/private/tmp/<App>.app.crash.log` may lack useful frames.
- Frozen menu bar with a stale clock: Menu's main thread is idle but stopped
  redrawing after an exception in `-[NSWindow _handleAutodisplay:]`; killing
  Menu makes gershwin-session respawn it. A temporary `@try` with `NSLog` around
  a view's drawRect finds which view holds the dead object. NSMenuView keeps its
  menu UNRETAINED: a subclass whose menu nothing else owns must retain it.

## Window content cut by the title bar height after session start

The window was created while no WindowManager ran, so libs-back knew zero
decoration offsets; after the reparent libs-gui was not told, and the next
`-setFrame:` takes the title bar height out of the content. Fixed by
`Library/Patches/libs-back/late-window-manager-frame.patch` in
gershwin-developer (check that the installed libs-back has it). Repro:
`launchctl remove io.github.gershwin-desktop.WindowManager`, start a probe app
creating a titled window with `defer:NO`, then
`launchctl submit -l io.github.gershwin-desktop.WindowManager -- /System/Library/Tools/WindowManager`
(`launchctl load` of the plist says "nothing found to load").

## Testing a private libs-back

Copy the built bundle to `$HOME/Library/Bundles/libgnustep-<name>-<ver>.bundle`,
rename the inner executable and NSExecutable, run the app with
`-GSBackend <name>`. If libXmu development files are missing, link test
programs with an empty stub `libXmu.a` on `LIBRARY_PATH`.
