# aarch64 FreeBSD/NextBSD builds on amd64 runners

## Why not an arm64 runner

- `ubuntu-24.04-arm` has no `/dev/kvm` (`HYP mode not available`), so an aarch64
  FreeBSD guest runs under TCG.
- macOS arm64 runners are VMs: `qemu -accel hvf` fails with `HV_UNSUPPORTED`, and
  every other macOS hypervisor uses the same framework (nested virtualization
  needs newer host hardware). Do not try them.
- Recheck if GitHub changes its runners.

Relative times of one C build (FreeBSD, 4 vCPU): amd64 native 1x; aarch64 chroot
under qemu-user about 20x; the same with a native amd64 compiler about 4x;
aarch64 VM under TCG about 40x. So use an amd64 VM with qemu-user plus a native
cross compiler (the poudriere native-xtools idea).

## Recipe (amd64 vmactions/freebsd-vm, no `arch:`)

1. `pkg install -y qemu-user-static patchelf; service qemu_user_static onestart`
   (registers imgact_binmisc; check
   `binmiscctl list | grep qemu-aarch64-static`).
2. Copy `/usr/local/bin/qemu-aarch64-static` into the chroot at the same path
   (binmisc resolves the interpreter inside the chroot). Remove it before
   packaging an image.
3. `chroot <root> uname -m` must print `arm64`.
4. Native compiler in the chroot:
   - `mount -t nullfs -o ro / <root>/nxb` (amd64 rtld and libs).
   - Copy `realpath /usr/bin/clang` and `ld.lld` to `<root>/nxbt/usr/bin/`;
     `patchelf --set-interpreter /nxb/libexec/ld-elf.so.1 --force-rpath
     --set-rpath /nxb/lib:/nxb/usr/lib`. `--force-rpath` (DT_RPATH) matters:
     RUNPATH is not transitive, and rtld would load the aarch64 libc for libc++'s
     dependencies.
   - `ln -s ld.lld <root>/nxbt/usr/bin/ld`;
     `ln -s /nxb/usr/lib/clang <root>/nxbt/usr/lib/clang` (clang finds its
     resource dir and `ld` relative to its real path).
   - Replace `/usr/bin/{cc,clang,c++,clang++}` with a STATIC amd64 C wrapper that
     execs `/nxbt/usr/bin/clang` with argv[0] `clang`/`clang++` (argv[0] sets the
     mode) and `--target=aarch64-unknown-freebsd<version>`. A shell wrapper would
     run an emulated /bin/sh on every call. `mv` the originals aside (they are
     hard links; mv them back after the build).
   - Smoke test a C and a C++ hello; `file` must say `ARM aarch64`.
5. Host `pkg-static`/`pkg -r` cross-installs aarch64 packages without running
   them.

Existing implementations to look for (verify branch and path):
`targets/nextbsd/xtools.sh` with `xcc.c` in gershwin-desktop, and a WebKit
framework CI's `ci/freebsd-arm64-xtools.sh` (`setup <pkgs>`, `put <dir>
<chroot path>`, `run`) with `ci/xcc.c` (`-DXCC_TRIPLE=...`).

## Pitfalls

- "Failed to download image" (BlobNotFound) means an outage of the VM image
  release storage (anyvm-org/freebsd-builder), seen without a warm actions cache.
  Check with `curl -sL -r 0-1048575 <asset url>`; rerun later.
- ccache in the chroot is emulated; skip it for cold builds.
- configure, make, cmake, pkg, git, ar and strip stay emulated; swap in native
  llvm-ar/llvm-strip the same way if they show in profiles.
- The base.txz checksum is in the release's `MANIFEST`, not `CHECKSUM.SHA256`.
- `freebsd-version -ku` fails in a chroot; use `-u`.
- WebKit's web process does not load pages under qemu-user: disable rendering
  there and cover it on native arm64 (Debian arm64 runner, a Raspberry Pi) and
  FreeBSD amd64.
- A background process (Xvfb) keeps a vmactions session open forever: kill it
  with a trap when the script ends.
