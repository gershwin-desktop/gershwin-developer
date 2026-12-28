# Updating translations and comparing key sets

## Choose the approach

| Case | Approach |
|---|---|
| Initial generation, flat files, syncing after code changes | `make_strings`, then translate flagged entries |
| Indented menu trees, custom comments or headers | manual, with key comparison |
| Only checking what is missing | compare key sets, no side effects |

## Extract keys

`make_strings` (see strings-files.md) or `scripts/make-strings.py MAP.json LANG
--keys` handle concatenated literals. Grep is a quick approximation:

```sh
work=$(mktemp -d)
grep -rohE '(NSLocalizedString|\b_)\(@"[^"]*"' --include='*.m' --include='*.h' . |
  sed 's/^[^"]*"//; s/"$//' | sort -u > "$work/src"
keys() { sed -n 's/^[[:space:]]*"\([^"]*\)".*/\1/p' "$1" | sort -u; }
keys Resources/English.lproj/Localizable.strings > "$work/en"
keys Resources/German.lproj/Localizable.strings  > "$work/de"
```

Match keys with `^[[:space:]]*"`, not `^"`: submenu entries are often indented
with tabs.

## Compare (source S, English E, target T)

```sh
comm -23 S E   # in source, missing from the reference file
comm -23 S T   # needs translation
comm -23 E T   # target lags behind English
comm -13 E T   # stale in target
comm -13 S T   # no longer in source: remove
```

The source is the truth; English and the target can both be behind. The target
should be a superset of English, English should hold every source key. Also
check duplicates:

```sh
sed -n 's/^[[:space:]]*"\([^"]*\)".*/\1/p' File.strings | sort | uniq -d
```

## Grep false positives (verify with `grep -c` on the file)

- Concatenated literals: only the first fragment is captured (often ending in
  `\n`, a prefix of the real key). Such fragments must not be added as keys.
- Smart quotes: literal UTF-8 in source vs `\U201c` escapes in the file match at
  runtime but not textually.
- Escaped quotes inside a key are cut off.
- Purely numeric keys (font sizes) need no translation.

## Catching up many stale languages

1. Extract all source keys.
2. Deduplicate existing files (keep the last value per key, drop location
   comments, sort); `make_strings` output typically shrinks several-fold.
3. Add the missing keys per language with real translations.
4. Where no translation is available, leave the key out (English shows anyway).
   If placeholders `"key" = "key";` were added as a to-do list for translators,
   remove the untouched ones afterwards.
5. Remove fragment keys that are prefixes of longer real keys, and entries with
   literal newlines inside quotes.
6. Re-run the check.

gershwin-workspace carries helpers for these steps in `Tools/`
(`check-translations.sh`, `dedup-strings.py`, `clean-strings.py`,
`fill-translations.sh`, `translate-missing.py`); read them before reusing them
elsewhere.

## Optional local pre-commit check

`.git/hooks/pre-commit` (untracked, warn only because of false positives):

```sh
#!/bin/sh
if git diff --cached --name-only | grep -Eq '\.(m|h)$|\.lproj/Localizable\.strings$'; then
  Tools/check-translations.sh || true
fi
```
