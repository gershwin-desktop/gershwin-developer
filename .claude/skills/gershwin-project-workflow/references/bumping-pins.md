# Bumping the Gershwin pins

## How pinning works

- `Library/Repositories.csv` is the single list: Name, URL, Pin (full
  40-character sha, only upstream libraries; Gershwin's own repos are never
  pinned - a shallow clone can fetch a missing commit only by full id),
  RestartRequired, Platforms (empty, `windows`, `unix`). `checkout.sh` uses the
  pin unless `PINNED=0`; Software Update reads the same file; the Windows core
  system id (`Library/Scripts/windows-system-id.sh`) hashes it with the patches.
- `Library/Patches/<repo>/*.patch` are applied in file-name order by
  `Library/Scripts/patch.sh`. A patch whose reverse dry run applies is skipped as
  already applied. Patches are written against the pin.
- `*.upstream.diff` and `*.PR.md` next to a patch mark a change offered upstream:
  check whether upstream has it now.

## Check the checkouts first

`Library/Sources/<repo>` is what the desktop on that machine was built from and
may be older or newer than the pins. Patches show up there as uncommitted
changes. Never reset or clean those trees; analyze in scratch clones. Record
anything that exists only on a local branch (`git log origin/master..HEAD`)
before any reset.

## Scan (read-only, about 10 minutes)

```sh
python3 .claude/skills/gershwin-project-workflow/scripts/pin_scan.py ~/pinning-$(date +%Y%m%d)
# one repo: pin_scan.py OUTDIR libs-gui
```

`DEV` and `SRC` override the gershwin-developer checkout and the sources
directory. It clones each checkout `--shared` into OUTDIR, fetches upstream and
records per repo: local base vs upstream, pin vs head (date, commits, files),
every patch alone at pin and at head (`applies` / `already-in` / `FAILS` with
hunks), cumulative apply failures, upstream commits on each patch's files since
the pin, and flagged subjects (archive/version/ABI/theme/Menu/eventfd/
decorations/dock...). Keep OUTDIR out of /tmp.

**Trap: false FAILS.** A patch that adds a new file "fails" when an earlier
application left that file behind. Every check must run on a tree that is
`git checkout -f <ref> && git clean -fdq` first (the script does this in its
scratch clones). Re-run a suspicious patch by hand:
`patch -p1 -N --dry-run -t -i <patch>`.

## Classify every patch

1. **Drop** - reverse applies at head, or upstream has the change. Find it with
   `git log <upstream head>` on the patched files and read the upstream diff, not
   only the subject. For run loop or idle CPU patches, re-measure.
2. **Rework** - FAILS at head. Read the failing hunk and the upstream commits on
   the file: still needed? solved differently (e.g. a default font now chosen
   through fontconfig, making a font patch plain configuration)? Rebase and keep
   its regression test.
3. **Verify** - applies, but upstream changed the same file or a same-named
   feature a lot (theme reload, menu tracking, child windows, dock protocol,
   work area). Applying cleanly does not mean the behavior is right.
4. **Low risk** - applies, no upstream activity on those files.

## Look beyond the patches

- **Archive formats.** A class version bump upstream (e.g. `NSButtonCell` 3 to 4,
  which added `_contentTintColor`) breaks older GUI libraries reading newer
  resources. Example symptom: Gorm on an older libs-gui dies in
  `NSPopUpButtonCell initWithCoder` with "NSMenuItem does not recognize
  _setOwnedByPopUp:" and shows no document window. The fix is the bump (or a
  cherry-pick), never a theme or Menu change. Compare the class versions in
  `objects.gorm` with `+setVersion:` in the installed libs-gui.
- **libobjc2 / tools-make:** ABI-adjacent runtime changes (`objc_storeStrong`
  return type, ARC refcount layout) mean rebuilding everything against one
  runtime and compiler; tools-make changes affect every GNUmakefile (flags,
  domains).
- **libs-base run loop** changes collide with our NSRunLoop patches and pair with
  libdispatch changes. **libs-back `XGServerWindow.m`** carries several patches
  and upstream decoration/extents changes there act on the WindowManager.
  **libs-gui `NSWindow.m`** child windows (drawers), dock/attention protocol
  (Dock, `GSSuppressAppIcon`), `NSMenu`/`NSMenuView` external-menu mode (all
  Menu.app behavior).
- Gershwin code that uses GUI internals (Eau theme, behaviors bundle, Menu, Dock,
  Workspace): build it against the new headers first and read the warnings.

## Procedure

1. Housekeeping: note local-only branches and uncommitted work.
2. Run the scan; write a report: summary, pin/local/head table, patch tables,
   upstream changes that matter, risks, plan, method and limits.
3. Scratch trial: per repo clone at head, apply surviving patches in order,
   rebase the reworked ones with tests, build in dependency order tools-make,
   libobjc2, libdispatch, libs-base, libs-gui, libs-back, libs-av, then the
   Gershwin repos; run `gnustep-tests` of the touched libraries. No installs.
4. One real install on a test machine or session (libs-gui and libs-back require
   a restart; libs-back needs a real or nested session, not just a headless
   one), run `Library/Scripts/run-uitests.sh`, check Menu, Dock, WindowManager,
   Workspace and Mail by hand.
5. Commit CSV and patch changes together on `dev`. CI (`build.yml`,
   `build-windows.yml`) covers Linux, FreeBSD, OpenBSD and Windows; the Windows
   job publishes a new `windows-system` zip. Fix what the BSDs find.
6. Promote and announce the restart (Software Update picks up the new pins).

Rollback: the old CSV and patches are in git history; restore and rebuild.

## Reporting

Report only counts you measured (patches applies / already-in / FAILS out of the
total checked), with a "method and limits" section: what was not built or tested,
repos not checked (some have no checkout), and any false-FAILS correction.
