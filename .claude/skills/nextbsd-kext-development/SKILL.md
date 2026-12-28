---
name: nextbsd-kext-development
description: Use when changing and testing a NextBSD kext (driver) or kernel on real hardware such as a Raspberry Pi - building the .ko on the target against the kernel SDK, swapping a running module, kext ABI version refusals, installing a Pi boot kernel image, hard hangs, serial console, WLAN throughput tests, or brcmfmac (BCM43455 SDIO) driver work.
---

# NextBSD kext development

## Core rules

- Never overwrite the installed kext while testing: work on a root-owned copy,
  so a reboot restores the stock driver.
- Check the ABI first: a kext loads only on a kernel with the same
  major.minor. Installing a newer kernel alone disables every kext, including
  WLAN.
- Before a test that may hang the machine: `sync`, start the log stream, warn
  whoever can power-cycle it, keep an Ethernet or serial path.
- Keep the old kernel on the FAT partition for rollback.
- Never read device MMIO through `/dev/mem` on a Pi (reset or panic).
- Ask before downloading artifacts or rebooting a shared machine.

## Workflow

1. Get the kernel SDK matching `uname -r`, build on the target.
2. Copy the kext bundle aside, put the new binary in, swap with `kldswap`.
3. Restart the dependent daemon, verify, measure.
4. Before rebooting, `fsync` every installed file.

## Task -> reference

| Task | File |
|---|---|
| Build on the target, swap the module, WLAN after a swap | [references/build-and-swap.md](references/build-and-swap.md) |
| Kext ABI checks, testing on an older-ABI, low-RAM board | [references/kext-abi.md](references/kext-abi.md) |
| Pi boot kernel images: install, rollback, test branches, SD diagnostics | [references/pi-kernel.md](references/pi-kernel.md) |
| Hangs, log streaming, serial console, WLAN measurement | [references/testing-safely.md](references/testing-safely.md) |
| brcmfmac SDIO findings | [references/brcmfmac.md](references/brcmfmac.md) |

Scripts:

- [scripts/kldswap.c](scripts/kldswap.c): unload and load in one process
  (`clang -o kldswap kldswap.c` on the target).
- [scripts/wlbench.sh](scripts/wlbench.sh) `<label> <ssh-target> <wlan-addr>`:
  WLAN-only connect time and throughput.

Related skills: **nextbsd**, **nextbsd-boot**, **gershwin-remote-systems**.
