# Claude desktop app over SSH to NextBSD

Applies to NextBSD and other BSD SSH hosts. The last known combination was
NextBSD 27.0 arm64; re-check against current versions.

## WARNING: can crash the host

On NextBSD 27.0 arm64 the setup below connects, but 1-2 minutes after the app
starts the CLI and its `server` under the Linux compatibility layer the host
reboots uncleanly, and the app's reconnect after each boot makes a reboot
loop. Last log lines: Linux-layer "unsupported madvise behav",
"membarrier/preadv2/pidfd_open not implemented", unsupported prctl; no dump;
`com.apple.launchd[1]: Exited with code: 139`. A user process must not panic
the kernel, so this is a Linux-layer bug.

Mitigation: rename `.zshenv` to `.zshenv.off` on the host (the probe sees
NextBSD again) and kill leftover `$HOME/.claude/remote/srv/*/server`
processes. Do not re-enable until the kernel bug is fixed; capture a dump or
serial console trace to report it.

## Symptom and cause

- App: "Remote platform unsupported" (`remote_platform_unrecognized`), sign-in
  itself works. App log `logs/ssh.log` under its config directory:
  `[BinaryDeployment] unsupported platform tokens: nextbsd arm64`.
- The probe runs `uname -sm` and accepts only `linux*`/`darwin*` (or
  mingw/msys/cygwin) with x86_64/amd64/aarch64/arm64.
- Before probing, the app sets `PATH='/usr/bin:/bin':$PATH`, so a `uname`
  wrapper earlier in PATH is not used (`pathPin=system`). The probe code is in
  the app's `app.asar` (search `unsupported platform tokens`).

## Diagnose

```sh
ssh -o BatchMode=yes -o ConnectTimeout=10 <host> 'uname -sm; sysctl compat.linux.osname; ls /compat/linux'
```

- BatchMode failing with publickey denied means the app signed in
  interactively: have the account owner run `ssh-copy-id`.
- `compat.linux.osname: Linux` = the Linux layer is in the kernel.
- `/compat/linux` already holds mounts (dev, proc, sys, `tmp` = nullfs of
  `/private/tmp`, Local, Network). Without `bin`/`lib` no Linux binary runs.

## Fix (ask before downloading or changing the host)

If the host's WLAN is slow, download over Ethernet
(`curl --interface <if>`) and connect by the Ethernet address with
`-o HostKeyAlias=<host>` to keep host key checking.

1. Extract an Alpine minirootfs (musl) into `/compat/linux`, skipping the mount
   points (extracting `./tmp` would chmod the real /private/tmp). The version
   is in `latest-stable/releases/aarch64/latest-releases.yaml`; verify sha256.

   ```sh
   curl -fsS -o rootfs.tgz https://dl-cdn.alpinelinux.org/alpine/latest-stable/releases/aarch64/alpine-minirootfs-X.Y.Z-aarch64.tar.gz
   cd /compat/linux && sudo -A tar -xzpf <path>/rootfs.tgz --exclude ./dev --exclude ./proc --exclude ./sys --exclude ./tmp
   /compat/linux/bin/busybox uname -sm   # -> Linux aarch64
   ```

2. Optional check that the CLI runs under the layer: the `linux-arm64-musl`
   build (`https://storage.googleapis.com/claude-code-dist-86c565f3-f756-42ad-8dfa-d59b1c096819/claude-code-releases/{latest,<ver>/manifest.json,<ver>/linux-arm64-musl/claude}`)
   runs `--version` without extra Alpine packages.

3. In `.zshenv` of the remote account (a function outranks PATH, so the pinned
   PATH does not matter):

   ```zsh
   if [[ ! -o interactive ]]; then
     uname() { /compat/linux/bin/busybox uname "$@"; }
   fi
   ```

   Verify: `ssh <host> 'PATH=/usr/bin:/bin:$PATH; uname -sm'` prints
   `Linux aarch64`; `zsh -i -c 'uname -sm'` still says `NextBSD arm64`.

The app then logs `platform=linux-arm64, shell=posix`, uploads its
`claude-ssh` and installs the musl CLI under `$HOME/.claude/remote/ccd-cli/`.

## Pitfalls

- A login shell other than zsh needs the equivalent in its non-interactive
  startup file; `sh -c` bypasses it.
- Every non-interactive ssh command now sees Linux from `uname`.
- Undo: remove `.zshenv` (the rootfs is harmless).
- An "SFTP subsystem exited" warning after the platform error is a side effect.
