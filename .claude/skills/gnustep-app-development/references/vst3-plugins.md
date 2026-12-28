# VST3 plug-ins with a GNUstep GUI (Linux/X11)

Also applies to other host-embedded plug-ins with an X11 parent and host event
loop. The host gives only: an X window id
(`attached(parent, kPlatformTypeX11EmbedWindowID)`), a `Linux::IRunLoop` (fd
handlers, ms timers) queried from the `IPlugFrame` set via `setFrame` before
`attached`, and calls on its UI thread. No main loop, no window.

## Build

- SDK MIT from 3.8 (`github.com/steinbergmedia/vst3sdk`): submodules `base`,
  `cmake`, `pluginterfaces`, `public.sdk`;
  `-DSMTG_ENABLE_VSTGUI_SUPPORT=OFF`. Use CMake (`smtg_add_vst3plugin` makes
  the bundle; needs `project(... VERSION x.y.z)`).

```cmake
find_program(CLANGXX clang++ REQUIRED)      # libobjc2 needs clang
set(CMAKE_CXX_COMPILER ${CLANGXX})
set(CMAKE_OBJCXX_COMPILER ${CLANGXX})       # full path required
# project(X LANGUAGES C CXX OBJCXX); GS_FLAGS from gnustep-config --objc-flags
list(REMOVE_ITEM GS_FLAGS -MMD -MP)
# set_source_files_properties(<mm> COMPILE_OPTIONS "${GS_FLAGS};-fobjc-arc")
target_link_libraries(P PRIVATE sdk ${GS_GUI_LIBS} X11 -Wl,-z,nodelete)
```

- `-z nodelete`: libobjc2 cannot unregister classes; never unload.
- `SingleComponentEffect` needs
  `public.sdk/source/vst/vstsinglecomponenteffect.cpp` added (not in `sdk`;
  symptom: post-build `moduleinfotool` "dlopen failed").

## Boot and pump

```objc
[[NSUserDefaults standardUserDefaults] registerDefaults:@{@"GSSuppressAppIcon": @YES}];
[NSApplication sharedApplication];   // no -run, no -finishLaunching
```

- Lazily from `createView`/`attached` on the host UI thread: the first thread touching GNUstep becomes
  `mainThread`. No `GSInitializeProcess` needed. X connection:
  `[GSCurrentServer() serverDevice]`.
- Register GNUstep's X fd AND a ~16 ms timer with `IRunLoop` (Xlib may have
  queued events; timers and redraws need turns). Each runs:
  `while ((e = [NSApp nextEventMatchingMask:NSAnyEventMask untilDate:[NSDate distantPast] inMode:NSDefaultRunLoopMode dequeue:YES])) [NSApp sendEvent:e];`
- `-[XGServer getEventMatchingMask:...]` drains `XPending` first, so one
  pump handles everything that arrived.
- Tracking loops (drag, menu) block inside one call; fine.
- Refcount the pump (first `attached`, last `removed`).

## Embedding

Borderless `NSWindow`, `defer:NO`; X id via
`[GSCurrentServer() windowDevice:[window windowNumber]]`; set
`_XEMBED_INFO` (version 0, XEMBED_MAPPED); set frame origin to screen top-left
(backend converts root-relative, server reads parent-relative, so it lands at
0,0); `XReparentWindow(dpy, xid, parent, 0, 0)`; `orderFront:`.
Not `initWithWindowRef:`/`nativeWindow:` (no `XSelectInput`, no input).
`removed()`: `orderOut:`, reparent to root, close (host then destroys parent).

## Traps

1. Cut-off editor at GSScaleFactor != 1: host sizes pixels, view frame is
   points. Report `lround` of the window frame as `ViewRect`.
2. First click swallowed: subclass window, `canBecomeKeyWindow` YES, call
   `makeKeyWindow` on `NSLeftMouseDown` before super in `sendEvent:`.
3. Pop-ups misplaced after host moves: no ConfigureNotify for ancestor moves.
   On a second X connection (GNUstep drops foreign events) watch the host
   top-level (`XQueryTree` up to root child) with `StructureNotifyMask`,
   register its fd with `IRunLoop`, and on each event send the plug-in window a
   synthetic ConfigureNotify with root coordinates (`XSendEvent`; ICCCM
   4.1.5 makes the backend take them as root space).
4. Teardown inside `exit()` (Xlib I/O error handler): keep state on the heap,
   no static destructors.
5. Uncaught ObjC exception kills the host
   (`NSWindowServerCommunicationException`): every entry point in `@try` and
   `@autoreleasepool`.

## Parameters

GUI -> host: `beginEdit`, `setParamNormalized`, `performEdit`, `endEdit`.
Host -> GUI: call `UpdateHandler::instance()` once (else `addDependent` is a
no-op); `addDependent`/`removeDependent` on the parameter object in
`attached`/`removed`; implement `FObject::update`. `process()` is plain C++: no
ObjC, no allocation.

## Testing (never on the logged-in desktop)

```sh
Xvfb :57 -noreset -screen 0 1024x768x24 &
until DISPLAY=:57 xdpyinfo >/dev/null 2>&1; do sleep 0.1; done
DISPLAY=:57 xprop -root -f _XEMBED_INFO 32c -set _XEMBED_INFO 0  # editorhost interns only_if_exists: else "Could not create window"
```

- `validator <bundle>.vst3` (headless); `editorhost [--componentHandler]
  [--secondWindow] <bundle>` (second window proves two editors).
- `until xdotool search --name '^Editor$'`; `windowmove` before clicking
  (trap 3).
- SDK `SMTG_DBPRT*` silent on Linux: gdb dprintf on
  `Steinberg::Vst::EditorHost::ComponentHandler::performEdit`; use `NSLog` for
  ObjC internals.
- Close with a `WM_DELETE_WINDOW` client message, not `xdotool windowkill`
  (kills the connection, tests exit path instead of `removed()`).
- SDK 3.8.1 editorhost `platform/linux/runloop.cpp` is broken, patch before
  measuring: fds put in the write set (busy loop); `nfds` off by one;
  `handleTimersAndReturnNextFireTimeInMs` returns `noTimers` after early fd
  wake (timers stall); 0 ms timeout becomes block forever.

## Limits and shipping

- libs-back assumes top-level windows: `orderFront:` logs one `BadWindow` per
  open, and may treat the host parent as WM frame and set `_NET_WM_*` on it.
  Harmless so far; real fix is a libs-back foreign-parent patch.
- Host process inherits your `GSAppKitUserBundles`, theme and defaults under
  the host's process name.
- ObjC class names are process-wide: ship embedding glue once as a /System
  framework; each plug-in supplies only its NSView.
