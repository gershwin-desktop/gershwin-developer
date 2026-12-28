#!/usr/bin/env python3
# Which viewable top-level X windows cover the first two and last two pixel
# rows of the screen. Why: a row nobody covers, or covered by the wrong window
# (Desktop instead of Dock), is the libs-back edge-truncation bug; an InputOnly
# or frame window there would be a WM bug instead.
# Usage (isolated slot only):
#   DISPLAY=:N python3 edge-windows.py <screen height px> | sort -n
# Output: row  window-id  name  w h x y  class (InputOutput/InputOnly)
import re
import subprocess
import sys

out = subprocess.run(['xwininfo', '-root', '-children'],
                     capture_output=True, text=True).stdout
H = int(sys.argv[1])
for line in out.splitlines():
    m = re.match(r'\s+(0x[0-9a-f]+) (.*?)\s+(\d+)x(\d+)\+(-?\d+)\+(-?\d+)', line)
    if not m:
        continue
    w, h, x, y = map(int, m.group(3, 4, 5, 6))
    for row in (0, 1, H - 2, H - 1):
        if y <= row < y + h:
            a = subprocess.run(['xwininfo', '-id', m.group(1)],
                               capture_output=True, text=True).stdout
            ms = re.search(r'Map State: (\w+)', a).group(1)
            cl = re.search(r'Class: (\w+)', a).group(1)
            if ms == 'IsViewable':
                print(row, m.group(1), m.group(2)[:40], w, h, x, y, cl)
