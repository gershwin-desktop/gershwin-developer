# Building GNUstep code with ASan

```sh
. /System/Library/Makefiles/GNUstep.sh
cd <repo>/<App>
gmake clean
gmake ADDITIONAL_OBJCFLAGS="-fsanitize=address -fno-omit-frame-pointer -g -O1" \
      ADDITIONAL_CFLAGS="-fsanitize=address -fno-omit-frame-pointer -g -O1" \
      ADDITIONAL_LDFLAGS="-fsanitize=address"
```

- `-O1 -g`: -O0 is too slow, -O2 inlines away wanted frames.
- gmake does not echo flags; verify:
  `make --eval 'pf: ; @echo "[$(ADDITIONAL_OBJCFLAGS)]"' pf` and
  `nm -D <binary> | grep __asan_init`.
- Build in a scratch clone, never in a checkout others build or install from.
  Install nothing from an ASan build.
- Linked libraries are not instrumented: their allocations are tracked, their
  own overflows are not. Rebuild only the suspect library into a private
  prefix and put it first with `LD_LIBRARY_PATH`. Helper libraries loaded from
  the installed prefix are otherwise never tested.
- Tests: put the flags in `GNUmakefile.preamble` (gnustep-tests regenerates the
  GNUmakefile). An abort fails the test.
- Check `free -m` first and do not run beside other heavy builds.

## Makefiles that ignore the flags

A makefile assigning `ADDITIONAL_OBJCFLAGS =` overrides command line and
environment, and sub-makes started with `MAKEFLAGS=` lose command line
variables (only the main tool gets instrumented). Wrap the compiler instead
(config.make resolves `CC = clang` through PATH):

```sh
mkdir -p $EV/bin/wrap
printf '#!/bin/sh\nexec %s -fsanitize=address -fno-omit-frame-pointer -g "$@"\n' "$(command -v clang)" > $EV/bin/wrap/clang
chmod +x $EV/bin/wrap/clang
. /System/Library/Makefiles/GNUstep.sh
PATH=$EV/bin/wrap:$PATH gmake messages=yes
nm -D <tool> | grep -c __asan_report
for b in <bundles>; do nm -D $b/<name> | grep -c __asan_; done   # every one > 0
```

## The dlopen trap

The runtime must be loaded first. Bundles (themes, menu extras, DriveUI,
GershwinBehaviors) are dlopen'ed: if the executable is not linked with
`-fsanitize=address`, start it with
`LD_PRELOAD=$(clang -print-file-name=libclang_rt.asan-x86_64.so)` (adjust the
arch; `libasan.so` for gcc), and instrument the bundle under test too.
`ldd <exe> | grep -i asan` shows which case applies. Use the runtime of the
compiler that built the binary, or it aborts at start.

## Stress recipe for Menu

- Copy `Menu.app` with a `MenuExtras/` directory beside it: extras next to the
  app load first, and the first bundle with an identifier wins.
- `ASAN_OPTIONS=detect_leaks=1:abort_on_error=0:halt_on_error=0:log_path=...:detect_stack_use_after_return=1:fast_unwind_on_malloc=0:malloc_context_size=30`
- Open and close every menu, submenu and extra many times; change
  GSScaleFactor live with menu and search open; feed the search box odd queries
  (empty, very long, format specifiers); launch, quit, SIGSEGV, SIGTERM,
  SIGSTOP apps, including apps without menus; GTK apps with fast changing
  dbusmenus; `xrandr --fb` while a menu is open.
- Check with `pgrep -a` and `/proc/<pid>/exe` that the instrumented binary is
  the one running.
- A one-off `NSLockException` from libs-base frames can follow an app killed
  while connected over DO; catch with a breakpoint on `objc_exception_throw`.
