#!/bin/sh
# repro-shadow-id-reuse.sh <build-tree WindowManager binary>
#
# A/B probe for compositor state that survives X window id reuse. On a private
# Xvfb it maps (1) a SPLASH window from a fresh client (control), (2) a
# NOTIFICATION window whose client exits, (3) another SPLASH window, which gets
# the same id. A correct WM gives (3) the same drop shadow as (1): equal gray
# samples and 0 differing pixels.
#
# Environment: DISPLAY_NUM (default 87, must be free), TEST_USER (default
# uitest$DISPLAY_NUM, must exist; its processes are killed at the end).
# Needs typedwin built next to this script
# (cc -O1 -o typedwin typedwin.c -lxcb), Xvfb, sudo and ImageMagick.
WMBIN=${1:?usage: repro-shadow-id-reuse.sh <WindowManager binary>}
N=${DISPLAY_NUM:-87}
U=${TEST_USER:-uitest$N}
HERE=$(cd "$(dirname "$0")" && pwd)
if [ "$N" = 0 ]; then
  echo "refusing display :0" >&2
  exit 1
fi
if [ -e /tmp/.X11-unix/X$N ] || [ -e /tmp/.X$N-lock ]; then
  echo "display :$N is busy" >&2
  exit 1
fi
UHOME=$(getent passwd "$U" | cut -d: -f6)
if [ -z "$UHOME" ] || [ "$U" = "$(id -un)" ]; then
  echo "need a dedicated test user, not '$U'" >&2
  exit 1
fi
OUT=$(mktemp -d) || exit 1
export DISPLAY=:$N
Xvfb :$N -screen 0 800x600x24 -nolisten tcp -ac >/dev/null 2>&1 &
XP=$!
sleep 2
sudo -u "$U" env DISPLAY=:$N HOME="$UHOME" GNUSTEP_USER_ROOT="$UHOME/.GNUstep" \
  FONTCONFIG_FILE=/System/Library/Preferences/fonts.conf \
  sh -c ". /System/Library/Makefiles/GNUstep.sh; cd /tmp; '$WMBIN' >'$UHOME/wm.log' 2>&1 &"
sleep 5
if ! pgrep -u "$U" -x WindowManager >/dev/null; then
  echo "WindowManager did not start, see $UHOME/wm.log" >&2
  kill $XP
  exit 1
fi
"$HERE/typedwin" SPLASH 100 100 200 150 4 > "$OUT/ctl.id" &
CP=$!
sleep 2
import -window root "$OUT/ctl.png"
wait $CP
sleep 1
"$HERE/typedwin" NOTIFICATION 100 100 200 150 2 > "$OUT/notif.id" &
wait $!
sleep 1
"$HERE/typedwin" SPLASH 100 100 200 150 4 > "$OUT/reuse.id" &
RP=$!
sleep 2
import -window root "$OUT/reuse.png"
wait $RP
echo "ids: ctl=$(cat "$OUT/ctl.id") notif=$(cat "$OUT/notif.id") reuse=$(cat "$OUT/reuse.id")"
for f in ctl reuse; do
  printf '%s below: ' $f
  convert "$OUT/$f.png" -crop 1x6+200+251 -colorspace gray \
    -format "%[fx:int(255*p{0,0})] %[fx:int(255*p{0,2})] %[fx:int(255*p{0,4})]\n" info:
  printf '%s right: ' $f
  convert "$OUT/$f.png" -crop 6x1+301+180 -colorspace gray \
    -format "%[fx:int(255*p{0,0})] %[fx:int(255*p{2,0})] %[fx:int(255*p{4,0})]\n" info:
done
compare -metric AE "$OUT/ctl.png" "$OUT/reuse.png" null: 2>&1
echo " px differ ctl vs reuse (screenshots in $OUT)"
sudo pkill -9 -u "$U"
kill $XP
