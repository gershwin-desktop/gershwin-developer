#!/bin/sh
# guard.sh DISPLAYNUM [MAX_KB] - kill the dummy Xorg of display N when its RSS
# passes MAX_KB (default 1200000), after saving who owns the X memory.
# Why: a window-scale loop can grow a dummy Xorg to many GB and the OOM killer
# then takes other things with it. Run it in the background BEFORE the
# experiment. Needs xres (xres.c) built next to this script; XORG overrides
# the server binary.
N=${1:?display number}; MAX=${2:-1200000}
[ "$N" = 0 ] && exit 2
XORG=${XORG:-/usr/lib/xorg/Xorg}
here=$(cd "$(dirname "$0")" && pwd)
while :; do
  pid=$(pgrep -f "^$XORG :$N " | head -1)
  if [ -n "$pid" ]; then
    rss=$(awk '/VmRSS/{print $2}' /proc/$pid/status 2>/dev/null)
    if [ -n "$rss" ] && [ "$rss" -gt "$MAX" ]; then
      T=$(date +%H%M%S)
      DISPLAY=:$N timeout 5 "$here/xres" > guard-xres-$T.txt 2>&1
      DISPLAY=:$N timeout 5 xwininfo -root -tree > guard-tree-$T.txt 2>&1
      sudo kill -9 "$pid"
      echo "$(date +%T) KILLED $rss" >> guard.log
    fi
  fi
  sleep 0.3
done
