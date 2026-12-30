A class loses its subclasses when the library of a subclass is initialized before the library of the superclass. Methods that are added to the superclass later (a category in a bundle that is loaded afterwards, `class_addMethod()`) then reach the superclass and not the subclass, once the subclass has a dispatch table of its own.

With the v2 ABI the `super_class` pointer of a class refers to the superclass structure itself. `objc_resolve_class()` follows it without checking that the superclass has been loaded: it resolves a class that is not in the class table and whose selectors are not registered yet, and links the subclass into its `subclass_list`. When the library of the superclass is loaded afterwards, `objc_load_class()` sets `subclass_list` to `NULL`. The early resolution also takes a class that is not in the list of unresolved classes out of that list, which sets the head of the list to `Nil`.

The order of the initializers is the run-time linker's choice when the library of the subclass does not name the library of the superclass as needed. We saw this on NetBSD 11.1 with a framework that was not linked against libgnustep-gui: its `NSWindowController` subclass did not get a method that a theme bundle added to `NSWindowController` with a category, and the application stopped with "does not recognize".

To reproduce on any ELF system, make the library of the superclass need the library of the subclass, so that the latter is initialized first:

```objc
// classes.h
#import <objc/runtime.h>
__attribute__((objc_root_class))
@interface Super { id isa; }
+ (id)new;
- (int)one;
@end
@interface Sub : Super
- (int)two;
@end
```

```objc
// Super.m
#import "classes.h"
@implementation Super
+ (id)new { return class_createInstance(self, 0); }
- (int)one { return 1; }
@end
```

```objc
// Sub.m
#import "classes.h"
@implementation Sub
- (int)two { return 2; }
@end
```

```objc
// main.m
#import "classes.h"
#include <stdio.h>
static int added(id self, SEL _cmd) { return 42; }
int main(void)
{
  id sub = [Sub new];
  SEL late = sel_registerName("late");

  [sub two];	/* Sub now has a dispatch table of its own. */
  class_addMethod(objc_getClass("Super"), late, (IMP)added, "i16@0:8");
  printf("Super responds: %d, Sub responds: %d\n",
    class_respondsToSelector(objc_getClass("Super"), late) != 0,
    class_respondsToSelector(objc_getClass("Sub"), late) != 0);
  return 0;
}
```

```sh
F="-fobjc-runtime=gnustep-2.0 -fPIC"
clang $F -shared Sub.m -o libSub.so -lobjc
clang $F -shared Super.m -o libSuper.so -L. -lSub -lobjc
clang $F main.m -o t -L. -lSuper -lSub -lobjc -Wl,-rpath,.
./t
```

Before the change this prints `Super responds: 1, Sub responds: 0`, after it `Super responds: 1, Sub responds: 1`.

The change makes `objc_resolve_class()` return `NO` while no class of the superclass's name is in the class table. The class stays in the list of unresolved classes, and `objc_resolve_class_links()` resolves it after the load that brings the superclass. A superclass made with `objc_allocateClassPair()` is not in the table before it is registered and is resolved as before.
