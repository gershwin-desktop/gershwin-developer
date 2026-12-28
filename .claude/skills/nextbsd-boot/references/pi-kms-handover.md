# Raspberry Pi vc4 KMS handover

On Pi 4 and 5 the console is vc4 KMS (VideoCore6KMS.kext, X modesetting without
glamor), not scfb. Fixes live in nextbsd-kernel-extensions-graphics and
nextbsd-xlibre; check which are merged and installed.

## Pi 4

- **Black at X start.** modesetting copies the console into its framebuffer
  only through glamor, and the vc4 fbdev was 16 bpp. Needs both a CPU copy in
  `drmmode_copy_fb` (nextbsd-xlibre #45) and a 32 bpp fbdev on vc5+ (graphics
  #144): the copy requires equal depth, bpp and size.
- **No signal when vc4 takes over** (first open of card0 by X). Fix: adopt the
  firmware's running mode (graphics #146). Traps:
  - NOTIFY_DISPLAY_DONE: the firmware returns -5 but tears HDMI down anyway.
  - COB re-init under the running HVS channel stalls it (no flips).
  - Firmware IRQ enables left in DISPCTRL cause an interrupt storm.
  - Resetting HDMI1 at display start knocks HDMI0 out of HDMI mode for two
    frames, a visible signal gap.
- **Display wake hang** (also "hang on reboot while the display sleeps"):
  rpi_fw_clocks really gates the pixel clocks on display sleep, and the wake
  path wrote the pixelvalve before turning them back on (graphics #145).

## Pi 5 (BCM2712, gen6)

- The firmware drives pixelvalves at 2 pixels per clock, so HORZA/HORZB
  timings are halved. The takeover check must accept that, or no mode matches
  and the driver always modesets.
- The firmware ignores the EDID-preferred mode (the Pi 4 firmware honors it):
  it runs a legacy framebuffer (`bcm2708_fb.*` in bootargs, no `video=`), even
  with `disable_fw_kms_setup=0`. The driver marks the firmware's running mode
  preferred while that display stays connected.
- X re-setting the same mode without the 16:9 picture aspect ratio made atomic
  helpers do a full modeset (color bars). If only the aspect ratio differs on
  an active output, keep the current one. Find such triggers by logging in
  atomic_check which field sets `mode_changed` /
  `drm_atomic_crtc_needs_modeset`.
- Firmware framebuffer defaults to 16 bpp (`bcm2708_fb.fbdepth=16`): a
  green-tinted splash gray that jumps to neutral at takeover. Set
  `framebuffer_depth=32` and `framebuffer_ignore_alpha=1` under `[pi5]` in
  config.txt.
- HDMI_TX_PHY_POWERDOWN_CTL (register id 89) and the Pi 4 HVS registers do not
  exist: reading them floods dmesg with "Unknown register ID". VID_CTL bit
  0x00080000 toggles every frame: mask it in change-recording traces.
- With a Pi 4 card in a Pi 5 the small FAT can be full; msdosfs reports ENOSPC
  as "Input/output error".

## Find the step that drops the signal: in-driver state trace

A temporary test patch in vc4 (`vc4_hdmi.c`, `vc4_drv.c`, `vc4_crtc.c`):

- One static buffer (about 160 entries) and a delayed_work poller rescheduled
  every tick (about 1 ms) for some seconds, started when the HDMI encoder
  adopts the running firmware output.
- Each poll reads the registers deciding whether the sink keeps lock: HDMI
  SCHEDULER_CONTROL, VID_CTL, FIFO_CTL, HOTPLUG, PHY reset/powerdown,
  RM_OFFSET, RAM_PACKET_CONFIG, HVS DISPSTAT, DISPSTATX, DISPLACTX. Add an
  entry only on change.
- `vc4_boot_trace("label")` records each takeover step (resets, clock and
  power enables in HDMI runtime resume, HVS start, VIDEN, post-enable, audio
  startup, commits) in the SAME buffer, so ordering is exact and independent
  of clocks.
- Print afterwards (`vc4 BT <ns> <label>: ...`) so printing does not disturb
  timing.

Find the first entry where HDMI_ACTIVE or the scheduler HDMI mode
(SCHEDULER_CONTROL bit 1) drops; the step mark just before it is the culprit.
Adapt the register list to the block under suspicion.

## Power-off shows the gray cube (open problem)

After `shutdown -p` from a desktop the cube (no spinner) can show during
`kern.shutdown.poweroff_delay` after X exits; `shutdown -r` resets first. X
exit itself drops the signal (atomic commit active 1->0, RmFB of the scanout
fb). Ruled out as the source: the firmware framebuffer, the console buffer the
splash code owns at kPEReleaseScreen (painting it also hides the boot cube,
which is unwanted), and a kernel repaint (all video_console paint paths need
gc_acquired, false after release). The cube looked like a stale 1920x1080
splash buffer shown in a smaller mode. drmModeCloseFB at X exit and copying the
scanout into fbdev at lastclose fixed it on a capture dongle but not on a
monitor. Next step: log in the driver which buffer is scanned out after
lastclose, watched on a monitor.

Peek or fill the firmware framebuffer without /dev/mem: mmap `/dev/fb0` (pitch
width*4) in a small C tool; `dd` on /dev/fb0 does not work.

## Testing pitfalls on the Pi

- The firmware lights HDMI only if the sink is active at power-on: a boot
  without a running capture comes up at 640x480 with HDMI disconnected and is
  not representative.
- No RTC: early log times are stale until ntpd steps the clock. Align by
  picture, not timestamp.
- Never read registers through /dev/mem (it panicked a Pi 4).
- CI can report success although vc4_kms failed to compile: check that
  VideoCore6KMS is in the artifact.
- Kexts must match the running kernel's major.minor
  (**nextbsd-kext-development**).
