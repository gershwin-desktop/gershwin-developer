# User-settable preferences

Example: Dock magnification in gershwin-workspace (`Workspace/Desktop/Dock/`,
domain `org.gnustep.Workspace`).

## Setting "does nothing" or reverts

- Cause: apps save state on quit (Workspace calls `-updateDefaults` on every
  component while terminating), overwriting what `defaults write` put there.
  `defaults write ...; kill <pid>` then restores the old value.
- Fix: split keys by owner. Set by the app or its panel (window frames, dock
  contents, view styles): save in `-updateDefaults`. Set only by the user (no
  UI): read, never write.
- Renamed key: `removeObjectForKey:` the old one in `-updateDefaults`, or a
  dead entry looks live.

## Apply without restart

Needing a restart is a bug (it leads straight into the write-back above).
Observe `NSUserDefaultsDidChangeNotification` (object nil). NSUserDefaults
re-reads files on its housekeeping timer and posts it when persistent domains
really changed, so a terminal `defaults write` arrives within seconds. In the
handler re-read every owned key and push it through the normal setter, which
returns early if unchanged (the notification also fires for own writes).

## Value syntax

This `defaults` takes a plist value, not `-float`/`-bool`/`-int` flags.

```sh
defaults write org.gnustep.Workspace docklargesize 128         # right
defaults write org.gnustep.Workspace docklargesize -float 128  # stores "-float"
```

The flag is stored as a string, `floatValue` = 0, `boolValue` = NO, and the
feature silently turns off. Check the file (`defaults read <domain>`), not the
command typed. Old-style plist text also turns numbers into strings and can
make an app discard data.

Clamp ranges in the app; treat a useless value (magnified size <= resting
size) as feature off.

## Naming

Reuse the name another desktop uses, prefixed when the domain belongs to the
whole app (`magnification`, `tilesize`, `largesize`; the Dock uses
`dockmagnification`, `docklargesize`). Document key, type, default and clamping in the component's
README.

## Test the whole cycle

In an isolated session (skill gershwin-ui-testing). `$U` = test user,
`$TEST_HOME` = that user's home:

```sh
AS="sudo -u $U env HOME=$TEST_HOME GNUSTEP_USER_ROOT=$TEST_HOME/.GNUstep"
$AS sh -c '. GNUstep.sh; defaults write org.gnustep.Workspace docklargesize 128'
# start app, assert effect by drive_ui geometry, not a screenshot
kill -TERM <pid>; sleep 5
$AS sh -c '. GNUstep.sh; defaults read org.gnustep.Workspace' | grep largesize
```

Assert: value has an effect; survives a normal quit; applies while running.
Also try a value below and one far above the useful range.

## Settings applied outside the app

Pref pane settings pushed to X or the kernel (keyboard, mouse, energy, color)
are lost at next login unless `gershwin-apply-settings` re-applies them from
`Gershwin.sh` (skill gershwin-desktop-integration).
