# Boot time

## Turn tracing on

```sh
# /boot/loader.conf.d/boottrace.conf (fsync it, sync, sync before reboot)
kern.msgbuf_show_timestamp="2"   # [uptime.usec] on every kernel message
kern.msgbufsize="2097152"        # a whole boot plus the previous one
hw.dri.debug="0x6"               # graphics work only: adds lines and time
```

The msgbuf survives a warm reboot; the current boot is the LAST block starting
at `[1.000000]`
(`n=$(grep -n '^\[1\.000000\]' f | tail -1 | cut -d: -f1)`). Early messages are
clamped to `[1.00000x]` until the timecounter runs.

## Clocks

- Wall clock = `kern.boottime` + stamp, good to a few ms once NTP ran
  (`ntpq -pn`).
- `/var/log/system.log` has 1 s resolution (`syslog -F raw` for more);
  Xorg.0.log lines carry date and time.
- `ls -l -D %T /var/log/*.log` gives each service's last write this boot
  (kextd.log, LoginWindow.log, audiod.log).
- Firmware and loader phases are visible only in an HDMI capture
  ([hdmi-capture.md](hdmi-capture.md)).

## Gap finder

```sh
awk -F'[][]' '/^\[/{t=$2+0; if (p!="" && t-p>0.25) printf "gap %.3f before [%s] %s\n", t-p, $2, substr($3,1,90); p=t}' dmlast
```

Milestones: `Trying to mount root`, `Root mount waiting for`, `lo0: link state`
(launchd up), `drmn0: <drmn>` (graphics kext attached), `VT: Replacing` (KMS
console), Xorg `glamor initialized`, and in system.log `launchd[1] has started
up` and the per-user launchd starting WindowManager, Workspace, Menu.

## Where the time goes (x86, warm reboot, NVMe ZFS root)

In order: firmware POST with GOP modeset (the largest, several seconds without
signal), loader, kernel root mount held by USB (`Root mount waiting for:
usbus0`, about 5 s), kextd loading graphics late, i915 EDID probing of every
port (about 0.4 s per probe), Xorg/glamor init, session apps.

## Known savings

- `hw.usb.no_boot_wait="1"` removes the USB root hold (the biggest win; on a Pi
  put it on the kernel cmdline, on a PC in loader.conf). ZFS root otherwise
  waits for every root-mount hold. The retry loop in parse_mount
  (`vfs.mountroot.timeout`, default 3 s, 0.1 s steps) still mounts a USB root
  pool that appears late; `vfs.mountroot.timeout="30"` adds margin.
- loader.conf.d is read in name order, last setting wins: name an override
  `zz-*.conf` and check with `kenv -q <var>`.
- `autoboot_delay` costs nothing measurable (the lua Startup Manager decides),
  and nextbsd-userland `tests/boot-test.sh` needs "Hit [Enter]": leave it.
- The Startup Manager (`/boot/lua/startup.lua`) counts down 3 s when more than
  one boot environment exists (after an update): `nextbsd_startup_delay="0"`;
  holding Option still opens it.
- kextd gets one kernel load request at a time in device tree order, so queue
  reordering cannot help. Loading the display driver for each
  `dev.vgapci.N.%pnpinfo` (IOCATIOCLOOKUP) before serving requests saves about
  1.5 s (nextbsd-userland#787).
- Loader preload of graphics kexts is not safe as is: the lua loader loads
  `*_load` modules in table order (unresolved dmabuf/drmn/ttm deps, no
  linker.hints for kext bundles) and i915 would request DMC firmware before
  root is mounted.

## Pitfalls

- Cold boot adds memory training: measure warm and cold before claiming a
  firmware saving.
- Shutdown time varies: separate it from boot with the capture.

## Test a USB-root boot without touching the internal disk

1. New GPT on the stick: efi 260M FAT16 (FAT32 needs more clusters) plus
   freebsd-zfs. Copy the ESP's EFI directory.
2. `zpool create -o cachefile=none -o altroot=<dir> <NewPoolName> <part>`,
   `zfs send -R <pool>@snap | zfs recv -F -u <NewPoolName>`, set bootfs,
   export. A different pool name avoids clashes; without zpool.cache the
   internal pool is not imported when booted from USB.
3. `efibootmgr -c -l <disk>p1:/EFI/BOOT/BOOTX64.EFI -L USB-test` puts the new
   entry FIRST: restore BootOrder with `-o`, then one-shot it with `-a -b N`
   and `-n -b N`; deactivate afterwards with `-A -b N`.
4. A stick that held a hybrid ISO keeps a cd9660 header at LBA 64 before the
   first partition: the loader boots the stale ISO kernel and it panics. Zero
   LBA 34-2047 (`kern.geom.debugflags=16`). Destructive: verify the device.

A panicked boot that resets through firmware is not in the next msgbuf.
