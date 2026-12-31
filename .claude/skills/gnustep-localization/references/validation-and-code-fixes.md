# Validation and code fixes

```
python3 .claude/skills/gnustep-localization/scripts/check-strings.py \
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

## When the code must change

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

## Build wiring and verification

- This tree needs GNUstep to build. Without it, check the Objective-C by
  reading: balanced brackets and parentheses, each `NSLocalizedString`
  argument a plain `@"..."` literal (only literals are extracted), no
  control-flow change. Say in the report that the build was not run.
- Run the validator, then the component's own tests where they exist (in
  gershwin-components, for example `Bottler/Tests/Unit`'s `t_Translations`,
  which requires every text in every language with the same values and order).
- Commit German files and code changes in the same commit, with a message
  like `Area: German localization`.
