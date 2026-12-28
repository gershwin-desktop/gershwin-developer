# Computer name, sshd, Bonjour, sudo, updates

## Computer name

- `scutil --set ComputerName <name>` (root) saves it in
  `SystemConfiguration/preferences.plist`; `hostnamed` sets the hostname and
  the Bonjour name at once and on every boot. `sethostname()` and
  `sysrc hostname=` are lost at reboot.
- `scutil --get ComputerName` (no root) prints the name, or
  `ComputerName: not set` on stderr with exit 1. That is a valid state; the
  kernel hostname is then in effect.
- To test renaming without breaking access, change only the letter case:
  `.local` names are case-insensitive.

## sshd

- launchd job `com.openssh.sshd`: `launchctl load|unload -w
  /System/Library/LaunchDaemons/com.openssh.sshd.plist` (`-w` persists in
  `/var/db/launchd.db/com.apple.launchd/overrides.plist`).
- `launchctl list <label>` answers only as root ("Could not find service" for
  users), so read state from the pid file:
  `pgrep -q -a -F /var/run/sshd.pid -x sshd`. `-a` matters: FreeBSD pgrep
  hides its own ancestors and over ssh sshd is one. Reload with
  `pkill -HUP -a -F /var/run/sshd.pid -x sshd`.
- Unloading sshd keeps existing sessions, but before testing "off" arm a way
  back: `sudo daemon -f sh -c "sleep 20; launchctl load -w <plist>"`.
- sshd advertises `_ssh._tcp` itself (`/usr/libexec/sshd-mdns-register`, a
  child of sshd): publishing SSH from an app duplicates it.

## Static Bonjour advertisements

One plist per service in
`/Local/Library/Preferences/mDNSResponder/Services/*.plist`: keys `Name` (at
most 62 chars), `Type`, `Port` (`<integer>`), optional `TXT` dict. The
directory is root-owned; mDNSResponder watches it with kqueue and skips dot
files, so write `.name.tmp` and rename. `Name` does not follow a computer
rename: rewrite the file. Check with `timeout 3 dns-sd -B _sftp-ssh._tcp`.

## sudo on passwordless accounts

Where the account has no password (PAM `nullok`; DS record in
`/Local/Library/DirectoryServices/Users.plist` has `noPassword` true and is
world-readable), `sudo -A` never starts SudoAskPass, not even after `sudo -K`.
No password dialog is expected there; do not build workarounds for it.

## Boot environments and updates

- ZFS installs (pool `NextBSD`, BEs under `NextBSD/ROOT`) put every update
  into a new boot environment. UFS installs (for example Raspberry Pi SD
  images) update in place and `bectl` fails with `libbe_init("") failed`, so
  test BE features there with fixture `bectl list -H` output.
- `/usr/libexec/nextbsd/bootenv-update check|begin|commit|abort` is the one
  engine behind Update.app and `pkg upgrade`. `check` exits 0 only when `/` is
  a ZFS BE. Its presence is the test for "NextBSD's updater is here".
- BE names NextBSD counts as its own and prunes:
  `^(default|(NextBSD-)?[0-9]+\.[0-9]+\.[0-9]+-[0-9]+(-[0-9]+)?)$`;
  `updating` is the clone of an update in progress. Names a person chose are
  never removed.
- Number kept: last `keep=N` line in
  `/Local/Library/Preferences/org.nextbsd.bootenv-update.conf` (root-owned,
  default 3, minimum 2). Write via a temp file and `sudo -A install`.
- pkg ends an upgrade into a new BE with
  `NextBSD <be> is installed. Restart to start it.`: the only signal that a
  restart is needed without a kernel change. `NEXTBSD_PKG_IN_PLACE=1` forces
  an in-place upgrade.
- `bectl list -H` flags: N running, R activated, T start once
  (`bectl activate -t`). While one BE has T, the R one is only the usual
  startup.
- Gershwin: `gershwin-components/BootEnvironments` (hidden unless root is ZFS
  and `/sbin/bectl` exists) and `SoftwareUpdate/Models/SWSystemPackages`
  (BOOTENV helper event, "Restart into the new version").
- On a Raspberry Pi, `pkg upgrade` may not replace the kernel the firmware
  boots: see the **nextbsd-boot** skill.
