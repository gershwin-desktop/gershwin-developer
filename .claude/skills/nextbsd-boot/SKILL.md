---
name: nextbsd-boot
description: Use when NextBSD boot has black frames, color jumps, a still spinner or no-signal gaps between splash and desktop, when boot time must be measured or reduced, when a Raspberry Pi shows no signal, black screen, 4K failure or a reboot loop after an update, or when recording a boot or display handover over HDMI with a capture dongle and serial console.
---

# NextBSD boot and display

## Core rules

- Measure before theorizing: record HDMI and line frames up with logs by wall
  clock. Timing alone cannot prove which step drops the signal; trace it in
  the driver.
- One change per boot, then re-measure. Do not compare a run with drm debug
  against one without.
- A capture dongle has its own EDID (prefers 720p): monitor-dependent faults
  may only reproduce on a real monitor. Watch both.
- `sync` does not wait. Before rebooting after installing files run
  `fsync <file> <dir>` on them, then `sync`: a hang otherwise leaves 0-byte
  files.
- Ask before rebooting a shared machine or downloading images.

## Workflow

1. Record the boot ([references/hdmi-capture.md](references/hdmi-capture.md)).
2. Classify frames: black, no signal (bars), content.
3. Find the phase and its painter
   ([references/boot-handover.md](references/boot-handover.md)).
4. Instrument that phase (framebuffer sampler, msgbuf stamps, drm debug,
   in-driver trace).
5. Fix, install, record again; check on a real monitor.

## Task -> reference

| Task | File |
|---|---|
| Who paints each phase, gray values, black at X start, scfb (Pi Zero 2 W) | [references/boot-handover.md](references/boot-handover.md) |
| Raspberry Pi 4/5 vc4 KMS takeover, register trace, power-off cube | [references/pi-kms-handover.md](references/pi-kms-handover.md) |
| x86 Intel i915 takeover, fastset | [references/i915-handover.md](references/i915-handover.md) |
| Boot time: msgbuf stamps, gap finder, known savings, USB root | [references/boot-time.md](references/boot-time.md) |
| Pi black screen, unreachable, 4K, boot recorder, card repair, boot kernel | [references/pi-display-faults.md](references/pi-display-faults.md) |
| HDMI recording, frame classifier, serial log | [references/hdmi-capture.md](references/hdmi-capture.md) |

Scripts:

- [scripts/classify_frames.py](scripts/classify_frames.py) `<video>`: runs of
  black / bars / flat / content frames and timestamp gaps.
- [scripts/serlog.py](scripts/serlog.py) `<tty> <out> <seconds>`: 115200 baud
  serial log with host epoch times.
- [scripts/fb-sampler.c](scripts/fb-sampler.c): watches `/dev/fb0` pixels and
  the console state on the target.

Related skills: **nextbsd** (OS basics), **nextbsd-kext-development** (building
and installing kexts and kernels), **gershwin-remote-systems**,
**gershwin-compositor** (X-side frame capture on a running desktop).
