---
name: gershwin-performance
description: Use when a Gershwin or GNUstep process is slow, starts slowly, stutters, freezes, burns CPU while idle, sends too much X traffic, draws text bold or smeared, or uses too much RAM. Covers perf, heaptrack, callgrind, strace, X request attribution and counting, launch time, redraw cost, Distributed Objects push storms, main-thread stalls and PSS and X server memory attribution, with A/B verification.
---

# Gershwin performance

For leaks, unbounded growth and memory corruption use gnustep-memory-debugging.
For DO deadlocks and crashes use gnustep-debugging.

## Core rules

- Measure before profiling, profile before changing. A user's or your own
  suggested cause ("too many timers") is a hypothesis to check.
- On the live desktop stay passive (perf, strace -c, /proc, xprop, xwininfo):
  no input, no stops, no gdb function calls (they have crashed a live app).
  Reproduce and experiment in an isolated uitestN slot (gershwin-ui-testing).
- Always `pgrep -u <user> -x <App>`: test slots run the same binaries, and two
  PIDs break `-p`, `perf probe` and `/proc/$(...)`. Never `pkill -f <pattern>`:
  it matches your own shell. Kill by PID.
- Check `readlink /proc/<pid>/exe`: the running binary may not be the one you
  built.
- Take CPU figures with nothing attached; use perf only for distribution.
- One sample is noise: five 10 s samples, report mean and spread.
- Build for profiling with `-O2 -g -fno-omit-frame-pointer` (not `-O0`), or
  unwind with `perf record --call-graph dwarf`.
- Remove every uprobe afterwards (`sudo perf probe -l` must be empty).
- Report sample count and load with every number. Keep two claims apart: the
  change landed (binary evidence) and the total moved (measurement).
- The tools here are Linux (perf, /proc, glibc). On the BSDs use the
  equivalents (see references/launch-time.md for NextBSD) and verify.

## Workflow

1. Name the metric: CPU (one core or all, idle or during an action), latency
   (stall with low CPU), or memory (RSS, PSS, heap, X server).
2. Define a repeatable workload (launch, wait until idle, do it N times).
3. Size it with /proc ticks or PSS, then classify with syscall rates.
4. Attribute to a caller (perf, probes, dprintf), find the application cause.
5. Make one targeted change, re-measure with the same workload, A/B old and new
   alternately.

`/System/Library/Tools/profiler` (source in gershwin-components/Profiler) wraps
the common perf and heaptrack cases and takes `--json`; see
gnustep-memory-debugging for its memory commands. Use raw tools when it is
missing or lacks an option.

## Task -> reference

| Task | File |
|---|---|
| Measuring CPU honestly, perf, A/B, proving a flag landed | references/measuring.md |
| perf, valgrind, heaptrack command lookup and reading reports | references/tools.md |
| Idle CPU, busy-wait, timers, run loop, X event source | references/idle-cpu.md |
| App restarts silently, supervisor watchdog, core dumps | references/silent-restarts.md |
| Who makes X round trips and flushes; known patterns; stranded events | references/x-round-trips.md |
| Prove a change sends fewer X requests (A/B probe) | references/x-request-ab.md |
| Compositor frame pacing, damage sub-rects, request-count unit test | references/compositor.md |
| Menu or desktop process busy from DO pushes | references/push-storms.md |
| UI ignores clicks for seconds (main-thread stall) | references/main-thread-stalls.md |
| Slow application launch | references/launch-time.md |
| Stuttering drag, resize, tracking loop; slow off-screen rendering | references/redraw.md |
| Bold, smeared or doubled text (overdraw) | references/overdraw.md |
| Where RAM goes: PSS, heap high-water mark, transient jobs | references/ram-footprint.md |
| Memory the X server holds for clients; a slot that matches the desktop | references/ram-x-server.md |

## Scripts

| Script | Use |
|---|---|
| scripts/load-cost.sh | time the shared-library set with an empty main() |
| scripts/cg-drill.py | print a callgrind call tree top-down |
| scripts/compositor-uprobes.sh | perf uprobes on compositor paint path and libxcb |
| scripts/scroll-burst-measure.sh | record one scroll burst in a slot |
| scripts/scroll-burst-analyze.py | paints/s, gaps, per-paint counts (numpy) |
| scripts/present-msc-analyze.py | refreshes that showed no new frame (numpy) |
| scripts/damager.c | synthetic damage load |
| scripts/probe.m | count X requests of an old and new build |
| scripts/fake-wm-client-list.c | publish _NET_CLIENT_LIST on a bare Xvfb |
| scripts/pss-breakdown.sh | split PSS into heap, anon, SysV shm, files |
| scripts/xres.c | pixmap bytes per X client |
| scripts/xpix.c | every pixmap of one X client |
| scripts/icons.sh | _NET_WM_ICON bytes per client |
