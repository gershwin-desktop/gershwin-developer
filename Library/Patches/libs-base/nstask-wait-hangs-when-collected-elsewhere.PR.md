When something other than NSTask collects the exit status of a task's child (a `waitpid(-1, ...)` in the program or in a library, a SIGCHLD handler), or when the process ignores SIGCHLD so that the system keeps no exit status, `waitpid()` for that child fails with `ECHILD`. NSTask ignored that, so `-isRunning` returned YES for ever, `-waitUntilExit` never returned and no NSTaskDidTerminateNotification was posted. Reproducer:

```objc
#import <Foundation/Foundation.h>
#include <signal.h>
#include <sys/wait.h>

static void alarmed(int sig)
{
  const char *msg = "still in -waitUntilExit after 5 seconds\n";

  write(1, msg, strlen(msg));
  _exit(1);
}

int main()
{
  NSAutoreleasePool *arp = [NSAutoreleasePool new];
  NSTask *task;

  task = [NSTask launchedTaskWithLaunchPath: @"/bin/true"
                                  arguments: [NSArray array]];
  /* What a library, or a SIGCHLD handler of the program, may do.  */
  while (waitpid(-1, 0, 0) < 0)
    ;
  signal(SIGALRM, alarmed);
  alarm(5);
  [task waitUntilExit];
  printf("task ended, status %d\n", [task terminationStatus]);
  [arp release];
  return 0;
}
```

master with the patches carried in gershwin-developer:

```
still in -waitUntilExit after 5 seconds
```

With the change:

```
2026-12-23 07:56:33.268 r2[32065:32065] Warning ... the exit status of task 32067 was collected by other code (or SIGCHLD is ignored)
task ended, status -1
```

-_collectChild now treats `ECHILD` as the end of the task. The real status can not be known, so the task reports a termination status of -1, which no process can exit with, and NSTaskTerminationReasonExit, and logs a warning. The notification is posted and the termination handler called once, as for any other task.

So that an `ECHILD` is never mistaken, -_collectChild calls waitpid() with tasksLock held and takes the task out of activeTasks in the same step. A thread which finds the task gone from activeTasks knows that another thread has collected the child and is about to record its status, and leaves the task alone. This relies on GSPrivateCheckTasks() collecting children through -_collectChild only, which is the change that stops NSTask from collecting the children of other code; this one has to go in after it. -_terminatedChild:reason: now only removes its own entry from activeTasks, since by then a new task may have been given the same process id.

Tests/base/NSTask/collectedElsewhere.m covers it: 7 of 10 tests fail on master with the patches carried in gershwin-developer, none with the change, on Linux with and without USE_POSIX_SPAWN. Both builds end in fork(), because the posix_spawn() attempt is refused with EPERM. Not tested on FreeBSD. Not sent upstream yet.
