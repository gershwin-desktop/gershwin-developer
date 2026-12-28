# Kext ABI

## The check

kextd/kextload (`__OSKextIsBuiltForInstalledKernel` in
`src/kext_tools/kext.subproj/OSKext.c`, a plain `CFEqual`) require a kext's
`NBSDKernelABIVersion` to equal the major.minor of `kern.osrelease`.
`/var/log/kextd.log`: `Can't load <id> - built for kernel ABI 27.1, running
kernel is 27.0.0.` (OSReturn 0xdc00800e). The FreeBSD module check itself
(`MODULE_KERNEL_MAXVER`) would accept the whole major; relaxing kextd is
nextbsd/nextbsd-kernel#490 (check status).

CI builds kexts and the `continuous` SDK for the newest minor version, so a box
one minor behind refuses every CI-built kext. Installing a newer kernel alone
stops every kext at the next boot, BroadcomFMAC (WLAN) and Zram included: a
board reachable only over WLAN loses ssh.

Before installing a kernel compare `strings kernel8.img | grep "Kernel
Version"` with `uname -r`. If major.minor differs, either install matching
kexts (built against that kernel's SDK) or build a test kernel from the branch
the box already runs plus only the new commits
([pi-kernel.md](pi-kernel.md)).

## Testing a new kext on a box with an older ABI

Do not update the box kernel for this. Compile the new source on the box
against the box's own SDK and keep the box's Info.plist:

- A small kext needs no bmake: call clang and ld.lld with the kernel flags
  (`-ffixed-x18`, `-mgeneral-regs-only` on arm64, `-D_KERNEL -DKLD_MODULE`,
  `-I./kshim`, `-I/usr/include`).
- Generated headers (`vnode_if.h`, `*_if.h`) are not in `/usr/include`: add
  `-idirafter <sdk>/obj`. CI finds them through `KERNBUILDDIR`; list them in
  the module's `SRCS` so standalone builds work.
- Symbols the running kernel exports but the older SDK headers lack: put the
  prototypes from the kernel patch in a test-only header and pass
  `-include sys/param.h -include ./decl.h`. Never ship that. Check with
  `nm <mod>.ko | grep " U "` that they resolve to the kernel's.
- On a 512 MB board without swap, clang gets `Killed` (OOM). Load the previous
  Zram kext first for swap (a tiny `kldload()` wrapper bypasses kextd), build,
  reboot.
- Install: keep the old `Info.plist` (old ABI), put the new binary in
  `Contents/MacOS/<exe>` with `install -o root -g wheel -m 555`. Bundle
  directories must be 755 root:wheel or kextd refuses with "authentication
  problems". Keep the previous bundle in `/var/tmp`.
- `fsync` every installed file before rebooting (plain `sync` did not survive a
  reboot hang), then reboot to test the real kextd path; check dmesg and the
  driver's sysctls. `/var/log/system.log` is root-only.
- Right after boot ssh can time out in banner exchange while the desktop
  starts: retry after a minute. A USB Ethernet adapter may be gone while WLAN
  still answers.
