# .strings files and .lproj infrastructure

## How lookup works

- `NSLocalizedString(@"Key", @"Comment")` looks up `Localizable.strings` in the
  matching `.lproj` of the app's `Resources/`.
- `_(@"Key")` (`GNUstepBase/GNUstep.h`) is the GNUstep shortcut without a
  comment, heavily used for menus. It looks in the main bundle unless
  `GS_LOCALISATION_BUNDLE` or `GS_LOCALISATION_BUNDLE_ID` is defined (needed in
  frameworks and bundles). `__(@"x")` only marks a static string; translate it
  later with `_()`.
- The language comes from the user's settings (`NSUserDefaults` languages,
  `LANG`/`LANGUAGE`), e.g. `LANG=de_DE.UTF-8` selects `German.lproj`.
- Use full English directory names (Gershwin convention). libs-base also maps ISO
  names such as `de`, so ported bundles may have `de.lproj`: patch the directory
  the app actually loads.
- `English.lproj` is not strictly needed but keep it as the reference set.

## GNUmakefile

```makefile
MyApp_RESOURCE_FILES = Info.plist Resources/English.lproj Resources/German.lproj
MyApp_LANGUAGES = English German
```

gnustep-make copies `.lproj` directories whole into the app wrapper. Frameworks
with `*_HAS_RESOURCE_BUNDLE = yes` put them under
`Name.framework/Versions/1/Resources/`. If `*_LANGUAGES` is computed with
`$(basename $(wildcard *.lproj))`, a new directory is picked up automatically.
Check a `GNUmakefile.in` as well.

## Format

```
/* Context for the translator */
"Key" = "Value";
```

File `Localizable.strings`, UTF-8, Unix line endings, C-string escapes.
Non-ASCII may be written as `\U00fc` (`\u` is accepted too): ae `\U00e4`, oe
`\U00f6`, ue `\U00fc`, sz `\U00df`, Ae `\U00c4`, Oe `\U00d6`, Ue `\U00dc`.
Duplicate keys are not allowed (only one value wins). Check syntax with
`plparse`.

## Finding strings to wrap

Look for literals passed to `setStringValue:`, `setTitle:`, `setMessageText:`,
`setInformativeText:`, `addButtonWithTitle:`, `addItemWithTitle:`,
`alertWithMessageText:` (title and buttons), `informativeTextWithFormat:`,
status-message helpers, panel titles, cell titles and sample texts. Skip
`NSLog`/`NSDebugLLog`, paths, environment variables, empty strings and pure
format strings such as `@"%@"`. After bulk replacement, grep for remaining bare
literals.

## make_strings

```sh
cd Resources/
make_strings --verbose -L "English German" ../*.m ../**/*.m
```

(`make_strings` is in `/System/Library/Tools`.) It parses `NSLocalizedString`,
`NSLocalizedStringFromTable*`, `NSLocalizedStaticString`, `_()` and `__()`,
including adjacent literal concatenation, merges with the existing
`.lproj/Localizable.strings` below the current directory, flags new entries
`/* Flag: untranslated */` and groups by source location. Run it again after
translating to clear flags. Check `make_strings --help` and the output once: an
older installed tool may miss `_()` or multi-line literals.

- `--aggressive-import`: first import of existing files (drops dummy entries).
- `--aggressive-match`: assume matching keys have matching translations.
- `--aggressive-remove`: drop entries no longer in the source.

It **rewrites the whole file**: hand formatting, custom comments and tab
indentation that mirrors a menu hierarchy are lost, and a key used in several
files gets one entry per file ("Keys found in multiple places"), which bloats
the file. Use it for flat generated files; edit hand-structured files manually.

A `*\` written where `*/` was meant (old files) makes it fail with "parse error
... missing '*/'"; fix the comment first.

## Translation terminology

Use the terms desktop users know, e.g. German: Ablage (File), Bearbeiten,
Einsetzen (Paste), Sichern (Save), Einstellungen..., Schrift, Fenster, Dienste,
Ausblenden, Beenden. Keep the source's ellipsis style, keep labels short, leave
paths, versions and copyright text unchanged.

## Build and check

```sh
. /System/Library/Makefiles/GNUstep.sh
gmake
find MyApp.app -name '*.lproj' -o -name '*.strings' | sort
```

Expect `Resources/<Language>.lproj/Localizable.strings` for each language (for
frameworks, under `*.framework/Versions/1/Resources/`). Install with
`sudo -E gmake install` into the SYSTEM domain, make sure the running copy is
the one just installed (some programs run from another System path, such as
`Library/Services`; install through their GNUmakefile), restart and test.
