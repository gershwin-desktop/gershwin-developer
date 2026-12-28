# Build and hot-swap a kext

## Build on the target (no cross toolchain, no CI)

A NextBSD Pi has `/usr/local/bin/clang`, `ld.lld`, `/usr/bin/bmake` and
`/usr/share/mk`, but no `/usr/src`. The kernel SDK supplies headers,
`sys/conf/kmod.mk` and the generated `opt_*.h` / `*_if.h`:

```sh
gh release download continuous -R nextbsd/nextbsd-kernel --pattern kernel-sdk-arm64.tar.gz
scp kernel-sdk-arm64.tar.gz <user>@<host>:kextbuild/   # unpacks to kernel-sdk/
# on the target, in the kext directory (its Makefile includes <bsd.kmod.mk>):
K=$HOME/kextbuild/kernel-sdk
bmake -j2 SYSDIR=$K/sys KERNBUILDDIR=$K/obj CC=/usr/local/bin/clang LD=/usr/local/bin/ld.lld
```

- Check `KERNEL-ABI-VERSION` in the SDK against the running kernel
  (see [kext-abi.md](kext-abi.md)).
- `-Werror` is on: a clean build has no warnings.
- Copy sources with `tar -cf - <dir> | ssh ... 'tar xf -'`, without
  `</dev/null` on that ssh (it replaces the pipe).
- Keep build trees under `$HOME`, not `/tmp` (tmpfs).

## Swap the running module

- `kextunload -b <id>` prints "unloaded", but the autoloader reloads the stock
  kext from its IONameMatch personality within a second, and
  `kextload <copy>.kext` then just matches the loaded one.
- Use [../scripts/kldswap.c](../scripts/kldswap.c):
  `sudo ./kldswap <loaded-file-name> /path/to/new.ko`. The name is what
  `kextstat` shows (the kext executable, for example `BroadcomFMAC`), not
  `if_brcmfmac.ko`.
- Copy the bundle (`cp -R /System/Library/Extensions/X.kext $HOME/kextbuild/`)
  and put the new .ko in as `Contents/MacOS/<exe>`.
- Swap back: `kldswap <name> /System/Library/Extensions/X.kext/Contents/MacOS/<exe>`.

## WLAN after a driver swap

- wland often does not re-associate (`ssid ""`, `CTRL-EVENT-SCAN-FAILED`, scan
  ioctl EINPROGRESS); the stock driver does the same.
  `sudo launchctl stop org.nextbsd.wland` (KeepAlive restarts it) fixes it
  within about 20 s.
- Deploy loop: tar the source over, bmake, copy into the kext copy, kldswap,
  sleep 5, stop wland, wait until `ifconfig wlan0` shows the expected ssid.
- `sdiob_rw_extended_cam: Failed to read ... error=5` with
  `firmware ver ioctl failed: 55` at attach: the SDIO card is wedged, only a
  power cycle helps.
