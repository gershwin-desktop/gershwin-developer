# Icon drag-and-drop

Judge only from state read back (moved file, widget property, pending panel).
Clean the session first: a stray window, modal dialog, screenshot timer or old
app instance makes "the drag did nothing" (`ps -u $U -o pid,cmd`).

## Aim

`x = gs_x + gs_w/2`, `y_top = screen_height - (gs_y + gs_h)`. An icon frame
covers image and label; grab the image about 24 px below the top edge (image
rect and label rect both hit). Match ids by name, never a column number:

```sh
ID=$(drive_ui --pid $P get_full_tree | awk -F'\t' '$3=="file.txt"' \
     | grep -o 'objc:0x[0-9a-f]*' | head -1)
```

If clicks land wrong, compare GNUstep's frame with `xwininfo` (X top =
`screen_height - (y + h)`).

Scrolled icon views can clip icons so every press misses, and
`scroll_into_view` may say visible while the center is outside: compare with
the clip view's rect and wheel explicitly
(`for i in $(seq 1 10); do xdotool click 4; done`); at the top, document top
equals clip top.

## Prove the press grabbed it

```sh
xdotool mousemove $SX $SY sleep 0.4 mousedown 1 sleep 0.4 mousemove $((SX-8)) $SY sleep 0.3
drive_ui --pid $P props "$ID"        # state=1 = grabbed
```

`state=0` says nothing about the app. Do not click the icon right before
pressing: the second press has clickCount 2 (old FSNIcon builds then did not
drag, or started a marquee on the Desktop).

## Holding the button

A press via `XSendEvent` leaves the server's button state up, so motion arrives
as mouse-moved and nothing drags. Use XTest (`drive_ui drag`/`drag_onto`,
`xdotool`). In `.uitest`:

```text
drag "dragme.txt" onto "Target" in window "Folder"
drag window "Inspector" by 40 -20
```

`onto` aims at the destination center; `hold 1500ms` rests there (spring
loading; `drag_onto --hold <ms>`); with `onto`, `in window` takes the third
quoted string. A timeout firing at 2 s instead of the written one, or `hold`
killing the drag, means an old run_uitest.

Manual path with mid-drag capture (the only way to see drop highlight):

```sh
xdotool mousemove $SX $SY sleep 0.4 mousedown 1 sleep 0.4
for i in $(seq 1 8); do xdotool mousemove $((SX + (DX-SX)*i/8)) $SY; sleep 0.18; done
sleep 0.8
import -window root hover.png
xdotool mouseup 1
```

## Reading the result

- A move drop onto a folder raises "Move ... to ...?" and waits. Assert the
  panel (`awk -F'\t' '$1==1 && $2=="EauAlertPanel"'`), click OK, then assert
  the file. Eau logs "EauAlertPanel shown non-modally" for every alert: it
  means nothing.
- Then `test -e .../Target/f && test ! -e .../f`; a vanished icon only proves
  the view changed.
- `props state` is selection, not drop highlight (a hovered folder swaps to a
  darkened icon): judge from the mid-drag capture
  (`convert hover.png -crop WxH+X+Y +repage -scale 300% crop.png`). The dragged
  icon may hide the target.

Examples: gershwin-workspace `Tests/dnd_drop_onto_folder.uitest` (viewer) and
`dnd_drop_onto_desktop_folder.uitest` (Desktop). Swapping Cancel for OK must
make them fail on the intended line.

## Dragging onto another application's window

Workspace moves Desktop/spatial icons with an in-process session
(`FSNIconDragSession`, overlay window following the pointer) and switches to a
real XDND drag (`startExternalDragOnEvent:`) only when
`GWForeignWindowIsUnderPointer()` (`Workspace/X11AppSupport.m`) says yes.

- Wrong "no": the app never gets `draggingEntered:`; the icon lands on the
  desktop behind it or Workspace offers to move into a hidden folder. A known
  cause is the overlay itself being found under the pointer: it must ignore
  mouse events and the check must skip such windows of ours.
- Diagnose mid-drag with a small Xlib tool: `XQueryPointer` on root, descend
  with `XTranslateCoordinates`, climb until a window has `_NET_WM_PID`; a
  small root child without pid is the overlay.
- Target acceptance is separate: `xprop -id <client> XdndAware`
  (`text/uri-list` for `NSFilenamesPboardType`); libs-back skips non-matching
  windows and tries those below.
- Fixtures: files in the test user's `~/Desktop` appear within seconds; if a
  dragged icon ends up behind the target, `cp -r` it to a new name. Never
  `xdotool windowunmap` a GNUstep window (killed a WM).
- Drive 20 steps at 50 ms, rest 0.8 s before `mouseup`. Regressions: icon move
  on the desktop, drop on a desktop folder (Move panel appears),
  `dnd_drop_onto_*.uitest`, `spring_loaded_browsing.uitest`.
