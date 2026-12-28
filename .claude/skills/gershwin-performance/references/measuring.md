# Measuring CPU honestly

## Establish the number

```sh
P=$(pgrep -u "$USER" -x Workspace)
A=$(awk '{print $14+$15}' /proc/$P/stat); sleep 20
B=$(awk '{print $14+$15}' /proc/$P/stat)
echo "$A $B $(getconf CLK_TCK)" | awk '{printf "%.2f%% of one core\n", ($2-$1)*100/$3/20}'
```

Several clients plus the X server at once:

```sh
S=20; P="$(pgrep -u $USER -x WindowManager) $(pgrep -u $USER -x Menu) $(pgrep -x Xorg)"
for p in $P; do echo "$p $(awk '{print $14+$15}' /proc/$p/stat)"; done > $T/t0
sleep $S
while read p t; do
  echo "$(cat /proc/$p/comm) $p $(awk -v t=$t -v S=$S '{printf "%.2f%%", ($14+$15-t)/S}' /proc/$p/stat)"
done < $T/t0          # assumes CLK_TCK 100; $T is a private scratch dir
```

- Let the app settle: a desktop app spends a sizable share of a core for the
  first minute after start (icons, thumbnails). Measure twice, a minute apart.
- `perf record --call-graph dwarf` copies 8 KB of stack per sample and can
  multiply the apparent load several times.
- The same binary on the same machine can differ severalfold between two
  single windows. Never A/B two builds on one window each.
- Normalize against the app's own work counters (events, paints/s,
  DamageNotify/s; an in-process profiler's call counts) before comparing
  builds or hours. If the rates differ, the comparison is invalid. On the live
  desktop, activity on screen is part of the number: compare paint rates too.
- Do not equate RSS, heap, live objects, virtual size and leaks.

## Did the change land, did the total move

- gmake does not echo compile lines, so grepping the log for a flag proves
  nothing. Ask make, then confirm in the binary (a hot function's size changes):

  ```sh
  make --eval 'pf: ; @echo "[$(ADDITIONAL_OBJCFLAGS)]"' pf
  ```

- Per-call averages can drop while the wall-clock total stays: then the time
  is in I/O (round trips, server bookkeeping, pixels), not local code. That is
  a result; report it and go after the I/O.
- `md5sum` after `make clean` proves a revert restored the known-good binary,
  which also keeps gdb and core files consistent with the process.
- Say which build each number came from. Before installing from a shared
  checkout, look for other uncommitted work in it: it would ship too.

## Choosing the lever

- CPU high: perf; decide between expensive function (self time) and high
  invocation count (children). Fix how often before how fast.
- CPU low but slow: blocking. Look at poll/futex/read, synchronous
  subprocesses, locks (`strace -f -tt -T -p PID`; strace slows the target, use
  it for ordering and gaps, not durations).
- GUI: profile the exact interaction (scroll, resize, type). Main-thread
  latency matters more than total CPU; 200 ms on the main thread beats seconds
  in a worker.
- Framework or runtime symbols on top (objc_msgSend, retain/release, NSArray,
  NSString): trace upward to the caller and count calls. Look for O(n^2)
  scans (containsObject: in a loop; build a set or dictionary once), repeated
  parsing/formatting, temporary object churn, rebuilt collections. Do not
  replace messaging with C or disable ARC because a symbol shows up.
- Temporary-object churn in long loops: an inner autorelease pool, only if
  measured.

## gdb as a counter

`dprintf` answers "who calls this and how often" without stopping the process:

```
dprintf _i_NSRunLoop_OPENSTEP_performSelector_target_argument_order_modes_,"PERF %s -> %s\n",(char *)object_getClassName($rcx),(char *)sel_getName($rdx)
```

- ObjC method symbols in release builds are `_i_Class__selector_parts_`
  (`_c_` for class methods); the `-[Class sel]` form often stays pending.
  "No source file named -[Class foo" means a misspelled selector (gdb parses
  it as file:line). x86_64 args: self `$rdi`, _cmd `$rsi`, then `$rdx`, `$rcx`.
- Plain C calls in the inferior (`object_getClassName`, `sel_getName`,
  `ivar_getOffset`) are safe in a test slot; Objective-C method calls can crash
  gdb or the target.
- DWARF ivar offsets are wrong under the non-fragile ABI: get them with
  `class_getInstanceVariable` + `ivar_getOffset` and index the object.
- gdb slows the target enough to hide timing bugs. Use it for "who and how
  often", never "how fast".
