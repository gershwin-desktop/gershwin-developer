---
name: gnustep-memory-debugging
description: Use when a GNUstep or Gershwin process grows without bound, leaks objects or windows, is killed by the OOM killer, or crashes from memory corruption or an over-released object. Covers the profiler tool, the object census, finding who holds an object, ARC and MRC ownership bugs, picture and timer leaks, static leak review, and AddressSanitizer and LeakSanitizer builds, reports and suppressions.
---

# GNUstep memory debugging

For footprint reduction without growth (PSS split, heap high-water mark, X
server memory) use gershwin-performance.

## Core rules

- Start from a rate, not a hunch. Measure growth before reading code.
- Ask in this order and stop as soon as one answers: how fast and whose memory,
  which class, which code.
- Name Objective-C leaks by class, not by C allocation stack.
- A fix that does not move the census is not the fix; say "partial". A visible
  retain cycle is not proof it is the holder.
- Test and reproduce in an isolated uitestN slot (gershwin-ui-testing); on the
  live desktop only passive tools. Check `ps -o user=` before killing anything:
  test sessions run the same binaries.
  Never `pkill -f <pattern>`: it matches your own shell; kill by PID.
- Verify with the same measurement on a settled process under the same load
  (skip the first minutes), and put before/after numbers in the commit message.
- Never take CPU or RAM figures from an ASan or zombie run.

## Workflow

| Question | Command | Profiler.app |
|---|---|---|
| How fast, whose memory? | `profiler memory <pid>` | Show Memory in Use (Cmd-U) |
| Which class piles up? | `profiler objects <program>` | Watch Objects in Use (Cmd-J) |
| Which code makes them? | `profiler allocations <pid>`, gdb | Record... > Heap memory |

```sh
P=$(pgrep -u $USER -x Menu); for i in $(seq 1 8); do
  printf "%s %s MB\n" "$(date +%T)" "$(( $(ps -o rss= -p $P)/1024 ))"; sleep 30; done
```

Heap and anonymous growth is the program's own allocation; libraries and mapped
files do not grow. A process of another user answers nothing: run as the owner.

Choose by symptom:
- Slow growth: census, then the creating code, then the holder.
- Gigabytes within seconds: a loop that never advances (finding-holders.md).
- Crash, corruption, over-release: ASan (asan.md).
- "Lost" blocks with allocation stacks: LeakSanitizer. "Held" but reachable
  (caches, lists, observers): census; LSan is silent.

## Task -> reference

| Task | File |
|---|---|
| Profiler tool, object census, census in session-started apps, GNUstep switches | references/census.md |
| Find creating code, retain-count watchpoint, heap scan, runaway growth, peaks | references/finding-holders.md |
| Known leak classes: ARC/MRC, pictures, timers, per-window, static review | references/leak-patterns.md |
| What ASan finds, ObjC meaning, options, noise, proving a fix | references/asan.md |
| Building with ASan, bundles, clang wrapper, stress recipe | references/asan-build.md |

## Scripts

| Script | Use |
|---|---|
| scripts/census.py | rate, snapshot and diff of the object census |
| scripts/wm-census.sh | run a build-tree WindowManager with the census in a slot |
| scripts/cycles.sh | open and close windows N times, then drain pools |
| scripts/who.gdb, scripts/who.py | find every reference to one object |
| scripts/objc-state.gdb | class, retain count, pending autoreleases |
| scripts/watch-retaincount.gdb | watchpoint on a retain count |
| scripts/agg.py | net retain/release per caller from the watchpoint log |
| scripts/addtimer-trace.gdb | who schedules timers |
