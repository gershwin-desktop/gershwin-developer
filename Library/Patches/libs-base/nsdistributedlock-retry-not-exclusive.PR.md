Two processes can hold the same NSDistributedLock. `-tryLock` relies on directory creation failing when the directory exists. When it fails and the directory is gone a moment later, because the holder released the lock, it tries again, but with `createDirectoryAtPath:withIntermediateDirectories:YES`, which also succeeds when the directory exists. If somebody else took the lock in between, both have it. The unlock of the one then removes the lock of the other, whose own unlock raises an exception.

Reproducer: four threads that take and release one lock through objects of their own, for 5 seconds, three runs each:
```
before:  35051 to 37202 locks taken, two holders at once up to 4 times, 126 to 168 exceptions
after:   36207 to 39631 locks taken, never two holders, no exception
```
The retry now uses the same method as the first attempt, which fails when the directory exists.

Not sent upstream yet.
