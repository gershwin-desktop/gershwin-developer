`+launchedTaskWithExecutableURL:arguments:error:terminationHandler:` stored the handler without copying it. A block which uses variables of its surroundings lives on the stack until it is copied, so once the method that launched the task had returned, NSTask called a block that no longer existed. The method also raised an exception when the task could not be launched, instead of returning nil and setting `error`.

The handler is now copied, and set before the task is launched. It is released after it has been called, so that a task which its own handler retains is freed, or with the task if it was never called. Launch errors are returned through `error`.

Tests/base/NSTask/terminationHandler.m covers it: before, 3 of its tests fail (an exception is raised, there is no error, and what the handler uses is freed while the task runs), and the ones which would call the handler are left out as they could crash. None fails after.

Measured on Linux on master with the patches carried in gershwin-developer, with and without `USE_POSIX_SPAWN`. Not run on FreeBSD. Not sent upstream yet.
