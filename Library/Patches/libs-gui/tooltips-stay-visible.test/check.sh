#!/bin/bash
#
# Copyright (c) 2026 Simon Peter
#
# SPDX-License-Identifier: BSD-2-Clause OR GPL-3.0-or-later
#
# Regression check for tooltips-stay-visible.patch: a tool tip must appear
# about 0.5 s after the pointer stops on its item and stay up while the
# pointer stays there.
#
# Usage: check.sh [LIBDIR]
#   LIBDIR  directory holding the libgnustep-gui.so.0.32 to test (put first
#           on LD_LIBRARY_PATH); without it the installed library is used.
#
# Runs on its own Xvfb display (never :0) with openbox if it is installed;
# the Gershwin WindowManager is not used because a second instance started
# as the same user would kill the one on the user's desktop.  Settings are
# read from a private defaults folder, so the user's preferences are not
# touched.  Prints one line per case and exits 1 when a case fails.

LIBDIR=$1
HERE=$(cd "$(dirname "$0")" && pwd)
WORK=$(mktemp -d "${TMPDIR:-/tmp}/ttcheck.XXXXXX") || exit 1

. /System/Library/Makefiles/GNUstep.sh || exit 1
if [ -n "$LIBDIR" ]; then
  export LD_LIBRARY_PATH="$LIBDIR${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
fi

cp "$HERE/ttprobe.m" "$HERE/mapwatch.c" "$WORK/" || exit 1
cat > "$WORK/GNUmakefile" <<'EOF'
include $(GNUSTEP_MAKEFILES)/common.make
TOOL_NAME = ttprobe
ttprobe_OBJC_FILES = ttprobe.m
ttprobe_TOOL_LIBS = -lgnustep-gui
include $(GNUSTEP_MAKEFILES)/tool.make
EOF
(cd "$WORK" && gmake -s >build.log 2>&1) || { cat "$WORK/build.log"; exit 1; }
cc -O -o "$WORK/mapwatch" "$WORK/mapwatch.c" -lX11 || exit 1

# With private defaults nothing sets NSFont, the tip font falls back to
# Helvetica, which is not installed, and no tip is ever shown.  Name the
# desktop's UI font explicitly (TT_FONT overrides it).
FONT=${TT_FONT:-Inter-Medium}

mkdir -p "$WORK/defaults"
if [ -f "$HOME/Library/Preferences/NSGlobalDomain.plist" ]; then
  cp "$HOME/Library/Preferences/NSGlobalDomain.plist" "$WORK/defaults/"
fi
# The copied global domain may carry the user's GSScaleFactor; the hover
# coordinates below are device pixels for a scale factor of 1.
echo "GNUSTEP_USER_DEFAULTS_DIR=$WORK/defaults" > "$WORK/GNUstep.conf"
export GNUSTEP_CONFIG_FILE="$WORK/GNUstep.conf"
unset DBUS_SESSION_BUS_ADDRESS

N=140
while [ -e "/tmp/.X11-unix/X$N" ] || [ -e "/tmp/.X$N-lock" ]; do
  N=$((N + 1))
done
export DISPLAY=:$N
PIDS=""
cleanup() { for p in $PIDS; do kill "$p" 2>/dev/null; done; }
trap cleanup EXIT

Xvfb ":$N" -screen 0 1024x768x24 -nolisten tcp >/dev/null 2>&1 &
XPID=$!
PIDS="$XPID"
for i in $(seq 50); do [ -e "/tmp/.X11-unix/X$N" ] && break; sleep 0.1; done
[ "$(tr -d ' ' < "/tmp/.X$N-lock")" = "$XPID" ] || { echo "error: :$N is not our Xvfb" >&2; exit 1; }
if command -v openbox >/dev/null 2>&1; then
  openbox >/dev/null 2>&1 &
  PIDS="$! $PIDS"
  sleep 1
fi
"$WORK/mapwatch" > "$WORK/map.log" &
PIDS="$! $PIDS"
"$WORK/obj/ttprobe" -GSTheme Eau -GSScaleFactor 1 -NSFont "$FONT" > "$WORK/app.log" 2>&1 &
APID=$!
PIDS="$APID $PIDS"
for i in $(seq 60); do xwininfo -name TTProbe >/dev/null 2>&1 && break; sleep 1; done
xwininfo -name TTProbe >/dev/null 2>&1 || { echo "error: probe window did not appear" >&2; exit 1; }
sleep 1
if grep -q "font specified for NSFont, $FONT, can't be found" "$WORK/app.log"; then
  echo "error: font $FONT is not installed; set TT_FONT" >&2; exit 1
fi
echo "library: $(grep -m1 libgnustep-gui "/proc/$APID/maps" | awk '{print $6}')"

MAIN=$(xwininfo -name TTProbe | awk '/Window id:/{print $4}')
FAIL=0

# hover <name> <x> <y> <jiggle 0|1>: the window sits in the bottom right
# corner of the 1024x768 screen, see ttprobe.m.
hover() {
  xdotool mousemove 300 100; sleep 1
  xdotool mousemove $(($2 - 4)) $(($3 - 3)); sleep 0.2
  T0=$(date +%s%3N)
  xdotool mousemove "$2" "$3"
  if [ "$4" = 1 ]; then
    sleep 1.5
    for i in 1 2 3 4 5 6; do xdotool mousemove $(($2 + i % 2 * 2)) $(($3 + i % 2)); sleep 0.25; done
    sleep 1
  else
    sleep 4
  fi
  T1=$(date +%s%3N)
  xdotool mousemove 300 100; sleep 0.5
  # The tip panel is the probe's only other window: first map after the
  # pointer stopped, then the first unmap after that.
  R=$(awk -v a="$T0" -v b="$T1" -v m="$MAIN" '
    $3 == m { next }
    $1 >= a && $1 <= b && $2 == "MAP" && shown == "" { shown = $1 - a }
    $1 >= a && $1 <= b && $2 == "UNMAP" && shown != "" && gone == "" { gone = $1 - a }
    END { print (shown == "" ? "-" : shown), (gone == "" ? "-" : gone) }' "$WORK/map.log")
  set -- "$1" $R
  if [ "$2" != "-" ] && [ "$2" -le 1000 ] && [ "$3" = "-" ]; then
    echo "PASS $1: shown after $2 ms, stayed until the pointer left ($((T1 - T0)) ms)"
  else
    echo "FAIL $1: shown after $2 ms, hidden after $3 ms (pointer stayed $((T1 - T0)) ms)"
    FAIL=1
  fi
}

# Content rects from ttprobe.m, window at x 624..1024, y 468..768.
hover "button while another view rebuilds its tips" 724 533 0
hover "button created with an empty frame" 924 533 0
hover "long tip in the bottom right corner" 924 748 1

exit $FAIL
