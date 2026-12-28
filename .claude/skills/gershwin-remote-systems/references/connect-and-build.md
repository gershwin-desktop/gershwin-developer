# Connect, copy, build

## ssh

Live images regenerate host keys, so do not record them:

```sh
O="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR"
ssh $O <user>@<host> 'uname -a; ls /System/Library/Tools' </dev/null
scp $O <file> <user>@<host>:/tmp/
```

Use these options only for throwaway test machines. For password logins use
`sshpass -e` with `SSHPASS` in the environment, never a password in a script.
Use `sudo -A` (askpass) or `echo "$PW" | sudo -S -p "" <cmd>`.

Old systems (for example macOS with OpenSSH 5.x) need
`-o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa`. Their VNC
password (port 5900) is separate from the ssh password. BSD-specific commands
do not apply there.

## Build on the target

Over ssh `GNUSTEP_MAKEFILES` is unset ("/common.make not found") and PATH lacks
GNUstep tools. Source the makefiles:

```sh
ssh $O <user>@<host> '. /System/Library/Makefiles/GNUstep.sh && cd <dir> && gmake -j2 && sudo -A gmake install' </dev/null
```

- On BSD use `gmake` and `clang` (`cc` may be absent; plain `make` is BSD
  make).
- `obj/` directories from earlier `sudo` builds are root-owned: build a fresh
  copy under `$HOME` (for example `cp -Rp /Developer/Library/Sources/libs-base
  $HOME/x`, already configured).
- A `/` tmpfs overlay or a wrong clock makes timestamps lie: `rm -rf build` or
  `touch` sources when gmake thinks an edited file is current.
- Stale `*.o` shipped from a Linux checkout break the link (`incompatible with
  crt1.o`): `find . -name '*.o' -delete` or exclude `obj`.
- Read build and test results separately (`build rc=`, `test rc=`): a failed
  `gmake all && gmake test` leaves the previous test log in place.

## Copy a tree without rsync

```sh
cd /Developer/Library/Sources/gershwin-components
tar cf - --exclude=obj --exclude='*.gsmenuextra' --exclude='*.prefPane' --exclude='*.app' \
    GNUmakefile Libraries/<Backend> <Pane> Menu Tests <other dirs> |
  ssh $O <user>@<host> 'mkdir -p Developer/x && cd Developer/x && tar xf -'
```

No `</dev/null` on that ssh, or the remote tar gets nothing. Keep helper scripts
(sync, env wrapper) in the repo or scratch area, not `/tmp`.

## Build dependencies between directories

- `Menu` includes headers from `MediaRemote Processes Sound Network Energy
  Keyboard` (else for example "GSMediaControl.h not found"): copy them too.
  Check the GNUmakefile include paths for other components.
- A shared `Libraries/<Backend>` must be built and installed before its pane or
  menu extra.
- Rewrite trees: `gershwin-components/rewrite/Menu` also needs `Menu`,
  `Processes`, `Energy`, `MediaRemote`, `Libraries/BacklightBackend`,
  `Libraries/StatusBar`; `gershwin-workspace/rewrite` needs the
  `Tests/Contract/WTP*.h` headers from that repo.
- NextBSD has a real CoreFoundation: code assuming none needs bridging macros.

## After installing a Menu extra

Restart Menu, confirm it loaded with `procstat -v <pid> | grep gsmenuextra`; a
new extra may also need its identifier in `GSMenuExtraEnabled`.

## Plain C projects

Same pattern with `gmake CC=clang all` and `gmake CC=clang test`. Redirect
`</dev/null` for every program under test too (a program reading stdin waits
forever). Base BSD systems may lack `/proc`, python3, xxd and sqlite3: pick
test input files that exist (`/etc/passwd`, `/etc/fstab`). Running a file you
are about to overwrite gives "Text file busy": `pkill -f` it first.
