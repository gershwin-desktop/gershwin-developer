---
name: localization
description: German localization of Gershwin components in the 10.5-era desktop wording - glossary and rules, validating German.lproj Localizable.strings against English, and the code fixes a translation can force (plural suffixes, positional placeholders, dynamic keys, literals matched by the program). Use with gnustep-localization (tooling) when adding or checking a German.lproj.
---

# Localization

The tooling (`make_strings`, `make-strings.py`, gorm files, key comparison)
is in the `gnustep-localization` skill; this skill covers the German wording,
the validator and the code fixes that the translation forces.

Gershwin components are GNUstep (Objective-C, ARC or manual retain/release)
programs. Their interface text lives in `<Lang>.lproj/Localizable.strings`
(and `InfoPlist.strings`) next to the component's resources. The English
file is the source; its keys are the English text itself, so a
`NSLocalizedString(@"Quit", nil)` call finds `"Quit" = "Beenden";` in the
German file.

The target is the desktop wording of the 10.5 era: formal "Sie",
"Ablage" for the File menu, "Programm" for applications. Do not name the
platform vendor or its products in the files, the commit or the catalog text.

## 1. Find what must be localized

```
grep -rln "NSLocalizedString" --include=*.m --include=*.h <Component>
find <Component> -name "*.strings"
```

Three kinds of text exist:

- Strings already in the code as `NSLocalizedString(@"...", @"comment")` or
  `NSLocalizedString(key, nil)`: the key must be a literal in the strings
  file (dynamic keys are not extracted, so list every key that can be reached).
- Hardcoded user-visible `@"..."` literals (menu titles, alert text, labels,
  tooltips, placeholders): wrap them in `NSLocalizedString(@"Text", @"comment")`.
- Strings that are not for the user: keys, defaults names, notification
  names, selectors, paths, commands, log text (`NSLog`), exception names.
  Never wrap these.

## 2. Create or complete the German file

1. Create `<Component>/German.lproj/` next to `English.lproj/` (or the
   resource folder that holds it) with the same file names.
2. Keep every key of the English file, byte for byte. Translate only the values.
3. Keep the comment block at the top, the `"key" = "value";` syntax and the escapes.
4. Keep placeholders exactly: `%@ %d %lu %ld %.0f %%`. The count and the order
   must match the call site (see section 5, item 2).
5. Add a `.lproj` folder only where the makefile reads it. Most components use
   `X_LOCALIZED_RESOURCE_FILES = Localizable.strings` and pick up every
   `*.lproj` folder present. Components that list folders by name
   (LoginWindow and AppImageUpdate in this tree) need `German.lproj` added to
   that list.
6. Property lists (`Catalog.plist`, `Dependencies.plist`) are not translated.
   `Catalog.plist` descriptions are user text, but they are written in English
   by the catalog rules (see build-catalog).

## 3. Wording

Use the glossary below. Where a component already translates a word
consistently, keep that word unless it contradicts the glossary.

| English | German |
| --- | --- |
| Cancel | Abbrechen |
| OK | OK |
| Quit | Beenden |
| Quit %@ | %@ beenden |
| Preferences, Settings | Einstellungen |
| System Preferences | Systemeinstellungen |
| Save | Sichern |
| Delete | Löschen |
| Remove | Entfernen |
| Open / Close | Öffnen / Schließen |
| Done | Fertig |
| Copy / Paste / Cut | Kopieren / Einsetzen / Ausschneiden |
| Undo / Redo | Widerrufen / Wiederholen |
| Select All | Alles auswählen |
| Edit (menu) | Bearbeiten |
| File (menu) | Ablage |
| View (menu) | Darstellung |
| Window / Help | Fenster / Hilfe |
| Show / Hide | Zeigen / Ausblenden |
| Show All | Alle anzeigen |
| Search / Find | Suchen |
| Print / Export / Import | Drucken / Exportieren / Importieren |
| Rename / Duplicate | Umbenennen / Duplizieren |
| Trash | Papierkorb |
| Move to Trash | In den Papierkorb legen |
| Get Info | Informationen |
| Services | Dienste |
| Refresh / Update | Aktualisieren |
| Install / Uninstall | Installieren / Deinstallieren |
| Restart | Neu starten |
| Shut Down | Ausschalten |
| Log Out | Abmelden |
| Sleep | Ruhezustand |
| Lock | Sperren |
| Back / Next / Continue | Zurück / Weiter / Fortfahren |
| Stop / Start | Stoppen / Starten |
| Enable / Disable | Aktivieren / Deaktivieren |
| Turn On / Turn Off | Einschalten / Ausschalten |
| On / Off | An / Aus |
| Connected / Disconnected | Verbunden / Getrennt |
| Error / Warning | Fehler / Warnung |
| Name / Password | Name / Passwort |
| Network | Netzwerk |
| Folder / Document | Ordner / Dokument |
| Application | Programm |
| Language | Sprache |
| Display (a screen) | Monitor |
| Sound / Keyboard / Mouse / Printer | Ton / Tastatur / Maus / Drucker |
| Battery | Batterie |
| Disk | Datenträger (keep "Festplatte" where a component already uses it) |

