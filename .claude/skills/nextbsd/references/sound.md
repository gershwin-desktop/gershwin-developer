# Sound: audiod, virtual_oss, SettingsHelper

## audiod

- `/dev/dsp` is audiod's system mixer (`org.nextbsd.audiod`, audiod(8), source
  nextbsd-userland `src/audiod/audiod.c`, log `/var/log/audiod.log`): a base
  `virtual_oss` plays to the chosen output and records from the chosen input,
  moving running programs when either changes.
- audiod also moves `hw.snd.default_unit` to the output on its own schedule:
  open `/dev/mixerN` by unit, never `/dev/mixer`.
- In use: `/var/run/audiod.plist` (Output, OutputDevice, Input, InputDevice).
  Chosen: `/Local/Library/Preferences/org.nextbsd.audio.plist` (root only).
- Devices are named by their `/dev/sndstat` description (" #2" for a second
  one of the same name); audiod's own mixer "dsp" is skipped. Bluetooth
  `dsp.btN` headsets are named after the device from scutil
  `State:/Bluetooth/Device/<id>/Audio` (Active, Role Source, Node, HandsFree)
  and `.../<id>` (Name).
- Unplugged choice: the built-in device (`/var/run/audiod.builtin`), or
  /dev/null if none. A newly connected headset is selected automatically
  (AutoSwitchAudio).
- Pi 5/500 HDMI audio: `pcm0`/`pcm1` are `vc4 HDMI 0/1`;
  `dev.pcm.N.connected` is 1 only for the port with a display. audiod may
  ignore it and play to unit 0 even when that port is empty (no sound until
  the Sound pane picks the other one). `snd_uaudio` covers USB audio; A2DP
  speakers go through bluetoothd.

## Choosing outputs: SettingsHelper

- Mach service `org.nextbsd.SettingsHelper` (SettingsHelper(8)), routines
  32035 SetSoundOutput / 32036 SetSoundInput, right
  `org.nextbsd.settings.sound` (console user, no password).
- For a MIG client of a few routines: copy the types and put `skip;` for every
  routine in between (ids are positions).
- Gershwin: `gershwin-components/Sound/NextBSDSettingsHelper.defs`, used by
  the helper tool `gershwin-sound-device` (Mach libraries bring the base
  libdispatch, so it is a separate process).

## Console session requirement

- SettingsHelper answers only root and the console session: the newest
  root-owned `/var/run/loginwindow/<uid>.session` (format in nextbsd-userland
  `src/SettingsHelper/sh_session.c`: boot <kern.boot_id hex>, user, uid, sid,
  `pid <pid> <start usec since boot>`).
- A process counts if it is in the leader's Unix session, descends from one
  that is, or is listed. It walks the caller's parents testing both.
  Otherwise every call returns 1 and `/var/log/SettingsHelper.log` says
  "refused (1)".
- LoginWindow writes the record (`LoginWindow/LWConsoleSession.m`). Apps
  started from the Dock or Workspace run under the user's own launchd
  (`/sbin/launchd`, uid = user, ppid 1), not under gershwin-session, so the
  record lists that launchd too and is rewritten when it changes.
- On "refused (1)" from an app: compare the record's `pid` lines with `ps`
  (launchd pid and start time).
- An ssh shell never counts (root always does): test a pane's call from a
  process started by a Dock click, not over ssh. Workspace's DO
  `application:openFile:` opens even an .app as a document, it does not launch
  it.

## Volume

- Kernel device: OSS mixer ioctls on `/dev/mixerN`.
- Userspace device or headset: its virtual_oss control device
  `/dev/<node>.ctl` (`<virtual_oss.h>`, VIRTUAL_OSS_GET/SET_DEV_INFO per
  device and channel, tx_amp/rx_amp are shifts of 6 dB, tx_mute).
- A headset's mixer can block (cuse) as long as the headset is away: call it
  in a child with a timeout.

## Test devices without hardware (root)

```sh
virtual_oss -B -S -C 2 -c 2 -r 48000 -b 16 -s 8ms -f /dev/null -d vtestA -t vtestA.ctl
```

It appears in sndstat "from userspace" and audiod picks it up within 2 s.
Prove where sound goes with VIRTUAL_OSS_GET_OUTPUT_PEAK on each device's ctl
while `dd if=/dev/urandom of=/dev/dsp` plays. Afterwards remove the devices and
any audio.plist the test created.
