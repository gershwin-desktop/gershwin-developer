# Build.app catalog builds

Build.app (`Library/Sources/gershwin-components/Build`) clones an application
from git, runs `gmake` and offers to install it. The list of applications is
`Build/Resources/Catalog.plist`.

## Adding an application

One `<dict>` per entry, inserted alphabetically:

```xml
<dict>
    <key>Name</key>
    <string>ExampleApp</string>
    <key>GitURL</key>
    <string>https://github.com/example/exampleapp</string>
    <key>Description</key>
    <string>What the application does, in one line</string>
</dict>
```

`Name` and `GitURL` are required. Optional keys (see `CatalogEntry.m`):

- `Branch` - the clone otherwise takes the repository's default branch, so a
  port that lives on a side branch needs this key.
- `MakefilePath` - GNUmakefile that is not at the top level.
- `Submodules` (boolean) - clone recursively.
- `MakeArgs` (array of strings) - passed to `gmake`.
- `Libraries` (array of git URLs) - cloned into `Libraries/NN-name` in listed
  order, so put a library before the one that needs it.

The project needs a `GNUmakefile` that builds everything, and anything the build
cannot regenerate on a bare machine must be committed. A fresh box has no
`python3`, `gormtool` or Xvfb, so commit generated nibs and images, and guard
regeneration with content checksums, not mtimes (a clone has arbitrary
timestamps).

## The catalog is not read from the bundle

Build.app loads the catalog from
`~/Library/Caches/<bundle id>/Catalog.plist` (bundle id
`io.github.gershwin-desktop.Build`), fetched from the `dev` branch of
gershwin-components on GitHub. Editing `Resources/Catalog.plist`, or even
reinstalling Build.app, changes nothing until that cache is refreshed. The
symptom is `Error: catalog entry 'X' not found` followed by all other entries.
To test an entry before it is on `dev`:

```sh
cp Resources/Catalog.plist ~/Library/Caches/io.github.gershwin-desktop.Build/Catalog.plist
```

(A cache directory with another reverse-DNS name, left by an old version, is
not used.)

## Command line

```sh
sh -c '. /System/Library/Makefiles/GNUstep.sh; \
  /System/Applications/Build.app/Build -catalogBuildName ExampleApp -noGui'
```

Other flags: `-makefilePath <GNUmakefile>` (build a tree in place),
`-autoInstallLaunch`, `-keepBuildDir`, `-help`. The build always runs
`make clean` first. `-noGui` still logs many `GWHeaderDatabase` lines; filter
them. A GUI run logs to `~/Library/Logs/Build.log`.

## Preflight refusals

`GWBuildPreflight.m` scans the sources for system `#include`/`#import`, asks the
package database which package provides each, and aborts when one is missing and
not installable ("Preflight aborted: The following header(s) are missing ...").
The list is only as good as the scanner's idea of what is compiled. When a build
is refused over a header the project obviously does not need, suspect:

1. **An unknown macro is assumed defined.** Right for a macro the build sets,
   wrong for one naming a foreign platform. Such macros (`TARGET_OS_IPHONE`,
   `__MACH__`, ...) belong in the undefined set of `_macroEnvironment`.
2. **Feature switches come from the makefiles.** `macrosFromMakefile:seen:`
   collects `-D`/`-U` from the makefile and subprojects; a gate such as
   `ENABLE(SILC)` resolves through `ENABLE_SILC`, and an in-file `#undef` is
   honored. A project that leaves a switch undefined instead of passing
   `-DENABLE_X=0` defeats this: fix the project, not the scanner.
3. **Reachability.** Only sources the makefiles list are scanned, plus headers
   that compiled code imports (transitively). Scanning every header in a
   directory would drag in dependencies of code that is not built.

Design rule: an unknown construct means "this header IS required", so a real
dependency is never silently skipped. Keep new logic on that side.

## Tests

`Build/Tests/t_PreflightHeaders.m` (and other `t_*.m`) have no `TestInfo` marker,
so `gnustep-tests` finds nothing. Build and run the tool directly:

```sh
cd Build/Tests && sh -c '. /System/Library/Makefiles/GNUstep.sh; make && ./obj/t_PreflightHeaders'
```

The test `#include`s `../GWBuildPreflight.m`, so private methods are callable but
ivars are not: derive a new input the tests need lazily from `_makefilePath`
inside the method instead of poking an ivar.

## Verify an entry end to end

A catalog build exercises clone, preflight, `gmake`, staging and install, so a
local catalog build is the cheapest proof that other people can install the
repository. Run it locally first; only then update Build.app on a remote box
(build and install it to SYSTEM there, after asking).
