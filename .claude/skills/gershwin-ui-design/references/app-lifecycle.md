# New apps, renaming, cleanup and the build loop

## Where a new app goes

User-facing apps go under `gershwin-components/<AppName>/` (never
gershwin-developer, which is developer tooling only) with their own
GNUmakefile (`GNUSTEP_INSTALLATION_DOMAIN = SYSTEM`) and a
`Tests/` suite; the top-level GNUmakefile picks up every first-level
directory with a GNUmakefile. Keychain and Todo are examples.

## Renaming an app and its class prefix (mechanical, one commit)

Below, `Old`/`OL` is the old app name and class prefix, `New`/`NW` the new one.
Order matters:

1. Scope: `git ls-files <Old> | sort` - tracked sources only; obj/, *.app,
   `.d` files are build cruft.
2. Check the short prefix never occurs as a substring of something else
   BEFORE any blanket sed:
   `grep -on 'OL[A-Za-z]*' *.h *.m Tests/*/*.m GNUmakefile* | sed 's/^[^:]*://' | sort -u`
   and `grep -on '[A-Za-z]OL\|OL[^A-Za-z]' <same files> | grep -v ':.OL$'`.
3. Renames first, content later: `git mv Old New`, then one plain
   `git mv OLFoo.m NWFoo.m` per file, the Info plist
   (`OldInfo.plist` -> `NewInfo.plist`) and the tests
   (`t_OL*.m` -> `t_NW*.m`). `git status` must show pure renames.
4. Content, over real source types only:
   `find . -type f \( -name '*.h' -o -name '*.m' -o -name 'GNUmakefile*' -o -name '*.plist' -o -name TestInfo \) -print0 | xargs -0 sed -i 's/Old/New/g; s/OL/NW/g'`.
   That also catches GNUmakefile lists (`APP_NAME`, `OBJC_FILES`,
   `TEST_TOOL_NAME`), Info plist keys, the pasteboard type
   (`io.github.gershwin-desktop.New.*` - only the last component
   changes), the cache dir (`~/Library/New`), the User-Agent, window and
   menu titles. A GNUmakefile.in, README or header guards need the same
   pass if the project has them.
5. Leftovers, case-sensitive, at a prefix boundary, run twice (after the
   sed and right before the commit): `grep -rn 'Old\|\bOL[A-Z]' . -I`
   = 0 hits.
6. Remove untracked build cruft the renames left (`Tests/Model/OLTask.m.d`,
   obj/, *.app, tests.log, tests.sum) so the tree and diff are clean.
7. Gate: `make clean && make -j2 2>&1 | tee build.log`,
   `grep -ciE 'warning|error' build.log` = 0, the suite's pass count
   unchanged (`gnustep-tests Tests/Model`).
8. `git add <New>` scoped to the directory, `git diff --cached --stat`
   (insertions == deletions for a pure rename), one commit. Then update
   every skill, doc and script that names the old app.

## Cleanup after removing a gorm

- Delete `Resources/<lang>.lproj/Foo.gorm` from source. If the
  GNUmakefile copies the whole `.lproj` dir, no makefile change needed.
- Remove `NSMainNibFile` from the module/app Info plist. Note:
  gnustep-make still generates `NSMainNibFile = "";` in
  `Info-gnustep.plist` - harmless once the loader entry point is
  overridden.
- `make clean` before rebuild so the bundle wrapper and
  `Info-gnustep.plist` regenerate without stale entries.
- Verify built bundle resources contain no `.gorm`.

## Build / install / verify loop

1. Build warning-free (`make 2>&1 | grep -iE "warning|error"` must be
   empty). Fix all warnings properly.
2. Install to SYSTEM domain only
   (`GNUSTEP_INSTALLATION_DOMAIN = SYSTEM`). After install verify
   nothing landed in `/Local/Applications`, `/Local/Library/Bundles`,
   etc. Beware: plain `find /Local ...` drowns in `.avfs` virtual-fs
   mirror noise - search concrete dirs, exclude `*avfs*`.
   The domain setting is not enough: custom `install::`/`after-install::`
   recipes can write to `/Local` themselves (e.g.
   `mkdir -p /Local/Library/...`). `grep -n "/Local" GNUmakefile*`
   and remove such lines (in `GNUmakefile.in` too). When checking with
   `find /Local/... -newer <file>`, parent dirs of anything you just deleted
   show up too because their mtime changed - look inside, do not trust the
   list.
3. Restart the app: kill by exact comm name truncated to 15 chars
   (`pkill -9 SystemPreferenc`, NOT `pkill -f` - that matches your own
   shell). Check for stale single-instance processes first.
4. DriveUI verification: `get_full_tree` for exact geometry; assert
   margins symmetric, rows top-anchored after resize (compare widget Y
   at two window sizes), no overlaps. Views that draw their own labels
   (icon grids etc.) may expose empty `text` columns - identify them by
   screenshot + frame coordinates.
5. A click through drive_ui lands at screen coordinates of **whatever
   window is on top**. If the target window is buried, raise it first:
   `xdotool search --name Title` returns client AND WM frame ids -
   `windowraise` both, then capture/click again.
