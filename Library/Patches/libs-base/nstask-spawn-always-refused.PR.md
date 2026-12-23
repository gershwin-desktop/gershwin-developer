On Linux NSTask tries `posix_spawn()` before `fork()`, but the attempt can never succeed: it asks for both `POSIX_SPAWN_SETSID` and `POSIX_SPAWN_SETPGROUP`, glibc calls `setsid()` first, and a session leader is not permitted to call `setpgid()`. Every launch therefore made a process that failed with `EPERM`, and then used `fork()` after all, which is what the code wanted to avoid in programs with threads. `strace -f` of any program that launches one task shows it:

```
setsid() = 8768
setpgid(0, 0) = -1 EPERM (Operation not permitted)
+++ exited with 127 +++
setsid() = 8769
execve("/bin/true", ...) = 0
```

`POSIX_SPAWN_SETPGROUP` is no longer used; `setsid()` already makes the task the leader of its own process group. Three things in that code would have gone wrong as soon as it worked:

- Only descriptors 3 to 255 were closed in the task. It now uses `posix_spawn_file_actions_addclosefrom_np()`. That needs glibc 2.34, so older versions use `fork()`, as they always did in practice.
- For a task on a pseudo terminal the parent opened the slave and kept it open, so the end of the task's output was never seen, and the terminal was not the controlling one of the task. The open was made before the refused attempt, so the first of these happens today. The slave is now opened in the child, after `setsid()`.
- Errors were read from `errno`, which `posix_spawn()` need not set. Now any error leads to `fork()`: nothing was executed at that point, and a task that can not be executed (a script that does not name its interpreter) goes on ending with status 255, as on systems without `posix_spawn()`, rather than raising an exception from `-launch`.

Tests/base/NSTask/posix_spawn_session.m covers it: 3 of its tests fail before (no `fork()`, end of the output of a task on a terminal, controlling terminal), none after. The descriptor test guards against the leak and passes both ways.

Measured on Linux (glibc 2.39) on master with the patches carried in gershwin-developer, not run on FreeBSD, where this code is not compiled. Not sent upstream yet.
