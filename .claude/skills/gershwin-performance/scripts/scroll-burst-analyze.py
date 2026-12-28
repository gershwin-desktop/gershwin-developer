#!/usr/bin/env python3
# Analyze one scroll-burst-measure.sh run: paints/s, paint gap p50/p90/max,
# gaps > 20 ms, per-paint counts of every probe/syscall, and runs of unchanged
# frames in the 30 fps capture. Adjust W, H and SCREEN to the capture.
# Usage: python3 scroll-burst-analyze.py <outdir/tag>
import collections
import re
import sys

import numpy as np

d = sys.argv[1]
ev = []
for l in open(d + '/events.txt'):
    p = l.split()
    if len(p) < 2:
        continue
    t = float(p[0].rstrip(':'))
    e = p[1].rstrip(':').split(':')[-1]
    ev.append((t, e))
c = collections.Counter(e for t, e in ev)
paints = [t for t, e in ev if e == 'd_paintAll']
if paints:
    span = paints[-1] - paints[0]
    gaps = np.diff(paints) * 1000
    print('paints %d over %.2fs = %.1f/s; gap ms p50 %.1f p90 %.1f max %.1f; '
          'gaps>20ms %d, <15ms %d' % (len(paints), span, len(paints) / max(span, 1e-9),
                                      np.median(gaps), np.percentile(gaps, 90), gaps.max(),
                                      (gaps > 20).sum(), (gaps < 15).sum()))
for k, v in sorted(c.items()):
    print('  %-24s %6d  per paint %.2f' % (k, v, v / max(1, len(paints))))

raw = np.fromfile(d + '/cap.gray', dtype=np.uint8)
W, H = 1400, 800
SCREEN = 1920 * 1080
n = raw.size // (W * H)
f = raw[:n * W * H].reshape(n, H, W).astype(np.int16)
changed = [(np.abs(f[i] - f[i - 1]) > 8).mean() * 100 for i in range(1, n)]
ch = np.array(changed) > 0.5
idx = np.nonzero(ch)[0]
if len(idx):
    seg = ch[idx[0]:idx[-1] + 1]
    runs = []
    r = 0
    for x in seg:
        if not x:
            r += 1
        else:
            if r:
                runs.append(r)
            r = 0
    print('capture frames %d; active span %d frames; changed %d, unchanged %d; '
          'unchanged-run hist %s' % (n, len(seg), seg.sum(), (~seg).sum(),
                                     dict(collections.Counter(runs))))
bb = []
for l in open(d + '/events.txt'):
    if 'd_bbox' in l:
        m = re.search(r'width=(0x[0-9a-f]+) height=(0x[0-9a-f]+)', l)
        if m:
            bb.append(int(m.group(1), 16) * int(m.group(2), 16))
if bb:
    bb = np.array(bb)
    print('painted bbox px: median %d (%.0f%% of screen), max %d'
          % (np.median(bb), np.median(bb) / SCREEN * 100, bb.max()))
