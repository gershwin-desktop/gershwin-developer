---
name: gnustep-localization
description: Use when translating a GNUstep or Gershwin app, adding a language, creating or updating Localizable.strings and .lproj directories, localizing or editing .gorm files headlessly, finding untranslated or clipped strings, or repairing converted nibs whose buttons, outlets or tables do nothing.
---

# GNUstep localization and interface files

## Core rules

- The English string is the key; a missing translation shows the key. Wrap UI
  strings in `NSLocalizedString(@"Key", @"Comment")` or `_(@"Key")`.
- Language directories are `English.lproj`, `German.lproj`, `French.lproj`.
  List each directory (not its files) in `*_RESOURCE_FILES` and the names in
  `*_LANGUAGES`.
- A gorm based app needs a translated copy of each .gorm per language plus
  `Localizable.strings` for strings set in code.
- Code that finds UI by English title must translate the lookup key too.
- Translate only languages you know; keep existing human translations.
- Say "WLAN" in strings; US English for keys.
- Build, install to the SYSTEM domain, and check the running app in the target
  language.

## Workflow

1. Wrap strings, extract keys (`make_strings`, `scripts/make-strings.py`).
2. Fill `.strings` per language; compare sets for missing, stale and duplicate
   keys.
3. Gorm apps: extract, translate, apply and auto-fit with `scripts/gorm-l10n.m`.
4. Build, verify the `.lproj` directories in the bundle, run with
   `-NSLanguages (German)` and look at every panel.

## Task -> reference

| Task | File |
|---|---|
| APIs, .strings format, make_strings, GNUmakefile, new translation | [references/strings-files.md](references/strings-files.md) |
| Updating translations, comparing key sets, pitfalls | [references/updating-strings.md](references/updating-strings.md) |
| Translating .gorm based apps, fitting clipped controls | [references/gorm-localization.md](references/gorm-localization.md) |
| Inspecting and editing a .gorm from the shell | [references/gorm-editing.md](references/gorm-editing.md) |
| Ported nibs that load but do nothing | [references/nib-conversion-repair.md](references/nib-conversion-repair.md) |
| German wording for the 10.5-era desktop: glossary, Sie, Ablage, Programm | [references/german-wording.md](references/german-wording.md) |
| Checking an English/German pair, and the code changes a translation forces (plural suffixes, positional placeholders, dynamic keys, literals the program matches) | [references/validation-and-code-fixes.md](references/validation-and-code-fixes.md) |

## Scripts

- [scripts/make-strings.py](scripts/make-strings.py) `MAP.json LANG [--keys]`:
  collect keys from `*.m`, write `LANG.lproj/Localizable.strings`.
- [scripts/check-strings.py](scripts/check-strings.py) `English.strings German.strings [-v]`:
  missing and extra keys, placeholder counts, em dashes, syntax, and the values
  still identical to English. Exit 1 on any problem.
- [scripts/gorm-l10n.m](scripts/gorm-l10n.m): extract or translate a gorm.
- [scripts/apply-all.sh](scripts/apply-all.sh)
  `PROJECT LANG MAP.plist FIXUPS.plist DISPLAY` with `TOOL` set: all gorms.
- [scripts/gorm-dump.m](scripts/gorm-dump.m): print a gorm's view tree.
- [scripts/gorm-edit.m](scripts/gorm-edit.m): template that edits and saves one.
