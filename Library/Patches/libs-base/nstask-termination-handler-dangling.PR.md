Not opened yet (branch probonopd:fix-nstask-termination-handler, against gnustep/libs-base master)

Title: NSTask: copy the termination handler, and return launch errors

`+[NSTask launchedTaskWithExecutableURL:arguments:error:terminationHandler:]` stores the handler without copying it. A block which uses local variables lives on the stack, so if the task ends after the method which launched it has returned, `NSTask` calls a block which no longer exists. The method also raises an exception when the task can not be launched, although it has an `error` argument.

The new test `Tests/base/NSTask/terminationHandler.m`, on master:

```
Failed test:     terminationHandler.m:88 ... a task which can not be launched raises no exception
Failed test:     terminationHandler.m:89 ... it gives no task, and an error
Failed test:     terminationHandler.m:96 ... the task keeps what its termination handler uses
```

The test does not go on to call the handler on master, since that could crash. With this change all NSTask tests pass, and the NSRunLoop, NSFileHandle, NSThread and NSOperation tests give the same results as on master.

The handler is now copied before the launch. It is released after it has been called, so that a handler which retains its own task does not leak it, or with the task if it was never called. A failed launch returns nil and sets `error`, instead of raising. I tested on Linux only.

cc @pkgdemon
