# Tool lookup

Use the cheapest tool that answers the question; escalate only when needed.

## perf

```sh
perf record -F 99 -g -- ./App          # or -p PID -- sleep 10
perf record --call-graph dwarf,16384 -p PID -o perf.data -- sleep 10
perf report --children                  # --stdio for text; --no-children for self
perf report -g caller,0.5,callee --no-children --percent-limit 5
perf report --tid PID --percentage relative
perf top -p PID                         # live exploration
perf annotate                           # inside one hot function
perf stat -d -- ./App                   # task-clock, instructions, cache misses, faults
perf record -e cache-misses -g -- ./App
perf diff before.data after.data
perf script -i perf.data > out.perf
stackcollapse-perf.pl out.perf | flamegraph.pl > flame.svg   # width = sampled time
```

- Frame-pointer `-g` gives unresolved hex callers through libobjc2 and GNUstep
  libraries built without frame pointers; use `dwarf`. Raw reports are huge:
  redirect to a file and trim.
- Self = time in the function; Children = inclusive, which says nothing about
  the function body being expensive.
- `unknown` symbols: stripped binary, missing debug symbols or unwind info.
- Permission errors: check `/proc/sys/kernel/perf_event_paranoid`. Changing it
  is a system setting; ask first, or use callgrind.
- A failed `perf record` leaves the old `-o` file, and `perf report` shows it
  happily. `rm -f` first and check the hit count.

Group stacks yourself when `perf report` is not enough:

```sh
perf script -i real.data --tid $PID -F ip,sym > stacks.txt   # split on blank lines
```

## Heap and RSS

```sh
/usr/bin/time -v ./App                  # maximum resident set size
grep -E 'VmRSS|VmPeak|VmSize|VmData|VmStk|VmLib' /proc/PID/status
cat /proc/PID/smaps_rollup
heaptrack ./App ; heaptrack_print FILE  # or heaptrack_gui
valgrind --tool=massif ./App ; ms_print massif.out.*
```

heaptrack separates allocation volume and count (churn) from peak and retained
memory. Large totals with small retained memory are churn, not a leak. It
needs the program started under it (attaching injects and can crash the
target). RSS far above the live heap means mmap, shared memory, graphics
buffers, thread stacks or allocator retention: see references/ram-footprint.md.

## Valgrind (when perf is unavailable or instruction counts are needed)

```sh
valgrind --tool=callgrind ./App ; callgrind_annotate callgrind.out.*   # kcachegrind
valgrind --tool=cachegrind ./App ; cg_annotate cachegrind.out.*
valgrind --tool=memcheck --leak-check=full --show-leak-kinds=all --track-origins=yes ./App
```

Valgrind is many times slower; never compare its timings with normal ones.
Sanitizers, zombies and GNUstep allocation statistics: gnustep-memory-debugging.
Never benchmark under ASan or NSZombieEnabled.

## GNUstep switches

`NSDebugEnabled=YES ./App` turns on GNUstep debug logging. Check the installed
`NSDebug.h` under `/System/Library/Headers` before relying on any
`GSDebug...` function.
