# Hardware keys (volume, mute, mic mute, brightness, radios, power)

Tags: [portable] X level, every OS; [Linux]; [FreeBSD]; [OpenBSD/NetBSD]. BSD code paths were written from man pages; verify on a BSD before relying on them. The X keysym path works everywhere; OS-specific code belongs in the backends that perform the action, not in how the key is received.

## Where handled [portable]

- `Menu/MediaKeyController.m` grabs keysyms via `-[X11ShortcutManager registerXF86Key:target:action:]`: `XF86AudioRaiseVolume`, `LowerVolume`, `Mute`, `MicMute`, media transport keys, `XF86MonBrightnessUp/Down`, and `XF86WLAN`/`XF86RFKill` for the BSDs. The power key `XF86PowerOff` is registered in `MenuController.m` (press logic in `MenuPowerKey`).
- Actions run on a serial `NSOperationQueue` (never GCD), because the sound backend runs mixer tools and must not freeze the bar.
- Menu does the work itself, so keys work with the Sound or Brightness item disabled; items only refresh from `MediaKeySoundVolumeChangedNotification` / `MediaKeyBrightnessChangedNotification`.
- One factory per subsystem: `SoundBackendCreateDefault()` (`Sound/SoundBackendFactory.m`), `BacklightBackendCreateDefault()` (`Menu/BacklightBackend.m`). Both return retained objects (`NS_RETURNS_RETAINED`) because some callers are built without ARC.

## Step 1: what does the key send, what changes

Ask the person at the machine to press each key once, about 3 seconds apart; quick pairs make "nothing changed" and "changed twice" indistinguishable.

### [Linux]

[scripts/keymon.py](../scripts/keymon.py) logs, as they happen: `EVDEV <device> <code> <name>` (special keys only; ordinary typing is never logged - keep it that way, passwords may be typed while it runs), `X RawKeyPress` (from `xinput test-xi2 --root`, special keycodes only) and `STATE` (backlight, output volume/mute, capture switch, rfkill soft blocks).

```sh
DISPLAY=<display> python3 scripts/keymon.py 600 > "$HOME/keymon.log" 2>&1 &
```

Needs group `input`; finds the devices in `/proc/bus/input/devices`. Stop it by PID, not `pkill -f keymon` (matches your own shell).

| EVDEV | X | STATE | Meaning |
|---|---|---|---|
| no | no | - | firmware/EC handles it, or another key code: check the script's `KEYS` |
| yes | no | - | X keymap lacks the keycode (`xmodmap -pke`) |
| yes | yes | unchanged | Menu did not grab it, or the action failed: step 2 |
| yes | yes | changes twice | two handlers (e.g. an evdev reader plus X) |

### [portable] X only

`xev -root` does not show grabbed keys. Use `xinput test-xi2 --root` (raw events arrive even when grabbed) and `xmodmap -pke | grep XF86`.

### [FreeBSD]

evdev only with `options EVDEV_SUPPORT` / `kern.evdev.rcpt_mask`; keymon.py is not ported. Use `xinput test-xi2 --root`; read state with `mixer`, `backlight`, `ifconfig wlan0`.

### [OpenBSD/NetBSD]

No evdev. `xinput test-xi2 --root`; state with `sndioctl` (OpenBSD), `wsconsctl display.brightness`, `ifconfig`.

## Step 2: test the action path [portable]

Synthetic presses use the same grab: `DISPLAY=<display> xdotool key XF86AudioLowerVolume`, then read the state. Restore every value. On a desktop in use only for reversible settings and with consent; never the radio key over SSH. The first press after Menu starts may lag while the sound backend enumerates devices.

## Backends

| Subsystem | [Linux] | [FreeBSD] | [OpenBSD/NetBSD] |
|---|---|---|---|
| Volume, mute | `ALSABackend` (amixer) (NextBSD uses `NextBSDBackend` through SettingsHelper) | `OSSBackend` (`/dev/mixer`) | OpenBSD: no sndio backend (verify); NetBSD: OSS emulation |
| Mic mute | `ALSABackend setInputMuted:` (capture switch) | `OSSBackend` (mic level 0) | OpenBSD: none (verify) |
| Backlight | `SysfsBacklightBackend` (`/sys/class/backlight`, group `video`) | `FreeBSDBacklightBackend` (backlight(9), `/dev/backlight/backlight0`, may need a devfs.rules entry) | `WsconsBacklightBackend` (`WSDISPLAYIO_PARAM_BRIGHTNESS`, `/dev/ttyC0` or `/dev/ttyE0`, may need permissions) |
| Radios | kernel rfkill handler toggles; Menu must not also toggle | `BSDBackend setWLANEnabled:` (privileged helper) | same |

A factory returns nil when the device is missing or not writable; the key then does nothing and the backend logs why.

## Known failure patterns (check these first)

1. Keys work at login, stop after an app switch: `-unregisterNonDirectShortcuts` drops menu grabs on every switch. XF86 grabs carry the `xf86_` prefix and are kept (`-isPersistentGrab:`); any new desktop-wide grab must be marked persistent (`direct_` or `xf86_`). Menu's `added_` grabs are released by Menu itself.
2. Mic mute fails with ALSA: `amixer sset Capture mute` is an invalid command; capture switches take `nocap` / `cap`. [Linux]
3. Mic mute key unseen by an evdev reader: some laptops send `KEY_F20` (190) from an extra-buttons device, not `KEY_MICMUTE` (248). X maps it to `XF86AudioMicMute`; use the keysym. [Linux]
4. Brightness steps twice: an evdev reader and the X path both react. Keep one path (X).
5. Crash on brightness change: a factory returned an autoreleased object that a non-ARC caller kept without retain. Return retained; release with `RELEASE`/`DESTROY`.
6. Volume up/down asymmetric: the mixer stores fewer levels than it reports; snap to the key's 1/16 grid before setting.
7. Radio key toggles twice or not at all: the kernel already handles `KEY_WLAN`/`KEY_RFKILL` when the device lists the `rfkill` handler in `/proc/bus/input/devices`. Check `rfkill list` right after the press. [Linux]

## Pitfalls while testing

- Overwriting a running Menu's files with `cp` crashes it; the install recipe renames new copies into place. After install, `kill <pid>`; the supervisor restarts it.
- Crash reports: `/tmp/Menu.app.crash.log` (start and end line containing "fatal signal").
- Symbolize an older build's address by building that commit in a temporary worktree, then `addr2line -f -e Menu.app/Menu 0x...`.
- Reproduce Menu crashes away from the desktop: run the build-tree Menu as the test user on a private Xvfb under `dbus-run-session`. Never run a second Menu as the logged-in user; it competes for its DO and D-Bus names.
