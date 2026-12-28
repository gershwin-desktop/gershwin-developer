# Bundle layout, and lifting drawing code out of a host theme

## Bundle checklist

- `GNUmakefile`: `GNUSTEP_INSTALLATION_DOMAIN = SYSTEM`,
  `<Name>_INSTALL_DIR = $(GNUSTEP_LIBRARY)/Themes`, `<Name>_PRINCIPAL_CLASS`.
- `<Name>Info.plist` is picked up automatically and merged into
  `Resources/Info-gnustep.plist`. `GSThemeDomain` in it sets defaults the theme
  needs (`NSMenuInterfaceStyle`, `NSScrollerInterfaceStyle`, ...) without
  overriding what the user set.
- Select it with `defaults write NSGlobalDomain GSTheme <Name>`; log out and
  back in so the WindowManager picks it up too.
- `.gitignore` the build products: `obj/`, `*.theme/`, `*.app/`.

## Lifting drawing code out of a host theme

Drawing code written as categories on another theme's principal class
(e.g. `Eau (SomeControls)`) ports cleanly, but three things do not come
with it:

1. **The class.** Those categories call back into the host theme for things
   like a mode flag, shared metrics or a menu color. Write
   the new `GSTheme` subclass yourself and let it own the routing; the ported
   files should only hold parts that draw.
2. **Memory management.** A host theme built with `-fobjc-arc` leaves every
   `alloc` and `mutableCopy` unbalanced once you compile it without ARC. Grep
   the ported files for `alloc]`, `mutableCopy`, `copy]` and add
   `RELEASE`/`AUTORELEASE`. Prefer fixing ownership over turning ARC on: the
   flag then also applies to any test tool that links those same `.m` files,
   and an ObjectTesting tool cannot use `NSAutoreleasePool` under ARC.
3. **Shared headers.** A file like `AppearanceMetrics.h` usually has an
   upstream home (`gershwin-components/*/AppearanceMetrics.h`, BSD-2). Take it
   from there and re-apply whatever the host theme added, rather than copying
   the host's version - it keeps the licensing straight and the file in sync.

Rename as you port (the host's prefix to your own) and grep for the old
prefix afterwards; leftovers compile fine and confuse everyone later.
