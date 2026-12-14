# fix-timer-spin.patch

Why: on FreeBSD and Linux, libdispatch's timer handling could spin and keep
a core busy. The patch has two parts: FreeBSD kevent flags for the timer
clocks, and a minimum 1 ms delay when polling (overridable with
`LIBDISPATCH_TIMER_MIN_DELAY_MS`).

Kept local: the minimum delay works around the busy loop instead of
removing its cause, which upstream would not take as written. The FreeBSD
kevent part is superseded by upstream swiftlang/swift-corelibs-libdispatch#943
(relative kqueue deadlines for BSD timers); when the pin moves past it,
drop that part and check whether the spin is still there before keeping
the delay.
