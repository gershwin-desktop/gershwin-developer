# agg.py <watch.out>: aggregate the "@@ rc <n>" + backtrace blocks written
# by watch-retaincount.gdb into a net retain/release delta per calling
# function, skipping libobjc/runtime frames. Non-zero lines are the owners
# that still hold the object (or the unmatched release).
import re, collections, sys
txt = open(sys.argv[1]).read().split('@@ rc ')[1:]
prev = None
agg = collections.Counter()
ex = {}
for b in txt:
    lines = b.splitlines()
    rc = int(lines[0])
    d = 0 if prev is None else (1 if rc > prev else -1)
    prev = rc
    fr = [l for l in lines[1:] if l.startswith('#')]
    names = []
    for l in fr:
        m = re.search(r'in (.+?) \(', l) or re.search(r'#\d+\s+(.+?) \(', l)
        n = m.group(1) if m else '?'
        loc = re.search(r' at (\S+)$', l)
        names.append(n + ('@' + loc.group(1).split('/')[-1] if loc else ''))
    fn = None
    for n in names:
        if not re.match(r'(objc_|_objc|\?|__|object_|GSObject|NSDecrement|NSIncrement)', n) and 'libobjc' not in n:
            fn = n.split('@')[0]
            break
    agg[fn] += d
    ex.setdefault(fn, ' | '.join(names[:6]))
for fn, v in sorted(agg.items(), key=lambda x: -abs(x[1])):
    if v != 0:
        print(v, fn, '\n     ', ex[fn][:400])
