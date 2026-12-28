#!/usr/bin/env python3
# frame-band-track.py - prove that a compositor effect moves continuously.
# Input: PNG frames of a 30 fps x11grab of the isolated slot, e.g.
#   ffmpeg -loglevel error -f x11grab -framerate 30 -video_size 1280x800 \
#          -i :N -t 2 DIR/f%03d.png & FF=$!   (trigger the effect, wait $FF)
# Prints per frame: the lowest row of a yellow marker (the sheet's alert icon,
# i.e. where the sliding window is) and the changed-pixel count against the
# previous frame inside a column band. A smooth slide shows a monotone row
# sequence and a run of
# non-zero change counts; a 0 in the middle of the run is a stall.
# Caveat: 30 fps samples every second 60 Hz refresh, so one repeated refresh
# is invisible here - use a Present msc probe (gershwin-performance).
# Usage: frame-band-track.py DIR X0 X1   (adapt the marker color test)
import sys, glob
from PIL import Image, ImageChops

frames = sorted(glob.glob(sys.argv[1] + "/f*.png"))
x0, x1 = int(sys.argv[2]), int(sys.argv[3])   # column band of the sheet
prev = None
for i, path in enumerate(frames):
    im = Image.open(path).convert("RGB")
    band = im.crop((x0, 0, x1, im.height))
    w, h = band.size
    px = band.load()
    yellow = [y for y in range(h) for x in range(0, w, 2)
              if px[x, y][0] > 220 and px[x, y][1] > 180 and px[x, y][2] < 60]
    bottom = max(yellow) if yellow else None
    changed = 0
    if prev is not None:
        diff = ImageChops.difference(band, prev).convert("L")
        changed = sum(1 for v in diff.getdata() if v > 16)
    prev = band
    print(f"{i:3d} icon_bottom_y={bottom} changed_px={changed}")
