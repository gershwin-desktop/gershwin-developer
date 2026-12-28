---
name: gershwin-live-iso-vm
description: Use when a test needs a whole Gershwin system - replacing a system service or init script, the system bus, LoginWindow, autologin, a real boot - without touching the development machine. Boots a Gershwin Live ISO in QEMU/KVM with a persistence disk for rollback, ssh, VNC, monitor and screenshots.
---

# Gershwin Live ISO in a VM

A disposable Gershwin system for tests that need more than an Xvfb slot (for
app and WM tests use skill `gershwin-ui-testing`). Never test system services,
init scripts or boot changes on your own system.

## Core rules

- A Live system keeps changes in RAM: a reset starts clean. Use the persistence
  disk when a change must survive a reboot.
- Look up the Live image's account and its password in the project
  documentation (for example gershwin-components `minibus/Tests/LIVE-VM.md`)
  and pass them as `VM_USER`/`VM_PASS`; do not write them into files.
- Start QEMU with `-daemonize`: a plain background job dies with an agent
  session.
- Work in a durable directory, not `/tmp`.
- Build inside the guest; host binaries do not run on the BSD images and
  building there is the real test.
- Before blaming your change, run the same check on a fresh boot of the
  unmodified ISO.
- The VM takes 4 GB RAM: check `free -m` first, and stop it when done.

Host needs: `qemu-system-x86_64`, readable `/dev/kvm`, `xorriso`, `mkfs.ext4`,
`sshpass`, `socat`, ImageMagick.

## Workflow

```sh
export ISO=/path/to/gershwin-on-devuan.iso VM_USER=<user> VM_PASS=<from docs>
cp <skill>/scripts/*.sh <workdir>/ && cd <workdir>
sh setup.sh                  # once: kernel, initrd, persist.img
sh boot.sh
until ./vmssh.sh true 2>/dev/null; do sleep 3; done    # 20-30 s
./vmssh.sh 'cat /proc/cmdline; mount | grep " / "'     # persistence active?
```

Then snapshot, change, reboot, verify, roll back.

## Task -> reference

| Task | File |
|---|---|
| Persistence, copying and building, screenshots, reset, snapshots, autologin, BSD images | [references/operations.md](references/operations.md) |
| Swapping a service at run time, service boot test example | [references/services.md](references/services.md) |

Scripts: [scripts/setup.sh](scripts/setup.sh), [scripts/boot.sh](scripts/boot.sh),
[scripts/vmssh.sh](scripts/vmssh.sh) (command as the guest user),
[scripts/vmroot.sh](scripts/vmroot.sh) (shell script on stdin as root).
