On Unix NSTask collects ended child processes with `waitpid(-1, ...)`, so it also takes the exit status of children it did not start: a child of `fork()`, `popen()` or `system()` in another thread, or of a library. The code which started such a child then gets `ECHILD` from its own `waitpid()` and never learns how the child ended. Reproducer:

```objc
#import <Foundation/Foundation.h>
#include <errno.h>
#include <sys/wait.h>
#include <unistd.h>

int main()
{
  NSAutoreleasePool *arp = [NSAutoreleasePool new];
  NSTask *task;
  int status = 0;
  pid_t pid;
  pid_t result;

  pid = fork();
  if (0 == pid)
    {
      _exit(7);
    }
  task = [NSTask launchedTaskWithLaunchPath: @"/bin/true"
                                  arguments: [NSArray array]];
  [task waitUntilExit];
  result = waitpid(pid, &status, 0);
  if (result == pid)
    {
      printf("own child: exit status %d\n", WEXITSTATUS(status));
    }
  else
    {
      printf("own child: waitpid() failed: %s\n", strerror(errno));
    }
  [arp release];
  return 0;
}
```

master with the patches carried in gershwin-developer:

```
own child: waitpid() failed: No child processes
```

With the change:

```
own child: exit status 7
```

GSPrivateCheckTasks() now asks each task in activeTasks to collect its own child, as the Windows implementation already does, and waits for no other process. activeTasks retains a task until its child has been collected, so a task which the program has released is still collected.

What changes for programs: a child started without NSTask and never waited for is no longer collected as a side effect of NSTask being used in the same process, and stays a zombie until the program waits for it or exits. Each check costs one waitpid() per running task instead of one per ended child: with 1000 tasks running, launching and waiting for 200 short tasks took 1.43 s of CPU time instead of 0.67 s here.

Tests/base/NSTask/otherChildren.m covers it: 2 of 6 tests fail on master with the patches carried in gershwin-developer, none with the change, on Linux with and without USE_POSIX_SPAWN. Both builds end in fork(), because the posix_spawn() attempt is refused with EPERM. Not tested on FreeBSD. Not sent upstream yet.
