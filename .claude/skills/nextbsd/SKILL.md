---
name: nextbsd
description: Use when Gershwin code must run or be debugged on NextBSD (launchd, no rc.conf) - OS detection, network and WLAN (wlan, scutil), power (powerd, pmset), sound and Bluetooth (audiod, bluetoothd), camera, system log, LaunchAgents and per-user launchd sessions, ZFS boot environments, computer name, sshd, Bonjour files, device tree or USB keyboards without root, or an SSH client rejecting NextBSD.
---

# NextBSD

FreeBSD-derived OS where **launchd** (Darwin userland) replaces rc.d and
rc.conf. It is the OS of the Gershwin Live ISO. Sources and wiki:
https://github.com/nextbsd (and https://github.com/nextbsd-ng).

## Core rules

- Detect at run time with `access("/bin/nextbsd-version", F_OK) == 0`.
  NextBSD compiles as `__FreeBSD__`, so `#ifdef` cannot tell them apart, and
  `GNUSTEP_HOST_OS` says freebsd. In GNUmakefile install rules use
  `[ -e /bin/nextbsd-version ]`; in a makefile `uname -s` = `NextBSD`.
- `uname -s` and `sysctl kern.ostype` return `NextBSD`, not `FreeBSD`: code
  matching the literal `FreeBSD` misses it.
- Never assume rc.conf or `sysrc`. Writes to `/etc/rc.conf`,
  `/etc/rc.conf.d/*` or `/usr/local/etc/rc.d/*` produce dead files. Gate them.
- Never link `/usr/lib/system` libraries (libnotify, liblaunch, ...) into a
  GNUstep process: they pull in the base Mach `libsystem_dispatch` next to
  Gershwin's own non-Mach libdispatch. Use a helper tool. See
  [references/power-and-notify.md](references/power-and-notify.md).
- Build C helpers on the target with `clang`. A Linux-built binary dies with
  `Abort trap` (exit 134).
- Verify behavior on a NextBSD machine; it behaves like neither Linux nor
  stock FreeBSD.
- Many NextBSD tools exit 0 on failure or work only as root: check output.

## Task -> reference

| Task | File |
|---|---|
| Differences from FreeBSD, detection, kexts, keymap, device tree and keyboards without root | [references/system.md](references/system.md) |
| WLAN, IP configuration, scutil, network state | [references/network.md](references/network.md) |
| powerd, pmset, display sleep, notify(3), libdispatch rule | [references/power-and-notify.md](references/power-and-notify.md) |
| audiod, virtual_oss, output selection, volume, test devices | [references/sound.md](references/sound.md) |
| Bluetooth (bluetoothd) and camera (camerad) | [references/bluetooth-and-camera.md](references/bluetooth-and-camera.md) |
| System log (ASL), daemon logs | [references/logging.md](references/logging.md) |
| Computer name, sshd, Bonjour files, passwordless sudo, boot environments and updates | [references/system-services.md](references/system-services.md) |
| LaunchAgents, per-user launchd, Aqua sessions, session restart | [references/launchd-sessions.md](references/launchd-sessions.md) |
| Claude desktop app rejects a NextBSD SSH host (crash warning inside) | [references/claude-code-ssh.md](references/claude-code-ssh.md) |

Related skills: **gershwin-remote-systems** (ssh, building and driving apps on
a remote box), **nextbsd-boot** (boot splash, boot time, black screen),
**nextbsd-kext-development** (drivers, kernels).
