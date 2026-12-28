# Localizing a .gorm based app

Each language gets `<Lang>.lproj` with its own copy of every .gorm (titles
translated, controls resized) plus `Localizable.strings` for strings the code
sets. Gorm access is the same as in [gorm-editing.md](gorm-editing.md).

- `scripts/gorm-l10n.m`: `extract file.gorm` prints the strings as JSON;
  `apply file.gorm map.plist [fixups.plist key]` translates in place, applies
  explicit frames, auto-fits clipped controls and saves.
- `scripts/apply-all.sh`: `apply` over every `English.lproj/*.gorm` (top level
  and one subdirectory level) into `<LANG>.lproj`.
- `scripts/make-strings.py`: keys and `Localizable.strings` from the code.

## Build the tool

`$S` is this skill directory, `$W` a work directory, `$GORM` the `Library`
directory of the domain Gorm is installed in (see gorm-editing.md).

```sh
. /System/Library/Makefiles/GNUstep.sh
clang $(gnustep-config --objc-flags) -fobjc-arc -fblocks \
  -I$GORM/Frameworks/GormCore.framework/Headers/.. \
  $S/scripts/gorm-l10n.m -o $W/gorm-l10n $(gnustep-config --gui-libs) \
  -L$GORM/Libraries -lGormCore -lInterfaceBuilder -lGormObjCHeaderParser
```

Run on a private Xvfb with isolated defaults (see gershwin-ui-testing). The
`GNUSTEP_CONFIG_FILE` must have mode 0600 or it is silently ignored and the real
user's defaults are used.

## Workflow

1. **Code first.** Wrap strings set in code in `_()` (alerts,
   `addItemWithTitle:`, panel titles, cell `setTitle:`, sample texts). Then grep
   for everything that finds UI by English text, which breaks once the gorm is
   translated: `itemWithTitle:`, `selectItemWithTitle:`,
   `titleOfSelectedItem` compared with `isEqualToString:`, menu titles in
   `validateMenuItem:`, dictionaries keyed by pop-up titles. Wrap those in `_()`
   too so code and gorm agree. Stored default values (e.g. a shell named
   "Command") stay untranslated.
2. **Extract** from a copy of each gorm:
   `gorm-l10n extract work.gorm -GSTheme Eau > x.json`. Merge all arrays and
   `make-strings.py x LANG --keys` into one `keys.json`.
3. **Translate** into `<lang>.json` with byte-identical keys
   (`json.dump(..., ensure_ascii=False)`, verify the key sets are equal). A
   cheap subagent can do it; review the result. Convert to a plist
   (`plistlib.dump`) for the tool.
4. **Apply:** `TOOL=$W/gorm-l10n apply-all.sh PROJECT German map.plist
   fixups.plist <display>`. Read the output:
   - `FIXED`: auto-fit moved or widened something; spot-check.
   - `CLIP`: still too narrow; shorten the wording or add a fixup. A matrix
     with image-only cells (hidden titles) reports a false CLIP.
   - `MISSING`: string not in the map.
   - `FIXUP NOT FOUND`: wrong key or origin (the tool exits).
5. **Fixups** for what auto-fit cannot solve (no room in a row, window must
   grow).
6. **Strings:** `make-strings.py de.json German` in the project directory writes
   `German.lproj/Localizable.strings`; add the language to `<App>_LANGUAGES`.
7. **Verify:** build, run with `-NSLanguages '(German)'
   -GSAppKitUserBundles '(/System/Library/Bundles/DriveUI.bundle)'` (isolated
   defaults lack the global bundle list). `drive_ui --pid P menu` shows the
   translated menu tree (also proves title based lookups still work);
   `menu_select "App/Info/Einstellungen..."` opens panels. Screenshot each
   window (`xdotool getwindowgeometry --shell`, `xwd`, `convert -crop`).
   Strings set at run time (e.g. radio titles switched in code) are not measured
   by the tool: look at them.

## Fixups plist

Top level: dictionary keyed by gorm (`Find.gorm`, or `Sub/Find.gorm`), value an
array of:

```
{ class = NSTextField; at = "{37, 34}"; frame = "{{57, 34}, {348, 21}}";
  mask = 2; }                            /* optional: mask, cellWidth */
{ class = window; title = "Find"; size = "{410, 62}"; }  /* English title */
```

`at` is the ORIGINAL origin as shown by `gorm-dump`. Growing a window
autoresizes subviews that have masks, so pin every sibling that must not move
with its own frame (a box otherwise grows into its neighbor). Set `mask`
(1 flexible left margin, 2 width sizable) on controls of panels with a frame
autosave name, so a saved narrower frame still lays out.

## Pitfalls

- GormCore crashes while tearing a document down; the tool flushes and
  `_exit(0)`s. An old archive makes Gorm ask "upgrade?" in a modal panel that
  hangs headless; the tool's delegate answers YES
  (`shouldUpgradeOlderArchive`).
- Objects appear several times in `[doc objects]`; track visited objects or a
  translation is applied twice (the translation looked up as English key).
- Any uncaught exception opens a modal panel and hangs: run under
  `timeout -s KILL` (a modal loop ignores TERM) and kill leftovers by pid.
- Without a window manager, `NSPopUpButton` menus do not open on synthetic
  clicks and `drive_ui click --text` may hit another widget with that text.
  Switch modules through gdb:
  `call objc_msgSend(popup, sel_registerName("selectItemAtIndex:"), i)`, then
  the controller's action with the pop-up as sender.
- Never `pkill -f` on your own script name (it matches your shell); find the
  process by the private `DISPLAY` in `/proc/<pid>/environ` (Linux).
- `cellSize` of a multi-line label is its one-line width, so the tool skips
  labels taller than 1.6 lines: check wrapped texts on screen.
