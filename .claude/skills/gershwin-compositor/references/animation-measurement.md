# Measuring animations from a recording

Height, timing, easing, smoothness, exact return to rest and following shadows,
read as numbers. For pointer-driven effects in applications (Dock
magnification) also read subview frames through DriveUI, which is exact.
Record in your own slot; see [flicker-capture.md](flicker-capture.md) for
grabbing large or overlay-only screens.

## Record while triggering

```sh
export DISPLAY=:$N
ffmpeg -loglevel error -f x11grab -framerate 30 -video_size 800x600 -i :$N -t 2 f_%03d.png & FF=$!
sleep 0.5
xdotool keydown alt keydown Tab; xdotool keyup Tab; xdotool keyup alt   # or: xdotool key F9
wait $FF
```

`xdotool key alt+Tab` does not deliver Alt-Tab (`key` clears modifiers). 30 fps is
33 ms per frame.

## Vertical shift of one window

Match one pixel column of each frame against the rest frame over offsets:

```python
import subprocess, glob
def col(f, x=450):
    return list(subprocess.run(['convert', f, '-crop', f'1x600+{x}+0', '-depth', '8', 'gray:-'],
                               capture_output=True).stdout)
ref = col('f_060.png'); res = []
for f in sorted(glob.glob('f_*.png')):
    c = col(f)
    res.append(min(range(-40, 15), key=lambda d: sum(abs(c[y+d] - ref[y]) for y in range(190, 400))))
print(res)
```

Negative = raised. A hop reads as rise, landing, small rebound and exactly 0.
Small positive values after landing can be vertical squash. With the setting off
all values must be zero.

## Whole-screen change per frame

```python
fs = sorted(glob.glob('g_*.png'))
def raw(f): return subprocess.run(['convert', f, '-resize', '200x150!', '-depth', '8', 'gray:-'],
                                  capture_output=True).stdout
prev = raw(fs[0]); out = []
for f in fs[1:]:
    c = raw(f); out.append(sum(abs(a-b) for a, b in zip(c, prev)) // 1000); prev = c
print(out)
```

A smooth rise and fall is ease-in-out. A spike after trailing zeros is a pop at
the end; zeros inside the run are stalls. A 30 fps grab sees every second 60 Hz
refresh, so it can never show one repeated frame (needs a Present msc probe,
gershwin-performance). `scripts/frame-band-track.py DIR X0 X1` tracks a yellow
marker row for slides.

## Single frames

```sh
montage f_001.png f_020.png f_030.png -tile 3x1 -geometry 400x300+2+2 m.png
convert f_020.png -crop 260x160+460+400 +repage -scale 200% s.png
convert f.png -crop 1x1+X+Y txt:-
```

Crop the bottom-right corner mid-motion and at rest to check the shadow follows.
A lighter rectangle around a rounded overlay is a rectangular compositor shadow
(set its corner radius). Screenshot about 100 ms after the animation.

## Fly-to-target paths

Record at 60 fps. Per frame compute the icon's centroid and compare with the
intended curve; report maximum perpendicular deviation from the chord (shows the
bow exists and its size), monotonic progress, and the largest gap between
detected positions (2 frames is fine). Check nothing is left behind the frame
after the overlay unmaps.

## Copying a reference motion

A still or `.webp` from a page is not the animation: run
`[...document.querySelectorAll('video')].map(v => v.currentSrc)` in the page and
fetch the real video (downloading needs the user's approval). Measure rest layout
from a full-resolution frame (positions as screen fractions), step period and
duration from frame-difference spans (mean absolute difference of consecutive
scaled gray frames; spans above about 0.8 are motions and the peak position is
the easing), and motion from a contact
sheet (`ffmpeg -i rec.mp4 -vf "select='between(n,66,81)',scale=400:-1,tile=4x4"
-frames:v 1 sheet.png`). Write the numbers into the layout's unit test.

## Cleanup

`pgrep -u <user> -ax WindowManager` shows exactly one after restarts. Kill
fixtures by recorded pid, stop only your own Xvfb, remove slot markers and
defaults you wrote.
