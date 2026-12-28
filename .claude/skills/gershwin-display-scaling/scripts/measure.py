# Copyright (c) 2026 Simon Peter
# SPDX-License-Identifier: BSD-2-Clause
# measure.py SHOT.png - prints the bounding box of the pure black pixels
# (the 100 pt square of squarewin) and which monitor it lies on.
# Usage: measure.py SHOT.png [X_OF_SECOND_MONITOR]
import sys
import numpy as np
from PIL import Image

a = np.asarray(Image.open(sys.argv[1]).convert("RGB")).astype(int)
black = (a.sum(axis=2) == 0)
white = (a.min(axis=2) == 255)
wy, wx = np.nonzero(white)
if len(wx) == 0:
    print("no window")
    sys.exit(1)
wx0, wx1, wy0, wy1 = wx.min(), wx.max(), wy.min(), wy.max()
inner = black[wy0:wy1 + 1, wx0:wx1 + 1]
cols = inner.sum(axis=0); rows = inner.sum(axis=1)
cx = np.nonzero(cols >= 20)[0]; cy = np.nonzero(rows >= 20)[0]
x0, x1, y0, y1 = cx.min() + wx0, cx.max() + wx0, cy.min() + wy0, cy.max() + wy0
split = int(sys.argv[2]) if len(sys.argv) > 2 else None
mon = "" if split is None else (" left of x=%d" if x0 < split else " right of x=%d") % split
print("window %dx%d px at %d,%d; square %dx%d px%s" % (wx1 - wx0 + 1, wy1 - wy0 + 1, wx0, wy0, x1 - x0 + 1, y1 - y0 + 1, mon))
