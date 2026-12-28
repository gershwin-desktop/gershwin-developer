# x86 Intel (i915) takeover

Verified on a Gemini Lake machine; no serial console needed.

## Instrument

`/boot/loader.conf.d/boottrace.conf`:

```
kern.msgbuf_show_timestamp="2"
kern.msgbufsize="4194304"
hw.dri.debug="0x6"            # KMS + driver
# for fastset analysis:
hw.dri.__drm_debug="0x16"
hw.dri.drm_debug_persist="1"
```

The large msgbuf survives reboots: cut the log at the LAST "Copyright" or
"VT: Replacing" block, or you read the previous boot. See
[boot-time.md](boot-time.md) for wall-clock alignment.

## Fastset or full modeset

grep for `fastset requirement not met` / `forcing full modeset`. None means a
seamless takeover. A full modeset lists every mismatching field (timings, dpll,
infoframes.enable, avi, spd, hdmi).

- **No signal at takeover** ("fastset requirement not met in avi/spd/hdmi/
  infoframes.enable/dpll_hw_state"): the firmware GOP sends its own AVI
  infoframe and rounds the PLL fraction one step off. Fix (graphics drm-kmod
  patch 0013): adopt infoframes and dpll_hw_state for an inherited HDMI pipe at
  equal port_clock; the log then says `enable: yes [fastset]`.
- **Seconds of black with a gray square**: Xorg opened card0 (drm master ->
  kPEReleaseScreen, console state "released") before i915 registered its fbdev
  (it probes every DP/HDMI port for EDID, about 1 s), so linux_fb skipped the
  splash prefill. The square is the spinner save-under painted at release. Fix
  (patch 0015): defer the first master notify until the fbdev registers, with a
  5 s cap.
- **Black on a real monitor only** with `[drm] *ERROR* [CRTC:..] mismatch in
  has_infoframe` / `pipe state doesn't match!`: a DP++ level-shifter HDMI port
  where `intel_hdmi_dp_dual_mode_detect` flips between "type 1 DVI" and
  "type 2 HDMI" (adaptor ID ff vs a0) across probes in one boot is the likely
  cause (unconfirmed). Keep drm debug on and compare the dual-mode lines around
  the takeover commit.

## Notes

- No /dev/fb0 on amd64: debug with printf patches in the drm-kmod series.
- scp over a root-owned file left by an earlier `install` fails quietly: use a
  new file name each round.
- Per-frame color timeline of a recording (30 fps):
  `ffmpeg -ss <t> -t 25 -i f -vf scale=1:1 -f rawvideo -pix_fmt rgb24 - | od -An -tu1 -w3 -v | uniq -c`
