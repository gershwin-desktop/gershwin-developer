# Runtime pitfalls and debugging

## Crashes and symptoms

- `Can not determine type information for -[C m]`: stale
  `/System/Library/Libraries` copy shadows the bundle's (`LD_LIBRARY_PATH`
  beats rpath). Remove it; `ldd` must show the intended path.
- Dies silently: SIGSEGV. Use gdb/lldb, do not look for an exception log.
- `objc_msgSend` and `_fpret` are aliases in libobjc2: an ordinary send.
- Break on exceptions: `set breakpoint pending on`, `break
  objc_exception_throw` (not `__cxa_throw`).
- Deferred-action races: `performSelector:afterDelay:0` plus
  `performSelectorOnMainThread:` from workers interleave differently than on
  macOS (acting on emptied arrays, closed windows). Guard with a state flag and
  re-verify.
- Heap corruption/malloc abort far away: NSCell copies bitwise (NSCopyObject)
  and libobjc2, unlike the Apple runtime (`fixupCopiedIvars`), does not retain
  ARC ivars of the copy. In `-copyWithZone:` (add
  if missing) `memset` each object ivar of the copy (no release), then assign.
  valgrind: `Address ... free'd by .cxx_destruct`.
- Stack overflow in `NSClipView viewFrameChanged:` at GSScaleFactor != 1:
  float column widths slightly exceed the clip view, autohiding scrollers flip
  forever. Test at the scale in use.
- A theme/shim category REPLACES the method of the same selector (`[super]`
  skips it), e.g. image buttons showing "Button"; a swizzled inherited
  `keyDown:` reaching every control. Swizzle with `class_addMethod` first.
- libs-gui gaps (check current source): `-[NSDockTile release]` frees ivars
  (ARC crash; should be dealloc); `NSToolbarItem _layout` pushes nil image into
  custom views; no disclosure bezel.
- `NSInternalInconsistencyException` in drawing (e.g. `unlockFocusNeedsFlush`
  during progress indicator teardown) is caught by the run loop: benign, do not
  change upstream drawing.

## Flaky SIGSEGV in drawing

Gradient/bezel/progress drawing with freed `NSGraphicsContext`, usually around
teardown or fast completion: theme or GNUstep, not the app. Confirm backtrace
(isa garbage), run several times with the theme unloaded. A freed
`currentContext` from save/restore imbalance is system-level: no app
workaround.

## Debugging and testing

- `gdb -p <pid>` or `gdb -batch -ex run`; loop for deterministic bugs.
  Breakpoint `commands` blocks can kill batch gdb: print-and-continue or break
  at the crash and read registers.
- `drive_ui` (skill gershwin-ui-testing): widget tree, `click --text "..."
  --class NSButton`, check windows.
- Generic-looking error dialog: nib text field outlet not connected, message
  never shown.
- "Hang" may be a modal waiting: check the tree first.
- UI tests touch your real defaults (GNUstep ignores `HOME`): back up
  `$HOME/Library/Preferences/<App>.plist` and restore; old-style `defaults
  write` turns numbers into strings and can make the app drop data.
