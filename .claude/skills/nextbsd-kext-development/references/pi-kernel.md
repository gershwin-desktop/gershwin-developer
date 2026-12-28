# Raspberry Pi kernel images

## What boots

On SD images where `config.txt` has `kernel=<file>`, the firmware boots that
file from the FAT partition (`/dev/sdda0s1`, or `/dev/msdosfs/NEXTBSD`)
directly: no loader, and `/boot/kernel/kernel` is NOT what runs. Check
config.txt and compare `sysctl -n kern.version` with
`strings <image> | grep "Kernel Version"`.

The firmware needs a raw arm64 Image (`file` says "Linux kernel ARM64 boot
executable Image", magic `ARMd` at offset 56). `objcopy -O binary` of the ELF
is NOT bootable (the header is added by CI).

## Get an image

- Release: asset `rpi5-kernel8-arm64.img` or `rpi500-kernel8-arm64.img` of the
  `continuous` release of nextbsd/nextbsd-kernel; verify sha256 and the version
  string against `/boot/kernel.RPI5/kernel`.
- CI run: `gh run download <run> --repo nextbsd/nextbsd-kernel -n
  rpi5-kernel8-arm64` (the ELF artifact is for loader.efi).

## Install and roll back

```sh
mkdir -p /tmp/efi   # tmpfs: recreate after every reboot
mount -t msdosfs /dev/sdda0s1 /tmp/efi
```

Copy the new image under a NEW name, back up config.txt, change only `kernel=`
(under `[pi5]`), keep old images, `fsync`, `sync`, `umount`, reboot. Or
replace `kernel8.img` after copying it to `kernel8.img.<sha>`; an existing
`kernel8.img.old` may be an older build. If it no longer boots, edit the card
in another machine.

The root file system is on the same SD card: never rescan or reset its CAM bus
at runtime.

## Test kernels

- Build from the branch the box already runs (CI on a test branch, for example
  `gh workflow run <id> --ref <branch>` if branches do not build on push);
  building on the Pi is too slow. A newer minor version will not load the box's
  kexts.
- If CI fails at the first patch in prepare-src.sh because the toolchain
  image's /usr/src moved, pin the container image in
  `.github/workflows/build.yml` on a throwaway branch to an older
  `<target>-fbsd-<sha>` tag (list tags anonymously with a ghcr.io token at
  `/v2/nextbsd/nextbsd-toolchain/tags/list`; check the releng branch of the sha
  with the GitHub compare API). Never merge such a branch.
- For kexts of an older SDK, point BUILD_RELEASE at that SDK on the test
  branch.
- DTrace has no fbt probes and the kernel has no CAMDEBUG: add device_printf to
  a patch to make a path visible.

## SD diagnostics

- `sysctl dev.sdhci_bcm2712.0.slot0.debug.dumpcaps` / `.dumpregs` print to
  dmesg (Host ctl2, clock; `Clock: 0x207` is 50 MHz high speed).
- Read speed: `dd if=/dev/sdda0 of=/dev/null bs=1m count=256 skip=<N>` (vary
  skip to avoid the cache).
