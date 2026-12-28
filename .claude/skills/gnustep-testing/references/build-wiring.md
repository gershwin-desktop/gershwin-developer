# Build wiring

## Layout

`Tests/` mirrors the source layout (`Tests/FileViewer/` for `Workspace/FileViewer/*.m`, `Tests/FSNode/` for `FSNode/*.m`): one directory per source directory, one tool per concern.

```
Tests/<SourceDir>/
  GNUmakefile            # TEST_TOOL_NAME and per-tool *_OBJC_FILES
  GNUmakefile.preamble   # include dirs, extra sources, libs
  t_<Unit>_<Group>.m
```

```makefile
include $(GNUSTEP_MAKEFILES)/common.make
TEST_TOOL_NAME = t_Foo t_Bar
ADDITIONAL_CPPFLAGS += -I$(GNUSTEP_MAKEFILES)/TestFramework
t_Foo_OBJC_FILES = t_Foo.m
t_Bar_OBJC_FILES = t_Bar.m
-include GNUmakefile.preamble
include $(GNUSTEP_MAKEFILES)/test-tool.make
```
Every name in `TEST_TOOL_NAME` needs both its `_OBJC_FILES` line and the `.m` file. `gmake check` is not wired up: build with `make`, run `./obj/t_*` (or use gnustep-tests, runner.md). `-Wno-deprecated` in `ADDITIONAL_OBJCFLAGS` keeps GUI calls quiet.

Preamble:
```makefile
ADDITIONAL_INCLUDE_DIRS += -I../../Workspace/FileViewer -I../../DSStore
t_Foo_OBJC_FILES += ../../DSStore/DSStore.m ../../DSStore/DSBuddyAllocator.m
t_Foo_TOOL_LIBS += -lgnustep-gui
```
Link `-lgnustep-gui` whenever the code touches AppKit classes (`NSColor`), even headless.

## Per-file flags are keyed by the listed path

gnustep-make expands `$<_FILE_FLAGS`, and `$<` is the path exactly as written in `_OBJC_FILES`:

```makefile
ARCFLAGS = -DGS_WITH_ARC=1 -fobjc-arc -fobjc-arc-exceptions
../../Sources/Views/PRView.m_FILE_FLAGS += $(ARCFLAGS)   # works
PRView.m_FILE_FLAGS += $(ARCFLAGS)                       # silently does nothing
```
Symptom: "cannot synthesize weak property ... manual reference counting", or worse, a silent MRC build that leaks everything.

`Testing.h` macros are not ARC-safe: keep the tool MRC and give only the unit ARC flags, e.g. `$(foreach f,$(KC_SOURCES),$(eval $(f)_FILE_FLAGS += -fobjc-arc))`. An ARC unit therefore cannot be `#include`d into the test; link it as a separate object.

## Getting the code under test in

1. **`#include` the one `.m` under test** (access to its statics and ivars): `#include "../../Where/Foo.m"`. Only one per translation unit: static helpers of several files clash.
2. **Link collaborators** as separate objects in the preamble and import only their headers. Omit a file whose `+load` swizzles something unrelated (font, AppKit class) you are not testing.
3. **Link the built framework** when the class drags half the framework along, pinning the search path, or the tool runs against the installed copy and red/green lies:
```makefile
t_MyView_TOOL_LIBS += -L../../FSNode/FSNode.framework/Versions/Current -lFSNode -lgnustep-gui
# GNUstep.sh puts installed libs in LD_LIBRARY_PATH, which beats DT_RUNPATH but not DT_RPATH.
ADDITIONAL_LDFLAGS += -Wl,--disable-new-dtags -Wl,-rpath,$(CURDIR)/../../FSNode/FSNode.framework/Versions/Current
```
Check: `ldd obj/t_MyView | grep FSNode` must print the build tree.

CI install steps clean the build tree, and a plain `-lX` finds an older installed copy first locally (/System/Library/Libraries leads the -L list). Use the built file when present:
```makefile
XLIB := $(wildcard $(CURDIR)/../../X/X.framework/Versions/Current/libX.so)
t_foo_TOOL_LIBS += $(if $(XLIB),$(XLIB),-lX)
```
Verify with `ldd` which one ran.

Scope heavy libraries (`-larchive`) to the one tool that needs them, else the whole suite fails to link where they are missing.

## Parallel builds

Tools listing the same relative collaborator source race under `gmake -j` ("Creating obj/t_X.obj/../../.../ failed"). Build with `-j1`, run gnustep-tests with `--sequential` (it builds with `-j4` by default into shared object dirs), or link the shared code as one object.

## A build that "works" but misses a file

A `.m` left out of `OBJC_FILES` fails only at dlopen or first message. Check `nm -D obj/Foo.bundle/Foo | grep ' U ' | grep _OBJC_CLASS_` (`U` for your own class means nobody defines it). In gnustep-tests it shows as `N Failed builds`.
