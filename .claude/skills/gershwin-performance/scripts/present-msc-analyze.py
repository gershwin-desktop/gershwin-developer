#!/usr/bin/env python3
# Count display refreshes that showed NO new compositor frame during a burst.
# Input present.txt: one line per Present CompleteNotify on the compositor's
# output window, "time msc ust mode" (mode as in the Present spec: 0 copy,
# 1 flip, 2 skip, 3 suboptimal copy), from a small xcb watcher that selects
# XCB_PRESENT_EVENT_MASK_COMPLETE_NOTIFY on that window. msc is the refresh
# counter, so steps > 1 between shown frames are repeated frames.
# Usage: python3 present-msc-analyze.py <dir containing present.txt>
import collections
import sys

import numpy as np

d = np.loadtxt(sys.argv[1] + '/present.txt')
msc = d[:, 1]
ust = d[:, 2]
mode = d[:, 3].astype(int)
act = mode != 2
print('completes %d, modes %s' % (len(d), dict(collections.Counter(mode))))
dm = np.diff(msc[act]).astype(int)
du = np.diff(ust[act]) / 1000
print('msc step between shown frames: %s' % dict(collections.Counter(dm)))
print('ust gap ms p50 %.2f min %.2f max %.2f' % (np.median(du), du.min(), du.max()))
span = msc[act][-1] - msc[act][0]
print('vblanks spanned %d, frames shown %d, vblanks without new frame %d'
      % (span, act.sum(), span + 1 - act.sum()))
