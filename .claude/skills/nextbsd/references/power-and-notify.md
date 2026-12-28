# Power management, notify(3), libdispatch

Wiki: https://github.com/nextbsd/nextbsd/wiki/Power-Management. Gershwin code:
gershwin-components `Energy/EnergyPMSet.[hm]` (parsers and tests),
`EnergyDisplaySleepFollower`, `display-status.c` (helper).

## powerd / pmset

- `powerd` (`org.nextbsd.powerd`) owns the policy; `/usr/bin/pmset` is the
  client. Detect by pmset presence. There are no `hw.acpi.battery` /
  `hw.acpi.acline` sysctls, so FreeBSD code paths report a phantom battery.
- `pmset -g batt`: `Now drawing from 'AC Power'` plus
  ` -InternalBattery-0 (id=N)\t84%; discharging; 3:12 remaining present: true`.
  No battery = only the first line. Traps: `AC attached; not charging` has its
  own `;`; `(no estimate)` replaces the time; health ` (Poor/High)` comes
  before ` present: true`. Format source: nextbsd-userland
  `src/PowerManagement/pmset/pmset.m`.
- `pmset -g`: ` name   value`. Names may contain spaces
  (`Sleep On Power Button 1`); override notes follow the value.
- Settings need root: `sudo -A pmset -a displaysleep N` (SUDO_ASKPASS is in
  the session environment). powerd saves them system-wide: do not reapply
  per-user copies at login.
- Can it sleep: `ioreg -l -n IOPMrootDomain` shows
  `"IOSleepSupported" = No` on arm64 and VMs (plain `ioreg -n` prints no
  properties). `pmset sleepnow` then fails with 0xe00002c7.
- powerd does NOT blank the screen. It posts
  `com.apple.iokit.hid.displayStatus` (1 on, 0 off). The session must follow
  it (`xset dpms force off|on`) and zero X's own timers (`xset dpms 0 0 0`,
  X default is 600 s). xset is `/usr/local/bin/xset`.

## notify(3)

- `/usr/include/notify.h` is broken (needs a missing `os/base.h`): declare the
  prototypes yourself.
- Library: `/usr/lib/system/libnotify`
  (`-L/usr/lib/system -Wl,-rpath,/usr/lib/system`).
- `notify_register_file_descriptor` is unsupported (returns 1000000).
  `notify_register_check` + `notify_check` work (shared memory, cheap: poll
  once a second). There is no notifyutil.

## The libdispatch rule

Base NextBSD ships a Mach libdispatch (`/usr/lib/system`); Gershwin's GNUstep
is built against its own non-Mach libdispatch in `/System/Library/Libraries`
(see `Library/Scripts/install-system-domain.sh` in gershwin-developer). Both
in one process break GNUstep's fd-based dispatch sources; syslog shows
`BUG in libdispatch client: kevent add: "Invalid argument"`.

So never link libnotify, liblaunch or other `/usr/lib/system` libraries into a
GNUstep app, bundle or library. Put such calls in a small C helper tool (lines
on stdout, exit on stdin EOF) and read it with NSTask, as
`gershwin-display-status` and `gershwin-sound-device` do. Check the state of
nextbsd/nextbsd#945 and #950 before adding a new helper, in case the split has
been resolved. Check a process with `procstat -v <pid> | grep dispatch`.
