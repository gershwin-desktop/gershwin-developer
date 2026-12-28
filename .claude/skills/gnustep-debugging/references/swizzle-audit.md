# Auditing swizzles for inherited methods

Applies to theme categories, behavior bundles and any `+load` that swizzles AppKit. `class_getInstanceMethod` is recursive: if the class does not implement the selector, you get the superclass's Method. In libobjc2 a Method is the dtable slot and `method_exchangeImplementations` swaps only the imp fields, so exchanging or `method_setImplementation`-ing an inherited Method rewires that superclass for every class.

Failure modes:
1. **Infinite recursion.** A search field category exchanging `keyDown:` (which NSSearchField does not implement) patched NSResponder; `-[NSButton keyDown:]` -> `[super keyDown:]` -> the search field's replacement -> the button's own replacement -> original -> super ... until the stack dies.
2. **Silent global change:** NSMenuPanel inherits `setFrame:display:` from NSWindow, so a "menu clamp" clamped every window.
3. **Absent selector:** the swizzle never happens (dead code), e.g. `offsets:forStyleMask:` when libs-gui's selector is `offsets::::forStyleMask:`; `NSImage drawAtPoint:` (only `drawAtPoint:fromRect:operation:fraction:` exists); NSView `dragging*`/`*DragOperation:` methods (delivered only to views with registered types anyway, via `GSViewAcceptsDrag`).

## Safe patterns

Add the replacement under the original selector first; exchange only if the class defines it itself. `class_addMethod` checks non-recursively, so success means "not implemented here".

```objc
BOOL didAdd = class_addMethod(cls, origSel,
                              method_getImplementation(swizMethod),
                              method_getTypeEncoding(swizMethod));
if (didAdd)
  {
    class_replaceMethod(cls, swizSel,
                        method_getImplementation(origMethod),
                        method_getTypeEncoding(origMethod));
  }
else
  {
    method_exchangeImplementations(origMethod, swizMethod);
  }
```
Function-pointer style (keep the displaced IMP and call it):
```objc
static IMP override(Class cls, SEL sel, IMP replacement)
{
  Method m = class_getInstanceMethod(cls, sel);
  if (m == NULL)
    {
      return NULL;
    }
  IMP original = method_getImplementation(m);
  if (!class_addMethod(cls, sel, replacement, method_getTypeEncoding(m)))
    {
      method_setImplementation(m, replacement);   /* class owns it */
    }
  return original;
}
```
- Two bundles can stack on one method if both use this (both handlers run).
- Class methods: `class_getClassMethod`, or the metaclass via `object_getClass((id)cls)`; never mix them in a check.
- No `dispatch_once` (libdispatch is banned in Gershwin code, `+load` runs once per class anyway); a static BOOL suffices.
- Fail loudly on an absent method rather than ignoring NULL silently.

## Find candidates

```sh
grep -rn "method_exchangeImplementations\|method_setImplementation\|class_addMethod" *.m
awk '/^@implementation/{imp=$2} /^[-+] \(.*\) *setContentView:/{print imp, $0}' <libs-gui>/Source/NSDrawer.m   # who really implements it
```
Sites calling `class_addMethod` before the exchange are safe; direct `class_getInstanceMethod` -> exchange sites go to the detector.

## Runtime detector

`scripts/swizzle-audit.sh <pid> <list>` (list lines `Class selector 0|1`, 1 = class method) prints for each the own and superclass Method pointers and the current IMP symbol:
- **own != super:** class implements it, safe.
- **own == super:** inherited, the bug. Check even if code looks fine: after a correct fix a previously inherited method shows as own, which is how to verify.
- **both nil:** absent, dead swizzle.
`info symbol` shows which bundle or library owns the current IMP (theme, behavior bundle, stock libgnustep-gui); a file-static saved original can be checked the same way (`info symbol (long)s_orig_...`). gdb needs a cast on every runtime call. Attach only to an app in an isolated session.

## Prove the fix

A ~40 line probe app with the affected controls, calling `-keyDown:` with a synthesized event:
```objc
NSEvent *e = [NSEvent keyEventWithType: NSKeyDown location: NSZeroPoint
  modifierFlags: 0 timestamp: 0 windowNumber: [win windowNumber] context: nil
  characters: @"q" charactersIgnoringModifiers: @"q" isARepeat: NO keyCode: 0];
[searchField keyDown: e];   /* and the same on an NSButton */
```
For a scope bug assert the difference: give a bad origin to a plain NSWindow and to an `objc_getClass("NSMenuPanel")` instance; only the panel should be clamped. Keep the window in a property (ARC releases a local) and pass `-NSUseRunningCopy NO` if a copy of the app name is registered.
