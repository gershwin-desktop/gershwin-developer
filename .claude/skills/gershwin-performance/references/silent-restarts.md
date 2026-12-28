# A process that keeps restarting

## Rule out the supervisor first

Read what restarts it. `gershwin-session` (gershwin-components) kills a
supervised app that stays above `CPU_RUNAWAY_RATE` (0.95 cores) for
`CPU_RUNAWAY_SECONDS` (10 s); check the constants in gershwin-session.c.
Measure that metric with a 1 Hz utime+stime sampler flagging streaks instead
of guessing.

## Otherwise it is dying, invisibly

- `ulimit -c 0` inherited from the supervisor plus
  `/proc/sys/kernel/print-fatal-signals` = 0 leaves neither core nor dmesg
  line. Check both before concluding "it exits cleanly".

```sh
cat /proc/sys/kernel/core_pattern            # where cores land
cat /proc/sys/kernel/print-fatal-signals
grep 'core file' /proc/<supervisor-pid>/limits
prlimit --pid <supervisor-pid> --core=unlimited   # same uid is enough; children inherit
gdb -batch -nx -ex bt /path/to/app /path/to/core
```

- Copy the suspect binary aside before rebuilding: PIE images make gdb map the
  wrong one onto an old core.
- Open several cores. Identical frames mean one deterministic bug, not a race.
  Read the arguments too: a garbage receiver or argument (tiny or wild
  address) is usually the real bug.
- Cores are large: keep one, delete the rest, and say so.

## Proving a crash is yours

Revert, rebuild, watch the core count stop rising over a longer window than
the crash interval. Then replay the trigger against the good build
(`xdotool keydown Alt_L; xdotool key Tab; ... keyup Alt_L`) and capture the
screen while the modifier is held: without proof the feature actually
appeared, "no crash" may mean the input never reached it.

A higher optimization level can expose undefined behavior (dangling or
uninitialized object that -O0 register spilling kept valid). A crash that only
appears at -O2 is a real bug to fix, not a reason to keep -O0.
