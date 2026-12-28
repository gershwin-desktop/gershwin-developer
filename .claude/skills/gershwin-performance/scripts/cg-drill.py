#!/usr/bin/env python3
# Copyright (c) 2026 Simon Peter
# SPDX-License-Identifier: BSD-2-Clause
#
# Print a callgrind call tree below one function as an indented outline.
# callgrind_annotate --tree=calling only shows one level per block; this
# stitches the blocks together so a launch can be read top-down.
#
# usage: callgrind_annotate --inclusive=yes --tree=calling --threshold=100 \
#            callgrind.out > tree.txt
#        python3 -I cg-drill.py tree.txt 'Functions.m:NSApplicationMain' 6000000 5
#        (root substring, minimum inclusive Ir to show, depth)
#
# Recursion through objc_msgSend/performSelector makes inclusive numbers of
# deeper nodes overlap; read them as "this subtree is at least this big".
import re
import sys

tree, root, min_ir, depth = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
pat = re.compile(r'^\s*([\d,]+) \([ \d.]+%\)\s+([*>])\s+(.*?)(?: \(\d+x\))?(?: \[.*\])?\s*$')
blocks, cur = {}, None
for line in open(tree):
    m = pat.match(line)
    if not m:
        if not line.strip():
            cur = None
        continue
    ir, kind, name = int(m.group(1).replace(',', '')), m.group(2), m.group(3)
    if kind == '*':
        cur = name
        blocks.setdefault(cur, [ir, []])
    elif cur and kind == '>':
        blocks[cur][1].append((ir, name))


def short(n):
    n = re.sub(r'^.*/(Source|x11|Additions|cairo|fontconfig|elf)/', '', n)
    return re.sub(r'^\./.*/', '', n)[:110]


def walk(n, ir, d, seen):
    print(f"{'  ' * d}{ir / 1e6:7.1f}M  {short(n)}")
    if d >= depth or n in seen:
        return
    for cir, c in sorted(blocks[n][1], reverse=True):
        if cir < min_ir:
            break
        if c in blocks and d + 1 < depth:
            walk(c, cir, d + 1, seen | {n})
        else:
            print(f"{'  ' * (d + 1)}{cir / 1e6:7.1f}M  {short(c)}")


start = max((k for k in blocks if root in k), key=lambda k: blocks[k][0])
walk(start, blocks[start][0], 0, set())
