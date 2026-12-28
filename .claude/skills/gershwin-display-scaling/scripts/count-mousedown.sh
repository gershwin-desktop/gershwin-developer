#!/bin/bash
# Count how often a view's -mouseDown: runs per click at given y positions.
# Why: the window under the pointer can be right while the view still never
# gets the event; a dprintf counter is the ground truth and does not stop the
# app.
# Usage (isolated slot, never the live desktop):
#   count-mousedown.sh <N> <App> <mangled symbol> <x> <y1> [y2 ...]
#   count-mousedown.sh 89 Workspace _i_DockIcon__mouseDown_ 790 1079 1078
# Find the symbol with: nm -C <binary or lib> | grep 'DockIcon.*mouseDown'
N=$1; APP=$2; SYM=$3; X=$4; shift 4
PID=$(pgrep -u "uitest$N" -x "$APP")
[ -n "$PID" ] || { echo "no $APP in slot $N"; exit 1; }
LOG=$(mktemp)
export DISPLAY=:$N
eval "$(xdotool getdisplaygeometry | awk '{print "CX="int($1/2)" CY="int($2/2)}')"
sudo timeout -s INT 60 gdb -q -p "$PID" -batch \
  -ex 'set pagination off' \
  -ex "dprintf $SYM,\"@@ mouseDown\\n\"" \
  -ex 'continue' > "$LOG" 2>&1 &
GDB=$!
sleep 6
for y in "$@"; do
  before=$(grep -c "^@@" "$LOG")
  xdotool mousemove "$X" "$y"; sleep 0.3
  w=$(xdotool getmouselocation --shell | grep WINDOW | cut -d= -f2)
  name=$(xwininfo -id "$w" | sed -n 's/.*xwininfo: Window id: [^ ]* //p')
  xdotool mousedown 1; sleep 0.15; xdotool mouseup 1; sleep 1.5
  after=$(grep -c "^@@" "$LOG")
  echo "($X,$y) under=$(printf 0x%x "$w") $name mouseDown +$((after-before))"
  xdotool mousemove "$CX" "$CY"; sleep 0.5
done
wait $GDB
kill -0 "$PID" && echo "$APP still alive"
rm -f "$LOG"
