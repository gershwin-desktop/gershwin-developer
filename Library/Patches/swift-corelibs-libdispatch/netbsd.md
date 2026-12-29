# netbsd.patch

Why: libdispatch has no NetBSD support, and pkgsrc has no package of it, so
nothing of Gershwin built on NetBSD. The patch adds NetBSD next to FreeBSD
and OpenBSD wherever the sources tell the platforms apart:

- thread ids are LWP ids (`_lwp_self()`), shifted like on FreeBSD to leave
  room for the lock flag bits;
- waiting on an address uses NetBSD's futex, called through
  `syscall(SYS___futex, ...)` because libc has no wrapper for it;
- kqueue timers use `NOTE_NSECONDS` and `NOTE_ABSTIME` as on FreeBSD
  (NetBSD 10 and later);
- there is no `CLOCK_UPTIME`, so uptime is `CLOCK_MONOTONIC`;
- the worker monitoring counts runnable LWPs with the `kern.lwp` sysctl;
- `pthread_setname_np()` takes a format string and an argument;
- `EVFILT_FS` exists but most of its `VQ_*` events do not, so the vfs
  source type is left out as on the other BSDs without them.

Tested on NetBSD 11.1 amd64: the 23 tests of the test suite pass.

Not sent upstream yet. It is self-contained (only `#if defined(__NetBSD__)`
additions), so it can go to swiftlang/swift-corelibs-libdispatch as is.
