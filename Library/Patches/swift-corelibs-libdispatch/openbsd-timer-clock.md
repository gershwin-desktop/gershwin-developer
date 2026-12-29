# openbsd-timer-clock.patch

Why: on OpenBSD every program with a waiting dispatch timer kept a core
busy; Menu sat near 100% CPU and gershwin-session restarted it every 10 to
30 seconds. libdispatch arms its kqueue timers with `NOTE_ABSTIME` and a
deadline on the timer's own clock. OpenBSD reads `NOTE_ABSTIME` on the
realtime clock, so an uptime or monotonic deadline (a few thousand seconds)
is long past for the kernel: the timer fires at once and is armed again at
once until it is really due. The patch gives those two clocks the delay
instead of the deadline on OpenBSD; the wall clock keeps `NOTE_ABSTIME`. It
also drops the division of the delay to milliseconds that
fix-timer-spin.patch had for OpenBSD, which was never reached and is wrong
with `NOTE_NSECONDS`.

Applies after fix-timer-spin.patch (patches apply in name order).

Measured on OpenBSD 7.8: five one-second ticks cost 3.76 s of CPU before
and 0.25 s after, and the timers fire at the same times.

Kept local: not sent upstream yet. swiftlang/swift-corelibs-libdispatch#943
(relative kqueue deadlines for BSD timers) changes the same code; when the
pin moves past it, check whether OpenBSD still needs this.
