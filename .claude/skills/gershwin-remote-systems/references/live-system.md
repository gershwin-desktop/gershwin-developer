# Live ISO and installed NextBSD boxes

## Live system

- Booted from a Gershwin Live image (NextBSD). `/` is a unionfs over a
  read-only memory disk with a tmpfs overlay: nothing survives a reboot.
- Full sources are in `/Developer/Library/Sources/`; installs go through
  `sudo gmake install` (`/System` is otherwise read-only).
- `/etc` is effectively read-only and configuration happens through launchd:
  persisting settings there is pointless.
- `sudo` needs a password (no NOPASSWD entry); see the project documentation.
- Leftovers in `/tmp` stay until reboot.

```sh
echo "$PW" | sudo -S -p "" sh -c \
  ". /System/Library/Makefiles/GNUstep.sh && cd /Developer/Library/Sources/<repo> && gmake && gmake install"
```

## Installed to disk

The same machine may have been installed (root on a disk partition): check
`mount | head -3` and `df /` before assuming nothing persists.

- Software Update reads prerequisite lists (`Library/OSSupport/<os>.txt`) and
  scripts from `/Developer`. A second gershwin-developer clone under
  `Library/Sources/` is stale and makes updates and lists diverge (builds fail):
  move it aside, do not delete it.
- git as a user other than the owner of `/Developer` fails with "detected
  dubious ownership", and so do Software Update's git calls: run as the owner or
  `git config --global --add safe.directory <path>`.
- Packages come from the NextBSD pkg repository only (`pkg update`/`upgrade`
  there, not FreeBSD's); pkg may print `Setting ABI requires setting
  OSVERSION`.
