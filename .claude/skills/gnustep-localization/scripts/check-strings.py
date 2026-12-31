#!/usr/bin/env python3
# Usage: check_strings.py <English.lproj/X.strings> <German.lproj/X.strings>
# Checks: same keys (no missing/extra), same printf placeholders in each value,
# no em dash, proper "key" = "value"; syntax. Exit 1 on any problem.
import re, sys, collections

PAIR = re.compile(r'"((?:[^"\\]|\\.)*)"\s*=\s*"((?:[^"\\]|\\.)*)"\s*;')
PH = re.compile(r'%(?:\d+\$)?[-+ #0]*\d*(?:\.\d+)?(?:hh|h|ll|l|z|j|t|L)?[@dDuUxXoOfFeEgGcCsSpaAi%]')

def strip_comments(text):
    text = re.sub(r'/\*.*?\*/', '', text, flags=re.S)
    return re.sub(r'^\s*//.*$', '', text, flags=re.M)

def load(path):
    text = open(path, encoding='utf-8').read()
    body = strip_comments(text)
    entries = PAIR.findall(body)
    # every non-blank statement must be a pair
    leftover = PAIR.sub('', body).strip()
    return entries, leftover, text

def placeholders(s):
    return collections.Counter(p for p in PH.findall(s) if p != '%%')

def main():
    en_path, de_path = sys.argv[1], sys.argv[2]
    en, en_left, _ = load(en_path)
    de, de_left, de_text = load(de_path)
    problems = []
    if en_left: problems.append(f'English: unparsed text: {en_left[:80]!r}')
    if de_left: problems.append(f'German: unparsed text: {de_left[:80]!r}')
    if '\u2014' in de_text: problems.append('German: contains an em dash (use plain -)')
    en_map = collections.OrderedDict()
    for k, v in en: en_map.setdefault(k, v)
    de_map = collections.OrderedDict()
    dupes = set()
    for k, v in de:
        if k in de_map: dupes.add(k)
        de_map[k] = v
    for k in dupes: problems.append(f'German: duplicate key {k!r}')
    missing = [k for k in en_map if k not in de_map]
    extra = [k for k in de_map if k not in en_map]
    for k in missing: problems.append(f'MISSING in German: {k!r}')
    for k in extra: problems.append(f'EXTRA in German (not in English): {k!r}')
    for k in de_map:
        if k in en_map and placeholders(en_map[k]) != placeholders(de_map[k]):
            problems.append(f'PLACEHOLDER mismatch {k!r}: en={sorted(placeholders(en_map[k]).items())} de={sorted(placeholders(de_map[k]).items())}')
    same = [k for k in de_map if k in en_map and de_map[k] == en_map[k] and k.strip() and not re.fullmatch(r'[\W\d_%@.:+-]*', k)]
    print(f'{de_path}: english={len(en_map)} german={len(de_map)} missing={len(missing)} extra={len(extra)} identical_to_english={len(same)}')
    for p in problems: print('  ' + p)
    if same and '-v' in sys.argv:
        for k in same: print('  SAME  ' + k)
    sys.exit(1 if problems else 0)

main()
