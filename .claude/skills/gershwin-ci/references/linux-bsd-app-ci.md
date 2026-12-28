# CI for a GNUstep app on Linux and the BSDs (with VST3)

Worked example: the Composer repository (`.github/workflows/build.yml`,
`.github/ci/stack-key.sh`, `.github/ci/build-in-vm.sh`,
`Tests/check-build-warnings.sh`, `Engine/CPVst3BsdPlatform.h`,
`Engine/engine-libs.mk`).

## Stack

- Clone gershwin-developer, run `checkout.sh` (skip unneeded repos with
  `SKIP_REPOS`) and `make corelibs`.
- corelibs also installs `gershwin-components/plistupdate`: fetch only that
  directory (`git clone --depth 1 --filter=blob:none --sparse`, then
  `git sparse-checkout set plistupdate`) and symlink it (relative, so it holds
  inside VMs) into `Library/Sources/gershwin-components`.
- Use `BRANCH=dev` for the whole stack when the app is developed against it: the
  newest compilers (Arch clang) can fail on default-branch libdispatch.
- Submodules must be checked out on the runner before copying into a BSD VM.

## VST3 SDK

- MIT licensed, not vendored: shallow clone of `base`, `pluginterfaces`,
  `public.sdk` at a pinned tag.
- `pluginterfaces/base/fplatform.h` knows only Linux, Windows and macOS. Do not
  edit the SDK: force-include (`-include`) a shim on the BSDs that reads
  `fplatform.h` once with `__linux__` defined and undefines it after, so no system
  header sees it. Define `__BYTE_ORDER`/`__LITTLE_ENDIAN` around it where the BSD
  `<endian.h>` lacks them.

## BSD specifics

- VM scripts often run with `set -eu`: sourcing `GNUstep.sh` fails on the unset
  `ZSH_VERSION`; wrap it in `set +u` or do not use `-u`.
- Install ImageMagick in the VM if icons are rendered at build time.
- OpenBSD: no OSS (use sndio), no libdl (`-ldl` on Linux only), X11 under
  `/usr/X11R6`. Test runners may need `timeout(1)`. A raw MIDI backend must match
  the signatures of the ALSA one.
- A workspace copied into a VM is owned by another user: add
  `git config --global --add safe.directory <dir>`.
- Tools needing a display: `xvfb-run` on Linux, skip on BSD VMs without X.

## Warning gate

Fail only on `: warning:` lines from your own sources (relative paths or paths
inside the checkout); SDK and system header noise must not fail. Use
`set -o pipefail` when piping make through `tee`.

## Caching

- Built `/System`: exact key over the gershwin-developer commit and local diff,
  commit and diff of every checked-out repo, the workflow file hash and the
  installed package list. No `restore-keys` fallback: a miss means a full correct
  build, never a stale mix.
- BSD VMs: check out on the runner, carry the built stack in and out as a tarball
  that records the package state; unpack only if unchanged.
- VST3 SDK: key by tag. ccache: per branch with fallback (content addressed, so
  safe); symlink `clang`/`clang++` to ccache so no trace lands in the GNUstep
  configuration.
- Warm runs are about twice as fast; cold runs are slower than uncached.

Monitor with `gh run list`, `gh run view <id> --json jobs`,
`gh run view <id> --log-failed`.
