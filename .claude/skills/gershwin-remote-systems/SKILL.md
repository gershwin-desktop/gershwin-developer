---
name: gershwin-remote-systems
description: Use when working on a remote Gershwin test system over SSH or VNC (Live ISO, installed box, Raspberry Pi, BSD or Linux machine) - connecting, detecting the OS, copying and building sources without rsync, GNUstep and session environment over ssh, installing, DriveUI and screen capture remotely, and debugging apps or Xorg on the target.
---

# Remote Gershwin test systems

Test machines run different OSes: NextBSD (also the Live ISO), FreeBSD,
OpenBSD, various Linux. Credentials for the Live ISO are in the project
documentation; for other machines ask their owner.

## Core rules

- Detect the OS first (`uname -s`, `sysctl kern.ostype`, tool presence); never
  assume Linux or "FreeBSD-like". Linux ABI compatibility can make `uname` lie.
- Check whether the box is a wiped-on-reboot Live system or an installed one
  (`mount`, `df /`).
- The local source tree is the source of truth: fix locally, copy the source
  over, build natively, install, test. Never copy a binary built on another OS.
- Install to the SYSTEM domain only; check `/Local` stays clean.
- Do not commit or push from a remote fix unless asked.
- Machines may be shared: build outside the shared `/Developer` checkout
  (`$HOME/Developer/<task>`), ask before restarting shared apps (System
  Preferences) or rebooting, and if ssh is refused during a reboot, wait.
- End `ssh` commands with `</dev/null`, EXCEPT when piping data into ssh.
  Give test runs a time limit.

## Workflow

1. Connect, identify the OS.
2. Reproduce with logs captured to files.
3. Find the cause in the local source and fix it.
4. Copy the source, build on the target, install, test there.
5. Make sure the local tree has every change.

## Task -> reference

| Task | File |
|---|---|
| ssh options, copying a tree, environment over ssh, building and installing | [references/connect-and-build.md](references/connect-and-build.md) |
| Running and driving GUI apps: session env, DriveUI, screenshots, elevated apps | [references/gui-over-ssh.md](references/gui-over-ssh.md) |
| Live system and installed NextBSD box specifics | [references/live-system.md](references/live-system.md) |
| Debugging on the target: Xorg CPU, hangs, use-after-free, late window frames | [references/debugging-on-target.md](references/debugging-on-target.md) |

Related skills: **nextbsd**, **nextbsd-boot**, **gershwin-ui-testing**,
**gnustep-debugging**, **gershwin-live-iso-vm**.
