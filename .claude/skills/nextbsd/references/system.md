# NextBSD basics

## No rc.d / rc.conf

- There is no `/etc/rc.conf`, `/etc/defaults/rc.conf` or `/etc/rc.d/`.
  `/usr/local/etc/rc.d` exists (from ports) but nothing runs it.
- `sysrc` is installed but broken: it prints
  `cannot open /etc/defaults/rc.conf` and exits 1. That (or the absence of the
  file) is a reliable probe for the no-rc.conf world. Code that persists
  settings with it (for example `network-helper setup-nic`) must skip and
  return success there, or the pref pane shows a spurious error alert.
- launchd runs daemons from plists in `/System/Library/LaunchDaemons/`
  (labels such as `org.nextbsd.wland`, `com.apple.IPConfiguration`,
  `com.apple.configd`); `RunAtLoad` + `KeepAlive` start and respawn them.

## Kexts, not klds

- `kldstat`/`kldload` commands are gone (the syscalls remain; `kldload()` of
  a built-in module gives EEXIST). Use `kextstat` (same columns).
- `kextstat -m <module>` is `kldstat -q -m` and takes the kernel MODULE name
  (`efirt`, `vmm`), not the kext name (`-m Wlan` fails although Wlan.kext is
  loaded). A kext lists its modules in Info.plist `NBSDModules` /
  `NBSDModuleFile`.
- `kextload -b <bundle-id>` or `kextload <path>.kext`. Kexts live in
  `/System/Library/Extensions` and `/Local/Library/Extensions`.
- Check for features (`/dev/...`, `kern.features.*`) instead of trying to load
  a module for them. For example the ALSA sequencer emulation needs `cuse`
  (`/dev/cuse`, `kern.features.cuse`), which older images lacked
  (nextbsd/nextbsd-kernel#231). Without it networkmidid stays up and
  `networkmidictl status` says `midi unavailable problem=...`.
- A Raspberry Pi has no UEFI runtime (no `/dev/efi`); there is no vmm kext,
  so no bhyve.

## Environment

- The default PATH lacks `/System/Library/Tools` and GNUstep: source
  `/System/Library/Makefiles/GNUstep.sh`. `cc`/`gcc` may be absent: use
  `clang`, and `gmake` (plain `make` is BSD make).
- No console keymap mechanism exists (no kbdcontrol job, no rc.conf), so
  keyboard settings apply to X only. Do not invent one; verify in the NextBSD
  wiki before adding any.

## Device tree without root

Linux code reading `/proc/device-tree` or `/sys/bus/usb` needs a NextBSD path
that also works as a normal user (setup assistant, session apps).

- There is no device tree in the file system, and `/dev/openfirm` (`ofwdump`,
  OFIOCGET) is root-only.
- `sysctl hw.fdt.dtb` holds the whole flattened device tree and is readable by
  anyone: `sysctlbyname("hw.fdt.dtb", ...)`, then walk the FDT structure block
  (magic 0xd00dfeed; tokens BEGIN_NODE 1, END_NODE 2, PROP 3, NOP 4, END 9).
  `/chosen` holds firmware values, for example `rpi-country-code` (4 bytes
  big-endian).
- `hw.fdt.model`, `hw.fdt.compatible`, `hw.fdt.serial-number` are ready
  strings. No kernel patch is needed for other properties.

## USB keyboards without root

- `usbconfig` and `/dev/usb` need root ("No device match or lack of
  permissions").
- `sysctl dev.hkbd.N.%desc` and `.%pnpinfo` (`vendor=0x... product=0x...`)
  list keyboards. `dev.ukbd` is the legacy driver and appends ", class ..."
  to `%desc`. Unit numbers stay sparse after unplugging. `dev.usbhid.N` lists
  every HID interface.
- Example: `fdtChosenProperty` in gershwin-components
  `LoginWindow/KeyboardManager.m` and
  `Assistants/AssistantFramework/KeyboardManager.m`.
