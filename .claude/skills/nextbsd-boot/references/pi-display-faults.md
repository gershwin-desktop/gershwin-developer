# Raspberry Pi 5/500 display and boot faults

## Old logs

- No RTC: before NTP the clock is the last saved one, so different boots look
  hours or days apart. Split `/var/log/system.log` at `bootlog[0]: BOOT_TIME`
  or `---<<BOOT>>---`, not by date.
- Xorg startup errors also land in system.log. A 0-byte `Xorg.0.log.old` means
  a power cut lost it.
- The log has binary bytes: `LC_ALL=C tr -cd '\11\12\40-\176'`.

## Signatures

- Firmware saw no screen: `bcm2835_mbox_fb_init failed, err=5`,
  `Cannot find any crtc or sizes`, then XLibre exits forever with
  `xf86OpenConsole: No console driver found`. The system is alive; a headless
  boot can always look like this.
- WLAN not starting (looks like a hang from outside):
  `brcmfmac0: clock enable timeout`.
- "No signal" after idle minutes: DPMS (`xset q` says `Monitor is Off`).
- Reboot loop with and without screen: not the display, see card repair.
- Xorg segfaults at start in a loop, no `/dev/dri`, Xorg.0.log
  `open /dev/dri/card0: No such file`: DRM is a kext, and
  `kextload V3D.kext` says `built for kernel ABI X, running kernel is Y`. The
  booted kernel is older than the kexts (see Boot kernel).

## Boot recorder (no network needed)

A RunAtLoad plist in `/System/Library/LaunchDaemons` runs a script that every
2 s for 10 minutes saves dmesg, `ifconfig -a`, ps and the tails of system.log
and Xorg.0.log to `/var/db/<name>/boot<counter>/`, appends a heartbeat and
calls sync.

- Write files in place: `write .new; mv` loses them on a power cut.
- Firmware view of the screen: `/dev/vcio`, ioctl `_IOWR(100, 0, char *)`,
  tags 0x00040003 (physical size, 0x0 = no screen), 0x00040005 (depth),
  0x00040008 (pitch). The EDID tag 0x00030020 fails under KMS.
- Procedure: boot with the failing screen, wait 2 minutes, power off, boot
  headless (reachable), read the folders. Caps Lock still toggling = kernel
  alive.
- Remove it afterwards (move the plist aside, keep the logs).

## Mode tests

- `DISPLAY=:0 xrandr` as root. Success only means the mode was set: ask whether
  a picture appeared.
- Switch back to 1920x1080 after 20-30 s in the same command so a dead mode
  cannot strand the screen.
- `sysctl hw.clock.rpifw-m2mc.frequency` is 1.01 x TMDS clock: about 1.5 x
  pixel clock means 12 bits per color.

## 4K

Older driver builds use 12 bits, do not scramble on the second port and offer
modes they cannot show: XLibre picks 4K 60 Hz and stays black. Fix the driver,
do not add a mode-switching service: nextbsd-kernel-extensions-graphics PR 155
(default 8 bpc, merged) and PR 156 (only workable modes, scrambling over DDC on
both ports; check status). To install a PR build by hand (a graphics package
update overwrites it):

1. `gh run download <run> -n graphics-kexts-arm64`; replace only
   `VideoCore6KMS.kext/Contents/MacOS/VideoCore6KMS` in
   `/System/Library/Extensions` (new file plus mv, root:wheel 644).
2. Replace `overlays/nextbsd-vc4-kms.dtbo` on the FAT partition
   (`/dev/msdosfs/NEXTBSD`) with the one from the PR head's
   `graphics/vc4_kms/overlays/`.
3. Keep both old files aside and reboot.

The kext must match the running kernel; the version check does not prove it
(compare the commit in `uname -v`).

## Boot kernel: pkg upgrade does not update it

Where `config.txt` on the FAT partition has `kernel=<file>`, the firmware boots
that flat image, not `/boot/kernel*`, and `pkg upgrade` does not replace it
(nextbsd/nextbsd#1029; newer images may boot via U-Boot and loader.efi, check
config.txt). New kexts then meet an old kernel. Before rebooting after an
upgrade, compare `strings <image> | grep "Kernel Version"` with
`/boot/kernel.RPI5/kernel`. Get the matching raw image and install it as
described in **nextbsd-kext-development**.

## Card repair (reboot loop after an interrupted upgrade)

A power cut during `pkg upgrade` can leave `/bin` without files (no `sh`),
which looks like a hardware fault.

- Card in a Linux PC: partition 1 FAT, partition 5 UFS
  (`mount -t ufs -o ro,ufstype=ufs2`). Linux cannot write UFS.
- Find missing files by comparing with the packages in `var/cache/pkg` (zstd
  tar); `.pkgtemp.*` files mark an interrupted extraction.
- Repair needs a BSD (VM with the card attached) or a reflash. Before
  reflashing save `Local/Users` and the FAT partition.
- After flashing, `cmp` the whole card against the image (an automounter or a
  card dropping out of the reader spoils it).
- A fresh image has no WLAN: use Ethernet, then
  `wlan connect -w <ssid> <psk> wlan0`, piping the psk over ssh stdin, never
  printing it.
- After boot: `pkg check -s -a` (only mandoc.db may differ).
- Run long upgrades detached:
  `daemon -f -o <log> sh -c 'pkg upgrade -y -r NextBSD; echo RC=$?; sync'`.
