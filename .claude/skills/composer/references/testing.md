# Testing Composer

## Unit and other tests

- `sh Tests/run-unit-tests.sh` runs the wording lints and every ObjectTesting tool
  of `Tests/GNUmakefile`. The tools exit 0 even after failed checks, so the
  summary lines decide. New tools go into `TEST_TOOL_NAME`; tools stay MRC, model
  files get `-fobjc-arc` via `_FILE_FLAGS`. `t_MainMenu` needs the built app and
  a display.
- `sh Tests/check-icons.sh` after `gmake`.
- `Tests/engine-smoke`, `undo-audit`, `menus`, `cursors`, `control-surface`,
  `midi-io`: private Xvfb and null audio device.
- `OUT=<dir> sh Tests/launch-time/run-launch-time.sh` after changes to the launch
  path, main menu or document opening.
- Engine tests render offline and inject input with
  `-[CPAudioRecorder injectLeft:right:frames:]`.
- Test binaries that scan plug-ins must set `CP_SCAN_CACHE`, else they share
  `~/.cache/Composer/vst3-scan.plist`.

## GUI tests

Prefer an isolated `uitestN` session (gershwin-ui-testing skill). A private Xvfb
under your own account also works for Composer alone, if all of these hold:

- `env -u DBUS_SESSION_BUS_ADDRESS` (the theme otherwise reaches the Menu.app of
  the real desktop; a test copy can register next to the real one).
- `GNUSTEP_CONFIG_FILE` pointing to a file with one line
  `GNUSTEP_USER_DEFAULTS_DIR=<scratch dir>`.
- Arguments `-GSTheme Eau -CPAudioDevice null -CPAudioInputDevice null`.
- One test app at a time; kill by exact pid (never `pkill -f` with text that is
  in your own command line); verify with `ps` that nothing is left.

A bare Xvfb has no window manager and no Menu: no menu bar, context menus and
sheets often missing from screenshots, new panels paint black until redrawn,
tooltips never appear. Render dialogs to PDF or drive the model code instead, and
say what was not seen. Menus such as the Track menu are unreachable headless, so
tests on pure Model code carry that logic. Screenshot with `import -window root` or xwd.

## Network MIDI rig

Publish a fake service with
`avahi-publish -s "Test FMRack" _apple-midi._udp 5010` and run a small AppleMIDI
responder on UDP 5010/5011 (accept IN on both ports, answer clock sync CK, log
MIDI payloads). Check discovery ("MIDI Out: Test FMRack" in "Also play on"),
connect, note on/off, all-notes-off on stop, withdraw/re-announce and BY at quit.

Never send to real devices on the network without being told. FMRack on Android
announces itself as "FMRack on <model>" (control 5004, data 5005, no TXT); DNS-SD
may append " (2)" after re-registration, so merge by base name plus address.
