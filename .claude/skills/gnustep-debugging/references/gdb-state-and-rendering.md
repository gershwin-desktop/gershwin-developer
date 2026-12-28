# Registers, object state, menu clicks, rendering

## Values in optimized code

Source-line breakpoints may never fire and locals are "optimized out". Break on the function address and read registers (x86-64 SysV):
- `self` rdi, `_cmd` rsi, then rdx, rcx, r8, r9.
- A struct of two doubles (NSPoint, NSSize): `$xmm0.v2_double[0]`, `$xmm1.v2_double[0]`.
- A struct larger than 16 bytes (NSRect) is on the stack: at entry `x/4fg $rsp+8`.
- Pointer argument (e.g. `cairo_matrix_t *`): `x/6fg $rsi`.

Never leave a hot function (cairo, objc_msgSend) permanently armed: the app crawls and drive_ui times out. Arm it from the interesting breakpoint; gdb forbids nested `commands`, so toggle a second breakpoint:

```
break *'-[CairoGState compositeGState:fromRect:toPoint:op:fraction:]'
break cairo_pattern_set_matrix
disable 2
commands 1
  silent
  printf "dest=%.4f,%.4f srcRect:\n", $xmm0.v2_double[0], $xmm1.v2_double[0]
  x/4fg $rsp+8
  enable 2
  continue
end
commands 2
  silent
  x/6fg $rsi
  disable 2
  continue
end
continue
detach
quit
```
Expression tracing is fine in the isolated session; on a live desktop stick to name-only dprintf and registers.

## Reading object state (one-shot attach, about a second)

```
set $M  = (void*(*)(void*,void*))objc_msgSend
set $M1 = (void*(*)(void*,void*,void*))objc_msgSend
set $S  = (void*(*)(const char*))sel_registerName
set $C  = (void*(*)(const char*))objc_getClass
printf "path=%s\n", (char*)$M($M((void*)0x<addr>, $S("path")), $S("UTF8String"))
printf "launched=%d\n", (int)(char)(long)$M((void*)0x<addr>, $S("isLaunched"))
set $v = $M1(obj, $S("valueForKey:"), $M1($C("NSString"), $S("stringWithUTF8String:"), "isBouncing"))
detach
quit
```
- Cast every runtime call or gdb refuses with "unknown return type".
- The object address is DriveUI `get_full_tree` column 9 (`objc:0x...`); `props` shows only enabled/state.
- In an optimized frame `self` may be gone; gdb then resolves `self` to the class symbol and `p self->_ivar` prints the class isa. Break at method entry and read through the runtime:
```
break -[Foo menu]
commands
  silent
  set $me = $rdi
  set $iv = ((void*(*)(void*,char*))class_getInstanceVariable)(((void*(*)(void*))object_getClass)($me), "_item")
  printf "item=%p\n", ((void*(*)(void*,void*))object_getIvar)($me, $iv)
  bt 6
  c
end
```
Put such blocks in a `-x` file; `commands` given with `-ex` stop after the first hit. A dprintf on a hot method (`-[NSMenuItem dealloc]`) slows a whole start past any timeout; use it only in small tools.
- Pointers like `0xa7d34e3d7a72f344` in backtraces are GSTinyString (8 ASCII chars in the pointer), not garbage.
- Never call struct-returning methods (`-frame`, `-visibleFrame`) with an objc_msgSend cast: without debug info the calling convention is wrong and kills the app. Log from the app or a probe tool instead.
- `call NSLog(...)` goes to the app's stderr, often /dev/null on a desktop (`ls -l /proc/<pid>/fd/2`).
- `readlink /proc/<pid>/exe` ending in "(deleted)": reinstalled since start, so line numbers differ. Symbolize an old build's crash: `git worktree add` the installed commit, build, `addr2line -f -e <binary> 0x<offset>`.

## Where does a menu click go?

Item clicked, action never runs (isolated session only; breakpoints call methods). Run the app under `gdb -batch -x script --args <app>`:

