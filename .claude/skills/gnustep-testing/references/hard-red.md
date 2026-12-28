# Making hard bugs fail a test

## Use-after-free (zombies)

A freed object may or may not crash, so assert on the zombie message: GNUstep prints `*** -[Class sel]: message sent to deallocated instance 0x...` to stderr. `NSZombieEnabled` is read in `+initialize`, which library constructors trigger before `main`, so re-exec with it set, capture stderr around the block and assert the text is absent:

```objc
int main(int argc, char **argv)
{
  if (getenv("NSZombieEnabled") == NULL)
    {
      setenv("NSZombieEnabled", "YES", 1);
      execv(argv[0], argv);     /* relative argv[0]: keep the cwd */
      perror("execv");
      return 1;
    }
  ...
}
/* dup2 fd 2 onto a mkstemp file around block(), read it back, unlink */
```
Model real ownership or the test stays green: build the object in its own autorelease pool, owned only by what owns it in production; the delegate stand-in must do what the real delegate does (e.g. move items between menus, not swap menus); load the real swizzles (`#include "../../MenuItemSubmenuSwizzle.m"`). Confirm with gdb (`dprintf -[NSMenuItem dealloc]`, breakpoints in the stand-in) that the re-entry happens before trusting green.

## Over-reads (ASan, one tool only)

```makefile
ifeq ($(findstring openbsd,$(GNUSTEP_TARGET_OS)),)
t_X_OBJCFLAGS += -fsanitize=address
t_X_LDFLAGS += -fsanitize=address
endif
```
OpenBSD has no ASan runtime. Never put `-fsanitize` into a directory's `ADDITIONAL_OBJCFLAGS`.

## A load that may crash

Recursive or cyclic input (a cyclic `.DS_Store`) can stack-overflow. Run the load in a forked child: "killed by signal 11" is RED, clean return GREEN.

## Kernel events

Feed an inotify/kqueue handler real bytes: open a fd on a temp directory, delete something, read what the kernel produced. A hand-built struct can be wrong in ways only the kernel reveals.

## Races

Stress with e.g. 8 threads hammering the unlocked code (consistency assertion of GSMutableDictionary, message to deallocated instance) counts as RED. Run GREEN three times; races pass by luck.
