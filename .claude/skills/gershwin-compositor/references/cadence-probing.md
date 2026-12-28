# Frame cadence of a running app

Whether an animation (Dock magnification, hover easing) reaches its frame rate on
real hardware, without rebuilding. Xvfb cannot answer this: on real Xorg with
glamor some Render calls have no GPU path. Probe the installed build on the real
display. Uses Linux `perf`.

## The probe

Count frames where produced, in the view's drawing method:

```sh
nm -a /System/Applications/Workspace.app/Workspace | grep _i_DockIcon__drawRect_
sudo perf probe -x /System/Applications/Workspace.app/Workspace --add 'dockdraw=0x<offset>'
sudo perf record -e probe_Workspace:dockdraw -o frames.data -p <pid> -- sleep 16
sudo perf probe --del 'probe_Workspace:dockdraw'     # probes persist in the kernel
```

- GNUstep method symbols are local, so adding by name usually fails; use the file
  offset from `nm -a` and confirm with `perf probe --list`.
- `perf record` as root writes a root-owned file: `chown` it, or `perf script`
  prints nothing and it looks as if the probe never fired.

## Analyze

A frame calls the method once per subview. Merge events closer than a few ms into
one frame and split bursts at gaps over 300 ms:

```python
frames = [t[0]]
for x in t[1:]:
    if x - frames[-1] >= 0.005:
        frames.append(x)
gaps = [(b - a) * 1000 for a, b in zip(frames, frames[1:])]
```

Report median, p95, max and count of gaps over 25 ms, never just an average.

## Do not let the input set the rate

A view that repaints on pointer motion makes no frames in between: sweeping with
`sleep 0.04` steps measures 25 moves per second, and a 30 fps capture of it
"drops frames". Measure the animation's own timer with the pointer still: warp,
wait, warp:

```sh
xdotool mousemove 960 1048 sleep 2 mousemove 1623 321 sleep 2 mousemove 700 1048 sleep 2
```

Burst lengths also verify easing durations. A warp gives no `mouseEntered:` in
GNUstep until one more pixel of motion (EnterNotify is ignored): nudge.

## Rest state

```sh
xdotool mousemove <far away>
sudo perf stat -e probe_Workspace:dockdraw -p <pid> -- sleep 10    # expect 0
```

Zero draws plus idle CPU (`/proc/<pid>/stat` fields 14 and 15) proves no idle
redraw.

## Pointer on a live desktop

Passive recording needs no permission; moving the pointer is input into the
session: ask first, describing the motion. Or let the user sweep by hand.

## Optimization note

GNUstep does not invalidate the area a subview vacates when its frame changes, so
views that move subviews often mark themselves wholly dirty. Narrowing to the
union of old and new frames is the fix if active cost matters.
