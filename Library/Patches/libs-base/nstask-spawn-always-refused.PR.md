Not opened yet (branch probonopd:fix-nstask-posix-spawn, against gnustep/libs-base master)

Title: NSTask: make posix_spawn() work instead of always falling back to fork()

On Linux `NSTask` never starts a program with `posix_spawn()`. It sets both `POSIX_SPAWN_SETSID` and `POSIX_SPAWN_SETPGROUP`; glibc calls `setsid()` first, and `setpgid()` then fails with `EPERM` because a session leader can not change its process group. So each launch makes a process which exits with 127, and then uses `fork()` after all, which #572 wanted to avoid in programs with threads. `strace -f` of a program which launches `/bin/true` once, on master:

```
setsid()                                = ...
setpgid(0, 0)                           = -1 EPERM (Operation not permitted)
exit_group(127)                         = ?
clone(child_stack=NULL, flags=CLONE_CHILD_CLEARTID|CLONE_CHILD_SETTID|SIGCHLD) = 25884
[pid 25884] setsid()                    = 25884
[pid 25884] execve("/bin/true", ["/bin/true"], ...) = 0
```

and with this change:

```
clone3({flags=CLONE_VM|CLONE_VFORK|CLONE_CLEAR_SIGHAND, exit_signal=SIGCHLD, ...}) = 25891
[pid 25891] setsid()                    = 25891
[pid 25891] execve("/bin/true", ["/bin/true"], ...) = 0
```

`POSIX_SPAWN_SETPGROUP` is dropped, since `setsid()` already makes the child the leader of a new process group. The rest of the change is what the code needs once it is really used:

The extra descriptors are closed with `posix_spawn_file_actions_addclosefrom_np()` instead of only those from 3 to 255. That needs glibc 2.34, so older versions use `fork()`, as they do in practice today. The slave of a pseudo terminal is opened in the child after `setsid()`, so it is the controlling terminal of the task. Until now the parent opened it before the refused attempt and kept it open, so the end of the output of a task on a pseudo terminal is never seen on master. Any error of `posix_spawn()` leads to `fork()`, so that a file which can not be executed (a script without an interpreter line) still ends with status 255 instead of making the launch fail. The empty signal mask from #793 is kept.

The new test is `Tests/base/NSTask/posix_spawn_session.m`. On master:

```
Failed test:     posix_spawn_session.m:105 ... a task is started without fork()
Failed test:     posix_spawn_session.m:121 ... the output of a task on a terminal ends
Failed test:     posix_spawn_session.m:123 ... the terminal is the controlling one of the task
```

With this change all NSTask tests pass, and the NSRunLoop, NSFileHandle, NSThread and NSOperation tests give the same results as on master. I tested with glibc 2.39 only. Systems other than Linux do not compile this code.

cc @pkgdemon