Wording rules:

- "File" as a menu or label is "Ablage". "Datei" is used for a file object
  in a sentence ("Eine Datei mit dem Namen ...").
- Formal address throughout ("Wählen Sie ...", "Ihr ..."). Never "Du", "Dein", "Euch".
- Use "Programm", not "App", in interface text.
- German quotation marks „...“ where English puts a name in quotes.
- Ellipses: keep the English form. If the English has "...", write "..." with
  no space before it; if it has "…", keep "…".
- No em dashes. Use a plain "-" where a dash is needed.
- Keep product and program names (Gershwin, Books, Keychain, AppGarden, Wine,
  Bluetooth, WLAN, ext4, SSH, VNC, PDF), and technical terms German users keep.
- Identical English and German is fine only for names, numbers, units, symbols,
  date patterns and words that are the same in German ("Name", "Format", "OK").

## 4. Validate

```
python3 .claude/skills/localization/scripts/check_strings.py \
    <Component>/English.lproj/Localizable.strings \
    <Component>/German.lproj/Localizable.strings -v
```

The script reports missing and extra keys, placeholder mismatches (count per
placeholder, not order), duplicate keys, em dashes, unparsed text, and the
values identical to English (`SAME` lines, for you to justify). Run it on
every pair until it reports no problems. Exit status is 1 on any problem.

Known limits of the script: it does not check the order of placeholders, and
it cannot parse unquoted keys, which some `InfoPlist.strings` use. Write German
`InfoPlist.strings` with quoted keys and check them by reading.

## 5. When the code must change

Translation sometimes shows that the code cannot be localized as written.
Fix the code, not the German, in these cases:

1. **Plural or grammar suffixes passed as `%@`.** Code like
   `NSLocalizedString(@"%lu match%@", ...)` passes `es` or `s` as an argument.
   German cannot reproduce that. Split it into two literal calls with two
   keys, one per form (for example `"%lu match"` and `"%lu matches"`, or a
   German-neutral phrase), and give each key its own German value.
2. **Positional placeholders (`%1$@`, `%2$@`).** Some tools reject them, and
   with plain `%@` the argument order is fixed. If the German needs another
   word order, rephrase so the arguments keep the English order, or use
   positional forms only where the call site and the tool both accept them.
   Always compare the German placeholder order with the argument order in
   the call site.
3. **Dynamic keys** (`NSLocalizedString(key, nil)` with a variable `key`).
   Every reachable key must be a literal entry in both strings files. Where a
   key table is built in code, list the keys in the English file and translate
   them. Non-literal keys are not extracted, so note them when they are added.
4. **Strings compared or matched against other programs.** Menu compares
   menu titles such as "Quit", "Edit", "Window", "Help", "File" and program-supplied
   item titles. Keep those literals English, and translate only the display
   copy shown next to them. If you are not sure whether a literal is matched,
   leave it English and say so.
5. **Strings parsed by the program.** A text such as `"(y)es, (n)o"` or
   `"!important @2026-10-01"` may be read back by code. Check the parser before
   translating the answer letters or the markup.
6. **Option or choice letters.** Shortcut letters and answer keys must match
   the labels the code reads. Change them only together with the code.
7. **Product names inside UI text.** Keep them. Do not localize a bundle or
   application identifier, only its display name in `InfoPlist.strings`.

## 6. Build wiring and verification

- This tree needs GNUstep to build. Without it, check the Objective-C by
  reading: balanced brackets and parentheses, each `NSLocalizedString`
  argument a plain `@"..."` literal (only literals are extracted), no
  control-flow change. Say in the report that the build was not run.
- Run the validator, then the component's own tests where they exist (in
  gershwin-components, for example `Bottler/Tests/Unit`'s `t_Translations`,
  which requires every text in every language with the same values and order).
- Commit German files and code changes in the same commit, with a message
  like `Area: German localization`.

## 7. Report

For each component report: files created or changed, key counts, keys that
stayed English on purpose and why, code changed for localization (with the
file and line), and what was not verified.