```
set breakpoint pending on
set pagination off
dprintf -[MyController openItem:],"@@ openItem\n"
break -[NSMenu performActionForItemAtIndex:]
commands
  silent
  set $M = (void*(*)(void*,void*))objc_msgSend
  set $S = (void*(*)(const char*))sel_registerName
  set $it = ((void*(*)(void*,void*,long))objc_msgSend)((void*)$rdi, $S("itemAtIndex:"), $rdx)
  printf "@@ perform idx=%ld target=%p action=%s enabled=%d\n", $rdx, $M($it, $S("target")), (char*)sel_getName((SEL)$M($it, $S("action"))), (int)(char)(long)$M($it, $S("isEnabled"))
  continue
end
break -[NSApplication sendAction:to:from:]
commands
  silent
  printf "@@ sendAction %s to %p %s\n", (char*)sel_getName((SEL)$rdx), (void*)$rcx, (char*)object_getClassName((id)$rcx)
  continue
end
run
```
- No `perform`: tracking never chose the item (see NSMenuView `_executeItemAtIndex:`; a submenu item fires its action only in NSMacintoshInterfaceStyle, which Eau sets).
- `enabled=0`: autoenabling or validation.
- `action=submenuAction:`: `-[NSMenuItem setSubmenu:]` replaced the action with that no-op.
- `sendAction ... to <addr> NSMenu` although you set a target: `-[NSMenuItem setMenu:]` retargets an item that already has a submenu to its menu. Order: `addItem:`, `setSubmenu:`, then `setAction:`/`setTarget:`.
- Right class but method does not run: the class lacks it (`doesNotRecognizeSelector` in the log) or the target is freed.
Compare with a working plain leaf item in the same run.

The action reaches the wrong object (item highlights, expected method never called): print `object_getClassName($rcx)` in `sendAction:to:from:`; the class names the culprit. Menu puts its system menu into every app's menu, and re-registering shortcuts of a cached D-Bus/GTK menu can re-target every item with a key equivalent (`MenuItemsWithShortcutsHandledBy` guards this). Reproduce imported-menu bugs with a dozen lines of PyGObject (menu bar plus accelerator) started with `GTK_MODULES=appmenu-gtk-module` and the slot's `DBUS_SESSION_BUS_ADDRESS`; activate it, another window, it again to take the cached-menu path.

## Scrolled text gets blurrier with every step

Soft text, worst where content traveled the most scroll steps, crisp again after scrolling back: cumulative resampling, not a missing background erase (libs-gui does propagate a transparent view's dirty rect to its opaque ancestor); freshly exposed lines are crisp. Chain: `-[NSClipView scrollToPoint:]` -> `-[NSView scrollRect:by:]` -> `NSCopyBits` -> `-[CairoGState compositeGState:...]` through a pattern with `CAIRO_FILTER_GOOD`. A flipped clip view (document `NSTextField` is flipped) with a fractional frame height converts the destination with that height, so the pattern translation gets a fraction and each copy blends rows. Fix the geometry: whole-pixel scroll view frames (Eau guards this with `t_AlertPanelScrolling`).

Measure instead of eyeballing: per text line in a screenshot crop, ratio of dark (<80) to mid gray (80-200) pixels; lower = blurrier. Crop from DriveUI's bottom-up screen_frame: top = screenH - (y + h).

## Is an animation smooth?

- Timer rate: break on the tick method and print `((double(*)(void*,void*))objc_msgSend)((void*)objc_getClass("NSDate"), (void*)sel_registerName("timeIntervalSinceReferenceDate"))`; compute mean and max gaps. Theme bundle methods are local symbols: `-[Class sel:]` stays pending, use `break _i_Class__sel_`.
- What actually moves: `ffmpeg -f x11grab -framerate 30 -video_size WxH -i <display>+X,Y -t 1 f%03d.png`, then compute per frame the horizontal shift minimizing the middle row difference. A steady timer can still show repeated frames (fix with a continuous pattern phase).
- `-[NSView cacheDisplayInRect:toBitmapImageRep:]` only copies the backing store; call `-display` first in tests.
- Pattern colors tile from the device origin; `setPatternPhase:` shifts them (fractions work); restore the old phase afterwards.
