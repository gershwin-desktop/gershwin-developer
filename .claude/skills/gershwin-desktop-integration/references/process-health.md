# Judging a process without crying wolf

Implementation: `gershwin-components/Processes` (`ProcessHealth.m`, which holds the current thresholds).

## What to report

- Kernel state is the state at the sampling instant: a busy process is almost always caught sleeping. Report what it did between two readings (busy / working / idle from CPU delta); keep raw state for a detail view. `Z`, `D`, `T` mean something themselves.
- "Peak" must come from the kernel (`VmHWM`, `ru_maxrss`); a peak since your program started equals the current value for anything stable.
- State what was measured next to the verdict ("grew by 240 MB over 12 min and never fell back"), so the user can disagree. Grade watch versus problem.

## Leak verdict

Monotonic growth is not enough (caches, allocators and warming VMs grow one way). Require all of:

1. a window: at least 3 min and 5 samples;
2. a rate and size: least-squares slope >= 0.5 MB/min and growth >= 20 MB;
3. no fall-back: largest drawdown <= 25% of growth (rules out sawtooth);
4. still climbing: the last third rises at >= half the minimum rate. Without this, startup growth followed by a flat line stays "leaking" forever.

Problem at >= 2 MB/min or >= 200 MB, else watch.

## Other rules (thresholds that avoid ordinary work)

- CPU >= 70% of a core unbroken for 60 s (problem at 5 min, or >= 95% for 3 min).
- Uninterruptible sleep `D` >= 10 s (problem at 30 s); say it cannot be killed until the wait ends.
- Zombie: blame the parent; killing the zombie does nothing.
- Major faults >= 200/s for 10 s: the machine is swapping.
- Threads +20 and >= 1.5x, never falling back.
- RSS >= 25% of RAM.

## History cost

Sample every 5 s but store every 30 s: 60 samples of {time, rss, cpu, threads} stay under 2 KB per process. Keep run-length state (busy since, blocked since) incrementally. A scan cut short by its time budget is incomplete: prune histories only after a complete round.

## Fixtures

Run as the test user in an isolated session; each triggers one verdict.

```python
# leaker: memory rate after ~3 min
import time
blocks = []
while True:
    blocks.append(bytearray(12 * 1024 * 1024))
    for i in range(0, len(blocks[-1]), 4096): blocks[-1][i] = 1
    time.sleep(10)
```

```python
# high-water mark far above current size
import time
block = bytearray(300 * 1024 * 1024)
for i in range(0, len(block), 4096): block[i] = 1
time.sleep(5); del block; time.sleep(3600)
```

```python
# one zombie child
import os, time
if os.fork() != 0: time.sleep(1800)
else: os._exit(0)
```

`sh -c 'while :; do :; done'` triggers the CPU verdict. Confirm with the kernel, not the app under test (`grep -E "VmRSS|VmHWM" /proc/<pid>/status`, `awk '{print $3}' /proc/<pid>/stat`). Wait out the rule's window, and kill the fixtures afterwards.
