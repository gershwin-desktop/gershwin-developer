# Multi-monitor tests on a dummy Xorg

Xvfb and Xephyr have one RandR output. The Xorg `dummy` driver
(`xserver-xorg-video-dummy` on Debian, `xf86-video-dummy` on the BSDs) has
DUMMY0..DUMMY15 with one CRTC each. Harness in gershwin-components:
`Display/Tests/live-multihead.sh` (CI wrapper `run-multihead.sh`, steps tool
`Display/Tests/Live/display-live`).

## Start, plug, unplug

```sh
sh live-multihead.sh start 97 $CONFDIR      # root Xorg :97, DUMMY0 only
export DISPLAY=:97                          # always explicit
sh live-multihead.sh plug 97 DUMMY1         # connected, no CRTC
xrandr --newmode 1920x1080_60 148.50 1920 2008 2052 2200 1080 1084 1089 1125 +hsync +vsync
xrandr --addmode DUMMY1 1920x1080_60
xrandr --output DUMMY1 --mode 1920x1080_60 --pos 1920x0
sh live-multihead.sh unplug 97 DUMMY1       # sets non-desktop 1
sh live-multihead.sh stop 97
```

- Xorg runs as root with `-ac -noreset -nolisten tcp`, so a slot's `pkill -u`
  does not kill it and the slot user can connect. Use `/usr/lib/xorg/Xorg`, not
  the Debian wrapper (needs a console). CI uses display 200+.
- An output stays "connected" once it had a mode, even after `--off` (that is
  a hotplugged monitor). Unplug (`non-desktop 1`) sends the real event while
  the CRTC keeps running until a client switches it off; `0` replugs.
- `--fb WxH` is needed when shrinking with an output off. `Virtual 8192 4096`
  is the root ceiling.
- Never `pkill Xorg`; the lock file holds the pid
  (`tr -d ' ' < /tmp/.X97-lock`). Root-owned lock/socket left by a crash: move
  them aside.
- Restarting a slot session keeps outputs and DPI; restarting Xorg resets
  both: keep the whole fixture (modes, positions, DPI) in one script. Set DPI
  before starting the session unless testing the live change.

## Per-output DPI

```sh
cc -o setdpi scripts/setdpi.c -lX11 -lXrandr
DISPLAY=:97 ./setdpi DUMMY0 120; DISPLAY=:97 ./setdpi DUMMY1 96    # "-" deletes
xrandr --prop | grep -E '^DUMMY|DPI'
```

All outputs equal means "not mixed" (old path). `display-live scale OUT 1.25`
and `displayconfig apply` write the same property.

## Millimeter sizes

Multi-output dummy, Xvfb and Xephyr report 0mm. `DisplaySize` in a Monitor
section works with one output; `xorg-dummy-2outputs-mm.conf` is a two-output
attempt, check `xrandr` before relying on it. Otherwise inject sizes:

```sh
cc -shared -fPIC -o mmshim.so scripts/mmshim.c -ldl -lXrandr -lX11
LD_PRELOAD=$PWD/mmshim.so LW_TEST_MM_W=527 LW_TEST_MM_H=296 <client>
```

Cases: 24 inch 1080p (~1.0), 13 inch UHD (~2.0), bogus 160x90 mm (must not be
trusted), read-only GlobalDefaults. LoginWindow hardcodes `:0`: run it under
`unshare -Urmnpf --mount-proc` with a tmpfs `/tmp` and its own `:0` Xorg
(Linux).

## Limits

- No RandR transforms (`--transform`, `--scale`): use vm-randr.md.
- The server clamps the pointer to monitors (a warp into a dead area lands on
  the nearest one).
- Modes need `--newmode`/`--addmode`. No real GPU behavior.
- With different heights the root is larger than the monitors: a root-sized
  window covers dead area.

## Memory guard (always for window-scale experiments)

```sh
sudo prlimit --pid $(tr -d ' ' < /tmp/.X97-lock) --as=3000000000
sh scripts/guard.sh 97 1200000 &     # saves xres + window tree, kills the server
cc -o xres scripts/xres.c -lxcb-res -lxcb
DISPLAY=:97 ./xres                   # KB and resource base per client over 4 MB
```

Without the `-dev` package, link the versioned `libxcb-res.so.0` by path.
Map a base to a process through its window ids (`xwininfo -root -tree`,
`xlsclients`) and kill that app, not the server.

## Probes

- `cursorprobe X Y [out.pam]` (`-lX11 -lXfixes`): warps (refuses `:0`), prints
  the shown cursor's size, hot spot, opaque box, name and window. Without
  coordinates it only reads. Run a matrix: Desktop, content, titlebar, resize
  edge, menu bar, per monitor.
- `squarewin.m`: 300x200 pt window with a 100 pt black square; logs factor,
  frame, screen; quits after 25 s. Build as a GNUstep tool/app (GNUmakefile
  with `squarewin_OBJC_FILES = squarewin.m`, `-lgnustep-gui`). Measure with
  `import -window root shot.png; python3 -I scripts/measure.py shot.png [split_x]`.
- `seams.py PNG X Y W H`: non-uniform rows/columns in a blank area.
- `xwininfo -id FRAME -tree`, `xprop -id CLIENT _NET_FRAME_EXTENTS`.
- `cfgmon CLIENT FRAME` (`-lX11`): timestamped ConfigureNotify (S = synthetic)
  and extents changes.
- Rapid `place OUT right-of|above|left-of|below` rounds 1.5 s apart provoke
  hotplug bursts; log X server RSS per round.
