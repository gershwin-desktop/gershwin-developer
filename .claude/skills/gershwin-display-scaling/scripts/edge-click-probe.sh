#!/bin/sh
# Click exact screen coordinates in an isolated slot and report which X window
# was under the pointer and whether a Menu window opened. Why: "the edge does
# not react" splits into "the press went to another window" (libs-back
# geometry) and "the right window got it but hit testing rejected it"
# (libs-gui -hitTest:). Probe y=0 and y=1, and H-1 and H-2, side by side.
# Usage (never on the live desktop):
#   DISPLAY=:N sh edge-click-probe.sh 215 0 215 1 ...
eval "$(xdotool getdisplaygeometry | awk '{print "CX="int($1/2)" CY="int($2/2)}')"
cnt() { xdotool search --onlyvisible --class Menu 2>/dev/null | wc -l ; }
while [ $# -ge 2 ]; do
  x=$1; y=$2; shift 2
  xdotool mousemove "$CX" "$CY"; sleep 0.3
  before=$(cnt)
  xdotool mousemove "$x" "$y"; sleep 0.3
  w=$(xdotool getmouselocation --shell | grep WINDOW | cut -d= -f2)
  name=$(xwininfo -id "$w" | sed -n 's/.*xwininfo: Window id: [^ ]* //p')
  xdotool mousedown 1; sleep 0.15; xdotool mouseup 1; sleep 0.8
  after=$(cnt)
  echo "($x,$y) under=$(printf 0x%x "$w") $name menuwins $before->$after"
  xdotool key Escape; sleep 0.5; xdotool key Escape; sleep 1
done
