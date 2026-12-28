# Building, installing and testing menu extras

## Unit tests

- `Menu/Tests/Unit` is a `test-tool.make` directory; each tool compiles the real source (`t_X_OBJC_FILES = t_X.m ../../MenuExtras/ClockExtra/WorldClockList.m`, `t_X_OBJCFLAGS += -I...`) with per-file ARC (`<path>.m_FILE_FLAGS += -fobjc-arc`), because `Testing.h` needs non-ARC. See gnustep-testing.
- `t_BatteryRefresh` also compiles `Energy/CPUGovernorBackend.m` with `-I../../../Energy` and needs `_TOOL_LIBS += -lgnustep-gui -ldispatch`, else "libdispatch.so: error adding symbols: DSO missing from command line". Tools linking the real `BatteryExtra.m` also need the lid backend (see the preamble).
- `gnustep-tests Menu/Tests/Unit` regenerates `GNUmakefile` when a `GNUmakefile.preamble` exists and drops collaborator rules kept only in the makefile (many "Failed build"). Put all rules in the preamble and commit the generated makefile. If some rules are still only in the makefile: back up both, append them to the preamble (`grep -v -e '^include ' -e '^TEST_TOOL_NAME' -e '^GNUSTEP_INSTALLATION_DOMAIN' GNUmakefile`), run, restore, `cmp` against the backups.
- Resolve a `TEST_TOOL_NAME` merge conflict by the union of both lists.
- Run AppKit tests with `-GSTheme GNUstep` on a private display, or they hang in the Eau theme.
- Check failures against a clean tree before blaming your change.

## A bundle can build and still miss a class

A forgotten `OBJC_FILES` line leaves an undefined symbol that fails only at `dlopen`. Before committing: `nm -D <bundle binary> | grep ' U .*_OBJC_CLASS_'`; every own class must be defined (T/D), not U.

## Live testing

- Menu.app searches `MenuExtras` next to itself, then `Library/MenuExtras` in SYSTEM, LOCAL, USER, and keeps the first bundle per identifier (`+[MenuExtraManager searchPaths]`), so an uninstalled build of an installed extra is never loaded, and LOCAL installs are forbidden. It rescans periodically.
- Use a standalone probe: a small tool (`clang` with `gnustep-config --objc-flags` / `--gui-libs`, the extra's `.m` files, `-I` for each extra directory, `-ldispatch`, the backend libraries) that instantiates the classes, calls `-menuExtraWillOpenMenu`, spins the run loop and prints `-menu` item titles and states. Run it in an isolated session with a private `GNUSTEP_USER_ROOT` (gershwin-ui-testing).
- End-to-end WLAN behavior needs real hardware (a live link, then a suppressed scan); say when it was not exercised.

## Installing

- Install through `Menu` (or gershwin-components) so bundles land in `/System/Library/MenuExtras`. A standalone `gmake install` inside one extra's directory uses `bundle.make`'s default `/System/Library/Bundles`, which Menu never reads: no error, no extra, nothing logged.
- `-Wl,--as-needed` can silently drop a shared library from the bundle's NEEDED list when the installed library does not yet export the referenced class: install the library first, `gmake clean` the extra, rebuild, reinstall through the parent, check `ldd <bundle binary>` and `/proc/<Menu pid>/maps` after a Menu restart.
- The install rule renames new copies into place because overwriting mapped binaries with `cp` crashes a running Menu.
