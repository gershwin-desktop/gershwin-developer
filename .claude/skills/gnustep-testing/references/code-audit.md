# Auditing for bugs and performance

Static plus measured: split, review against fixed classes, one finding form, re-verify, fix in small commits.

## Split

Areas of 10,000-25,000 lines along the app's seams (file operations, desktop view, shared library, Dock, X11), never raw line count; keep a class with its collaborator. One review pass per area; crossing areas duplicates work.

## Finding form (every finding)

```
<file>:<line> | bug|performance | confidence: high|medium|low
what: <observable problem, one sentence>
why: <cause in terms of the code>
how: <fix approach>
verified call path: <e.g. -[X scanForWindow:] <- 0.5s NSTimer <- app monitor start>
minimal fix: <smallest change that removes the problem>
```
Without a call path it is a suspicion. Keep an "Unconfirmed" section; neither drop nor promote silently.

## Bug classes

- Retain/release mismatches: alloc/init passed into a collection without release, `retain` meant as `release`, unbalanced `RETAIN` in one comparator branch, `ASSIGN` in init without `RELEASE` in dealloc (gnustep-memory-debugging).
- ARC code built without `-fobjc-arc` in a bundle makefile: owned values all leak. Prove with a small probe, not by reading flags.
- Timers/delayed performs re-added to a mode the process never runs leave a dead timer each round.
- Unremoved observers on long-lived singletons (fix anyway, so the pattern is not copied).
- Use-after-free under particular teardown order (prove with zombies, hard-red.md).
- Singleton path/state writing under `~/Library` without isolation in tests.
- A process-global handler installed for one purpose replacing a library's (e.g. `XSetErrorHandler` replacing libs-back's focus retry and exceptions): swap in only around calls that can raise, restore at once.
- Portability (below).

## Performance classes

- Busy-wait from a truncated or zero timeout (float to ms rounded down spins under 1 ms).
- Resource opened per query (`XOpenDisplay`, socket) inside something on a timer or per-item loop.
- Poll interval that decays smoothly instead of snapping to an idle floor.
- Retry/scan loop without bound for a thing that never appears.
- Redraw or menu rebuild at rest, or per data tick instead of on open (costs CPU and memory).
- Pictures at the wrong size: icon kept at stored resolution, tint pass decoding full size each time, one cached rep per drawn size.
- Separate round trips per item per poll (pid, title, class, map state per window) instead of once, cached.
Details: gershwin-performance, gnustep-memory-debugging.

## Portability

Grep `/proc/`, `/sys/`, absolute `/usr/bin|/sbin` tool paths (`/proc/mounts`, `/proc/<pid>/comm`, `/usr/bin/fusermount`, `/sbin/blockdev` are missing on FreeBSD/OpenBSD). Reuse an existing solution in the repo first (e.g. the `getmntinfo`-based `GWVolumeID.m` for mounts). Each hit needs a `GNUSTEP_TARGET_OS`-guarded alternative or a stated reason it is Linux only.

## Re-verify before fixing

Read the cited lines of every finding. High confidence usually holds; medium needs full context and some turn out wrong (dead code, the "missing" release in a category the grep missed). A false positive shipped as a fix can add the very bug (an extra release).

## Measure before claiming

Passively, same way before and after: `/proc/<pid>/stat` fields 14+15 over a fixed window; `strace -c -p <pid> -- sleep <n>` for syscall rate and mix (poll, writev, recvmsg, clone3, statfs, openat); thread count `ls /proc/<pid>/task | wc -l`. No gdb calls or input injection on a live desktop; interaction belongs in an isolated slot. Wait for the app to settle, not the first minute. See gershwin-performance.

## Organizing fixes

- Parallel agents: one git worktree each on disjoint files.
- One commit per fix; red/green where reachable headless, otherwise commit without a test and say so (no mirror test).
- Each commit builds alone with zero new warnings after `make clean && make`; braces on every if/else/for/while body, the file's own layout.
- Before finishing, compare with parallel audits by commit titles and touched files; drop duplicates, keep one only if it adds something (often a missing test). See gershwin-project-workflow.
