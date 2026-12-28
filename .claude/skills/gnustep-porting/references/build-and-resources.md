# Build, resources and shipping

`. /System/Library/Makefiles/GNUstep.sh` before any make/clang/ldd (compiler
wrapper, `LD_LIBRARY_PATH`, obj paths).

## GNUmakefile

```make
GNUSTEP_INSTALLATION_DOMAIN = SYSTEM      # never LOCAL, also in subprojects (default is LOCAL)
MyApp_SUBPROJECTS = LibA LibB             # vendored libs, built in order
MyApp_OBJC_LIBS = -lLibA -lLibB
MyApp_LDFLAGS = -L$(CURDIR)/LibA/obj
ADDITIONAL_OBJCFLAGS = -fobjc-exceptions -D_NATIVE_OBJC_EXCEPTIONS   # libobjc2 @try
ADDITIONAL_LDFLAGS = -fexceptions
ADDITIONAL_OBJCFLAGS += -include GSCompatibility.h   # list its .m in *_OBJC_FILES
```

- Upstream `.lproj` dirs go in `*_RESOURCE_FILES` and `*_LANGUAGES`.
- After install check `/Local/{Applications,Library/Libraries,Library/Frameworks}`
  is empty of your files.

## Linking traps

- Undefined symbols that `nm` shows in the fresh lib: `-L` for system
  libraries comes first, so `-lLibA` takes an installed copy. `*_LDFLAGS` with
  the obj dir is emitted before.
- No `$ORIGIN` rpath bundling: `GNUstep.sh` sets `LD_LIBRARY_PATH`, which beats
  RUNPATH. Install into SYSTEM like any library; check `ldd`.
- Put `after-all::` rules after `include application.make` (else it becomes the
  default goal).
- Match upstream ARC per file (`CLANG_ENABLE_OBJC_ARC` often lives in an
  xcconfig): ARC code built without ARC leaks everything. `-fobjc-arc`
  globally, `file.m_FILE_FLAGS = -fno-objc-arc` for MRC. Fix "method not
  found" warnings first (errors under ARC).
- Match library-wide type macros (e.g. `USE_ATTRIBUTED_STRING`) in lib and app,
  or the first message send crashes.

## Nibs, plist, types, localization

- Compiled `.nib` works as is. xib converted with gormtool loses connections,
  classes, bindings: repair (skill gershwin-ui-design) before writing
  view-graph workarounds. Nib apps need `NSMainNibFile = "MainMenu"`,
  `NSPrincipalClass = NSApplication`.
- Source plist may be old-style or XML.
- File associations (gnustep-make merges; workspace uses `NSUnixExtensions`):

```text
NSTypes = ( { CFBundleTypeName = "..."; CFBundleTypeRole = Viewer;
              NSIcon = "<icon>"; NSUnixExtensions = ( ext1, ext2 ); } );
```

`NSIcon` names a top-level Resources file (subpaths may not resolve).
NSDocument apps need `NSName`, `NSDocumentClass` etc. (skill
gnustep-app-development).
- Localization (skill gnustep-localization): if `en.lproj` does not resolve,
  list directories in `*_LOCALIZED_RESOURCE_FILES`.

## Shipping

- Patched vendored sources stay committed, not submodules (submodule drops
  patches); note in AGENTS.md. Update README/AGENTS.md in the port commit.
- Keep the port on its own branch, original on the default branch.
- Zero warnings for own code; leave vendored warnings (64-bit formats, braces)
  to keep the diff small.
