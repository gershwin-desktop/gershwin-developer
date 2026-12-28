# Operating the VM

## Persistence disk

A small ext4 image labeled `persistence` holding `persistence.conf` with
`/ union`. Booted with `boot=live persistence`, live-boot puts the root's
writable layer on it. `mkfs.ext4 -d <dir>` fills it without mount or root. The
image is sparse (1 GB nominal). Kernel and initrd are extracted from the ISO
so the command line can carry `persistence`.

To boot the plain Live system instead, drop `-kernel -initrd -append -drive`
and add `-boot d`.

Snapshot and rollback (VM stopped, or after `sync`):

```sh
cp --sparse=always persist.img persist-good.img
cp --sparse=always persist-good.img persist.img
```

## Access

- ssh: forwarded port (`SSH_PORT`, default 2222); sudo takes the same password.
- VNC on localhost (`VNC_DISPLAY`, default 5).
- Monitor socket `monitor.sock`, serial log `serial.log`, pid `qemu.pid`.

## Everyday

```sh
# copy sources and build in the guest
tar czf src.tgz -C /path/to/project GNUmakefile src Tests
SSHPASS=$VM_PASS sshpass -e scp -P 2222 -o StrictHostKeyChecking=no \
  -o UserKnownHostsFile=/dev/null src.tgz "$VM_USER"@127.0.0.1:/tmp/
./vmssh.sh 'mkdir -p ~/p && cd ~/p && tar xzf /tmp/src.tgz && make'

# console screenshot through the monitor
echo "screendump $PWD/c.ppm" | socat - UNIX-CONNECT:monitor.sock && convert c.ppm c.png

# X display screenshot, then scp /tmp/x.png back
./vmroot.sh <<'END'
DISPLAY=:0 XAUTHORITY=/var/run/xauth import -window root /tmp/x.png
END

# clean reboot (keeps the persistence file system intact)
./vmroot.sh <<'END' &
reboot
END

echo system_reset | socat - UNIX-CONNECT:monitor.sock    # hard reset
echo quit | socat - UNIX-CONNECT:monitor.sock            # stop
```

`vmroot.sh` sets `LC_ALL=C` to silence missing-locale warnings.

## Inside the guest

- Home directories are in the `Users` directory of `/Local`, not in `/home`.
- Logs are in `/var/log`; no syslog daemon by default: use `dmesg` and the
  programs' own logs.
- The desktop starts from `/etc/inittab`
  (`lw:5:respawn:/System/Library/Scripts/LoginWindow.sh`).

## Autologin (no password typed into LoginWindow)

Feed this to `vmroot.sh`, with the guest user for `<user>`:

```sh
mkdir -p /Local/Library/Preferences
printf '{ autoLoginUser = <user>; }\n' > /Local/Library/Preferences/LoginWindow.plist
chown root:root /Local/Library/Preferences/LoginWindow.plist
chmod 0644 /Local/Library/Preferences/LoginWindow.plist
```

LoginWindow refuses the file unless root owned with mode 0644.

## FreeBSD and NextBSD images

They are not Debian live-boot systems, so the persistence disk does not apply:
boot from the ISO (`-cdrom "$ISO" -boot d`), test, reset. Build with `gmake`
and `CC=clang`; BSD `make` is a different tool.
