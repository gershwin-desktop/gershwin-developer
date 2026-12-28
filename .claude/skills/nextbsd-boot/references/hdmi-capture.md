# Recording a boot over HDMI

A UVC HDMI capture dongle (MacroSilicon class) on a Linux PC records the
board's HDMI while it reboots. `<dev>` is its V4L2 node (`/dev/videoN`).

## Record

```sh
D=<durable directory>
(sleep 3; timeout 10 ssh <user>@<host> 'sudo -A shutdown -r now' </dev/null >/dev/null 2>&1) &
timeout -s INT 140 ffmpeg -nostdin -hide_banner -loglevel error \
  -f v4l2 -input_format mjpeg -video_size 1920x1080 -framerate 30 \
  -use_wallclock_as_timestamps 1 -i <dev> -c:v copy -copyts "$D/boot.mkv"
wait
```

- `-c:v copy` keeps the CPU idle; MJPEG 1080p30 is about 3 MB/s. Delete
  recordings you no longer need.
- `-use_wallclock_as_timestamps 1 -copyts` makes every frame's pts the epoch
  time, to line up with logs (`date +%s.%N` before the reboot).
- Stop with `timeout -s INT`, never `-t`: with `-copyts` the output `-t` is
  compared with epoch times and the file stays empty (504 bytes).
- If the dongle ends the stream on signal loss, restart ffmpeg in a loop.
- `-nostdin` is required in the background, else ffmpeg stops.
- Wrap the reboot ssh in `timeout`: ssh to a box going down can hang `wait`.
- First frames may print "No JPEG data found": harmless.
- Only one ffmpeg can use the device; a second fails silently.

## What the dongle shows

- Color bars = no HDMI signal. Some seconds of bars during a reboot (SoC
  reset) are normal. Bars while the board is up mean no signal at all: cable,
  or no display detected (640x480 mode means no EDID).
- Real black is about (10,5,11)-(10,10,10), not (0,0,0).
- Colors are shifted (#BEBEBE reads about 195, #5F6770 about (100,111,117)):
  compare colors within one capture, not against hex values.
- The dongle's EDID prefers 1280x720, so firmware boots at 720p on it while a
  monitor boots at 1080p: EDID-dependent modeset faults do not reproduce on it.
  Changing it means writing its EEPROM (BertoldVdb/ms-tools).
  `efi_max_resolution` is ignored by the NextBSD loader and
  `kern.vt.fb.default_mode` only forces a full modeset at takeover.

## "Dead" dongle after a loose cable

A flapping connection can leave the source's i915 port in an HPD interrupt
storm (`intel_hpd_irq_storm_detect`, one good EDID read then "disconnected",
GMBUS `NAK for addr: 0050`). Before declaring the dongle broken: reseat every
joint, reboot the source with the dongle attached, then test with a second,
freshly booted source.

## Analyze

- `python3 -I scripts/classify_frames.py boot.mkv`
  ([../scripts/classify_frames.py](../scripts/classify_frames.py)): runs of
  black, bars, flat, content with epoch times, plus gaps over 0.2 s. A handover
  is clean when no black run sits between content runs.
- Thumbnails at chosen seconds, then a montage:

  ```sh
  ffmpeg -nostdin -v error -ss <t> -i boot.mkv -frames:v 1 -vf "scale=320:-1,drawtext=text='<t>':fontcolor=red:fontsize=20:x=4:y=4" -update 1 -y f_<t>.png
  ffmpeg -pattern_type glob -i 'f_*.png' -vf tile=4x2 -update 1 mont.png
  ```

- Color over time: `ffmpeg -ss <t> -i boot.mkv -vf fps=5,scale=96:54 -f
  rawvideo -pix_fmt rgb24 -` into a short Python loop printing chosen pixels
  when they change (corners = background, spinner square = spinner).

## Serial alongside

[../scripts/serlog.py](../scripts/serlog.py) `<tty> <out> <seconds>` logs the
serial console with host epoch times and ends on time even on a silent line.
Zero lines usually means a loose adapter, not a silent kernel. Without serial,
align target-side logs with the video by wall clock (correct only after NTP).
