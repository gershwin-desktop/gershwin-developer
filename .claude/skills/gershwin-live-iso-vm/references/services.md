# Replacing system services

## Restarting the desktop without rebooting (SysV init image)

Stop init from respawning LoginWindow first; restarting it by hand while init
respawns it leaves two half-started sessions.

```sh
sed -i 's/^lw:5:respawn:/lw:5:off:/' /etc/inittab; telinit q
pkill -x LoginWindow; pkill -x Xorg
# stop services, swap, start services
sed -i 's/^lw:5:off:/lw:5:respawn:/' /etc/inittab; telinit q
```

elogind restarted at run time may abort on stale state naming exited sessions
(`Assertion 's->leader.pid > 0' failed`): clear `/run/systemd/sessions/*` and
`/run/systemd/users/*` first. A real boot has no such problem.

## Example: replacing the system bus with minibus

1. Build minibus in the guest, install to `/System/Library/Tools/minibus`.
2. Keep `/etc/init.d/dbus` as `dbus.dbus-daemon.orig`; replace the body (same
   LSB header) with
   `minibus --system --fork --pid-file=/run/dbus/pid --syslog`.
3. Add `/etc/init.d/nm-dispatcher` (Required-Start: dbus network-manager)
   running `/usr/libexec/nm-dispatcher --persist`, because nothing activates it
   any more; `update-rc.d nm-dispatcher defaults`.
4. Snapshot `persist.img`, reboot.
5. Check: `pgrep -x minibus`; `busctl --system list` (avahi, login1,
   NetworkManager, nm_dispatcher, the bus); Workspace, Menu, WindowManager
   running; `nmcli -t general status` as the guest user;
   `loginctl list-sessions` after a new ssh login.

Compare with the same checks on the unmodified ISO.
