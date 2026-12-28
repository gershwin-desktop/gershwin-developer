# Capturing a flicker frame by frame

A 100-200 ms flicker does not show in screenshots. Record, find the changed
frames, then find the paint path. Work in an isolated slot (display `:N` with its
test user; see gershwin-ui-testing). `$S` = a scratch directory.

## 1. Scene

Shadows need a background; use two non-overlapping fixtures:

```sh
export DISPLAY=:$N
xmessage -title A -geometry 300x200+60+120 A & echo $! >> $S/xm.pids
xmessage -title B -geometry 300x200+400+250 B & echo $! >> $S/xm.pids
```

Positions: `xwininfo -root -children | grep '"A"'`. Size: `xdpyinfo`.

## 2. Record

```sh
U=uitest$N; P=/System/Library/Preferences; mkdir -p $S/rec
sudo pkill -u $U -x Workspace; sleep 3            # the "before" state
ffmpeg -loglevel error -f x11grab -framerate 30 -video_size 800x600 \
       -i :$N -t 12 $S/rec/f%04d.png & FP=$!
sleep 1
# the event, here an application start as the test user
sudo -u $U env DISPLAY=:$N HOME=$(getent passwd $U | cut -d: -f6) \
  FONTCONFIG_FILE=$P/fonts.conf \
  sh -c '. /System/Library/Makefiles/GNUstep.sh; cd /tmp; \
         /System/Applications/Workspace.app/Workspace >/tmp/'$U'_ws.log 2>&1 &'
wait $FP
```

On Xvfb x11grab sees exactly what the compositor put on screen. At 1920x1080 PNG
writing is too slow: record lossless video and split afterwards:

```sh
ffmpeg -loglevel error -f x11grab -framerate 30 -video_size 1920x1080 \
       -i <display> -t 14 -c:v libx264rgb -qp 0 -preset ultrafast rec.mkv
ffmpeg -loglevel error -i rec.mkv f%04d.png
```

Where a root grab lacks the composited content (seen on NextBSD), grab the
composite overlay window: get its id with a tiny xcb tool
(`xcb_composite_get_overlay_window`), then add `-window_id <id> -draw_mouse 0`
(without `-draw_mouse 0` it fails with "Failed to query xcb pointer"). Build
helper tools on that machine. Do not dump frames in a loop during the motion:
one dump outlasts a frame.

### A WM restart on a real desktop (only on request)

The session restarts a dead WM, so killing it is the restart. Start recording and
`xmon` FIRST, then kill only that user's WM
(`pgrep -u "$USER" -x WindowManager`, check `DISPLAY` in
`/proc/<pid>/environ`; other test users run their own).

A shared desktop lies: check the installed binary really is your build (`cmp`,
mtime, `strings` for a selector your change adds), and ignore focus changes and
window moves you did not cause (log the time of each `xdotool` call). Fixes can
be verified there only after installing to SYSTEM, so test in a slot first.

## 3. Find the changed frames

```sh
cd $S/rec; p=""; for f in f*.png; do
  [ -n "$p" ] && { d=$(compare -metric AE -fuzz 1% $p $f null: 2>&1)
                   [ "$d" != "0" ] && echo "$f $d"; }; p=$f; done
```

Small periodic changes are clock or meters. A large change undone a few frames
later is the flicker. Bounding boxes of what changed:

```sh
compare -fuzz 3% a.png b.png -compose src -highlight-color white \
        -lowlight-color black d.png
convert d.png -threshold 50% -define connected-components:verbose=true \
        -define connected-components:area-threshold=200 \
        -connected-components 8 null: | awk 'NR>1{print $2}' | head
```

Whole-window boxes: windows appeared or moved. Recurring titlebar strips: redraws
(active/inactive). Crop that area across frames and `-append`, or
`montage -label '%f' ... -tile 4x3 -geometry 480x270+2+2`.

Sample a column through a shadow below a window across all frames:

```sh
for f in f*.png; do convert $f -crop 1x20+200+$((BOTTOM+2)) -colorspace gray \
  -format "%[fx:int(255*p{0,2})] %[fx:int(255*p{0,12})]\n" info:; done | uniq -c
```

A value darkening step by step means the shadow is composited over its own stale
pixels. A good build gives one constant line.

## 4. Client pixels or compositor paint?

Read the window's composite pixmap, what the compositor uses:

```sh
cc -o pixprobe scripts/pixprobe.c -lxcb -lxcb-composite
for i in $(seq 1 400); do W=$(xwininfo -root -children | awk '/"Desktop"/{print $1; exit}')
  [ -n "$W" ] && break; sleep 0.01; done
./pixprobe $W 200 364
```

Do not use `xwd -id`, `import -window <id>` or GetImage on the window: for a
redirected window they return the screen, other windows included. GNUstep windows
have background None but libs-back fills the pixmap white first. A clean client
pixmap means the bug is in paint bookkeeping.

## 5. Align with X events

`xmon` logs focus, `_NET_ACTIVE_WINDOW`, root ClientMessages and map, reparent,
configure and destroy of root children, with ms timestamps; no gdb, any WM.

```sh
cc -o xmon scripts/xmon.c -lxcb
./xmon 14 > mon.txt    # start together with ffmpeg
awk '{print $2,$3}' mon.txt | sort | uniq -c | sort -rn | head
```

Frame n is about n*33 ms. At a WM kill: `reparent X -> root` plus `map X` is the
save-set restore; `map <frame>` plus `reparent X -> <frame>` is adoption.
`active` walking over every window means a focus storm, each step redrawing two
titlebars. A dead client's id base goes to the next client, so a new WM may own
the old WM's ids (`xwininfo -root -tree`). `cmsg _GNUSTEP_WM_ATTR` = GNUstep
windows being created.

## 6. Link frames to compositor calls

Run the slot's WM under gdb with dprintf. On x86-64 `self` is `$rdi`, `_cmd`
`$rsi`, the first argument `$rdx`, an 8 byte struct next in `$rcx`:

```
dprintf -[URSCompositingManager mapWindow:],"@@ map %x\n",$rdx
dprintf -[URSCompositingManager handleDamageNotify:area:],"@@ damage %x %lx\n",$rdx,$rcx
dprintf -[URSCompositingManager paintAll:],"@@ paintAll\n"
```

- Full selectors only; a partial one stays `pending` silently.
- The gdb script must be readable by the test user.
- The damage `%lx` is x,y,w,h packed as 16 bit fields.
- Identify ids with `xwininfo -id W` and `xprop -id W WM_NAME _NET_WM_WINDOW_TYPE`.
- gdb can die evaluating ObjC expressions in a dprintf, and ivar prints are
  garbage. Then add temporary `NSLog(@"DBG ...")` with
  `[NSThread callStackSymbols]` to a build-tree WM (symbolize with `addr2line -f
  -C -e <binary> 0x...`); save the file first and restore it with `cp`, never
  `git checkout` (other work may be in the tree), and never commit them.

## Check the fix

Run the build-tree WM, repeat the recording twice. For restart fixes kill the
slot's WM, start the build-tree one and screenshot: all windows framed, only the
top titlebar active. Test with GNUstep apps (Terminal, TextEdit) as well as
`xmessage`: several bugs do not show with plain X clients. Run
`gnustep-tests test-saveset` and discard the `oldtests.*` files and regenerated
GNUmakefile it leaves.
