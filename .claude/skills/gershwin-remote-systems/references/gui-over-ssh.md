# Run and drive GUI apps over ssh

## Session environment

An app launched over ssh lacks the graphical session's environment: fonts fall
back, privileged helpers fail, and on NextBSD apps can die at launch with
"Glyph generation with no font" (window never appears). `GNUstep.sh` does not
set `FONTCONFIG_*`. Wrapper (`session-run <cmd>`):

```sh
#!/bin/sh
. /System/Library/Makefiles/GNUstep.sh
export DISPLAY=:0 LANG=en_US.UTF-8
export FONTCONFIG_PATH=/System/Library/Preferences
export FONTCONFIG_FILE=$FONTCONFIG_PATH/fonts.conf
export SUDO_ASKPASS=/System/Library/Tools/SudoAskPass
exec "$@"
```

The values come from `/System/Library/Scripts/Gershwin.sh`; do not source that
file in an ssh shell (it starts daemons and hangs). To copy a running app's full
environment on FreeBSD/NextBSD use `sudo procstat -e <pid>`. `ps` cannot show
another process's environment there; procfs (`mkdir /proc; mount -t procfs proc
/proc`, unmount and rmdir afterwards) gives cmdline, status and map but no
environ.

## Elevated apps

`sudo -E env CONSOLE_ELEVATED=1 ...` (as Console relaunches itself), keeping
the user's `HOME`. `pgrep -f` also matches the sudo parent: pick the app's own
pid (`pgrep -f '^/System/.../App'`).

## DriveUI

- `drive_ui` is in `/System/Library/Tools`. The bundle may not be registered:
  `defaults write NSGlobalDomain GSAppKitUserBundles '("/System/Library/Bundles/DriveUI.bundle")'`
  then restart the app (it opens `/tmp/driveui.<pid>.sock`). On a Live system
  this lasts only for the current boot.
- A root process has no such default: pass
  `-GSAppKitUserBundles "(/System/Library/Bundles/DriveUI.bundle)"` and use
  `sudo drive_ui --pid <pid>`.
- Export `DISPLAY=:0` for `drive_ui` itself, or clicks fail with "widget has no
  usable screen_frame".
- "another window (pid N) covers the widget": `drive_ui --pid <pid> activate`
  first.
- A field that never becomes editable may be overlapped by a sibling view:
  compare frames with `find_widgets`.
- A table row's first click often only activates the window: click twice before
  reading detail views.
- SystemPreferences is single-instance per user: a second launch forwards its
  pane argument to the running one and exits. It has DriveUI only if it was
  started with the bundle; otherwise use `xdotool` plus `drive_ui capture`.

## Screen capture

`drive_ui capture /tmp/x.png` (works without the DriveUI bundle) or
`import -window root /tmp/screen.png`, then `scp` it back. Prefer DriveUI
geometry for assertions. NextBSD images have `xdotool` (`/usr/local/bin`) but
may lack `xwininfo`, `xdpyinfo`, `xprop`.
