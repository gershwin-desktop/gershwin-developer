# Reading the process table

Worked example: `gershwin-components/Processes`.

## Sources per OS

| | Linux | FreeBSD / NextBSD | OpenBSD | other |
|---|---|---|---|---|
| list | `/proc` | `sysctl KERN_PROC` | `sysctl KERN_PROC` | `ps` |
| cpu | `stat` utime+stime | `ki_rusage` | `p_uticks`+`p_sticks` | `ps` TIME |
| rss | `stat` field 24 (pages) | `ki_rssize` (pages) | `p_vm_rssize` (pages) | `ps` RSS (KB) |
| threads | `stat` field 20 | `ki_numthreads` | - | - |
| major faults | `stat` field 12 | `ki_rusage.ru_majflt` | `p_uru_majflt` | - |
| memory peak | `status` `VmHWM` | `ki_rusage.ru_maxrss` | `p_uru_maxrss` | - |
| owner | `stat()` of `/proc/<pid>` | `ki_uid` | `p_uid` | `ps` USER |

Pick the source by what works (`/proc`, then sysctl, then `ps`), not by `uname`: FreeBSD's procfs is usually unmounted, and mounted it has no `/proc/<pid>/stat`, so a Linux parser must fall through rather than report an empty machine. (Choosing among OS interfaces is detection, not a silent error fallback.)

## Linux /proc traps

- The name can contain spaces and parentheses: take it between the first `(` and the last `)` (`strrchr`), and parse fixed fields after that. `sscanf("%d (%[^)])")` shifts every later field.
- After that `)` the state is field 1, so proc(5) field N is N-2: ppid 2, majflt 10, utime 12, stime 13, num_threads 18, starttime 20, vsize 21 (bytes), rss 22 (pages, times `sysconf(_SC_PAGESIZE)`).
- Identity is pid plus starttime; pids are reused. Key histories by both and drop them when the pair changes.
- A zombie has no cmdline. Skipping empty-cmdline processes (to hide kernel threads) hides zombies: keep state `Z` and name them from `comm`.
- Owner: one `stat()` of the directory, not parsing `status`. Cache uid -> name per scan (`getpwuid` hits the name service).
- Read `VmHWM` only for the process shown in detail.

## BSD sysctl traps

- `kinfo_proc` differs everywhere: FreeBSD `ki_*`, OpenBSD `p_*`, NetBSD `kinfo_proc2` via `KERN_PROC2`, DragonFly `kp_*`. Compile the sysctl path only for those whose names you use; wrong names fail to build or read plausible garbage.
- OpenBSD's `KERN_PROC` takes entry size and count in the mib: `int mib[6] = {CTL_KERN, KERN_PROC, KERN_PROC_ALL, 0, sizeof(struct kinfo_proc), 0}`, and `mib[5] = len / sizeof(struct kinfo_proc)` before the second call. The 4-element FreeBSD form gives EINVAL and silently lands on the fallback: check which path runs.
- `P_SYSTEM` differs between BSDs: never define it yourself; filter only where the header does.
- OpenBSD gives CPU as tick counters (convert with `sysconf(_SC_CLK_TCK)`; verify), FreeBSD as `struct rusage` timevals (`ru_utime`, `ru_stime`).

## The ps path

- `%CPU` is a lifetime average: never feed it to a "busy" rule.
- TIME is a counter: difference two readings. Parse `12.34`, `3:07`, `1:02:03`, `2-03:04:05` (days before the hyphen, last field may be fractional): split off days at `-`, then `seconds = seconds * 60 + field` over the `:` parts.
- BSD STAT is multi-character (`Ss`, `R+`): read the first only.
- No thread count, faults or peak: let those rules not fire and omit the UI lines rather than show 0.
- Unit test anywhere: parse the running system's `ps aux` line for your own `getpid()` and assert owner, rss, command and CPU counter; this validates the format on each BSD.
