#!/bin/sh
# cycles.sh <count> <display> - open and close one real managed window
# <count> times (xmessage), then move the pointer three times so the WM's
# (or any app's) autorelease pool drains before the next census. Without the
# pointer moves a headless slot never drains and everything looks leaked.
# Use an isolated slot display, never :0. 60 cycles shows per-window leaks clearly.
N=${1:?count}; D=${2:?display of an isolated slot}
case "$D" in :0|:0.*) echo "refusing $D"; exit 1;; esac
for i in $(seq 1 "$N"); do
  DISPLAY=$D xmessage -title "leak$i" -geometry 300x100+200+200 "cycle $i" &
  P=$!
  sleep 0.8
  kill $P
  sleep 0.4
done
for i in 1 2 3; do DISPLAY=$D xdotool mousemove $((100+i*40)) 200; sleep 1; done
