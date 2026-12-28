#!/bin/bash
# Restart the whole isolated desktop of slot N with a patched libs-gui
# (LD_PRELOAD) and/or a patched libs-back (renamed bundle via -GSBackend) for
# EVERY app, without installing. Why: an edge bug involves several apps (Menu,
# Dock, Desktop), so a per-app swap does not show it; run it four times:
# installed, gui patch, back patch, both.
# Prerequisites: slot N claimed by you and its X server up
# (uitest-session.sh); the patched libgnustep-gui.so* in a world-readable dir;
# the patched bundle copied to ~uitestN/Library/Bundles/ under a name that does
# not exist in /System (otherwise the installed one is loaded silently), e.g.
# libgnustep-<name>-<version>.bundle.
# Usage: ab-session.sh <N> [/abs/libgnustep-gui.so.X.Y.Z] [backend-name]
N=$1; PRE="$2"; BACK="$3"; U=uitest$N
[ "$(cat /tmp/uitest-session.$N.owner 2>/dev/null)" = "$U" ] || { echo "slot $N not mine"; exit 1; }
sudo pkill -9 -u "$U"
sleep 2
cd /tmp || exit 1
sudo -u "$U" sh -c '
  N=$1; U=uitest$N
  export DISPLAY=:$N HOME=/home/$U GNUSTEP_USER_ROOT=/home/$U/.GNUstep
  export FONTCONFIG_FILE=/System/Library/Preferences/fonts.conf FONTCONFIG_PATH=/System/Library/Preferences
  export PATH=/System/Library/Tools:/usr/bin:/bin
  . /System/Library/Makefiles/GNUstep.sh
  eval $(dbus-launch --sh-syntax)
  echo "$DBUS_SESSION_BUS_ADDRESS" > /tmp/${U}_dbus.txt
  [ -n "$2" ] && export LD_PRELOAD="$2"
  ARGS=""; [ -n "$3" ] && ARGS="-GSBackend $3"
  /System/Library/CoreServices/Applications/Menu.app/Menu $ARGS >/tmp/${U}_menu.log 2>&1 &
  /System/Library/CoreServices/Applications/WindowManager.app/WindowManager $ARGS >/tmp/${U}_wm.log 2>&1 &
  /System/Applications/Workspace.app/Workspace $ARGS >/tmp/${U}_ws.log 2>&1 &
' _ "$N" "$PRE" "$BACK"
for i in $(seq 1 30); do pgrep -u "$U" -x Menu >/dev/null && break; sleep 1; done
sleep 15
pgrep -u "$U" -a | grep -E "Menu|Workspace|WindowManager"
# Prove which gui/back each app really mapped - never trust the arguments.
for p in $(pgrep -u "$U" -x Menu) $(pgrep -u "$U" -x Workspace); do
  sudo grep -m1 -o "/[^ ]*libgnustep-gui[^ ]*" /proc/$p/maps
  sudo grep -m1 -o "/[^ ]*libgnustep-back[^ ]*" /proc/$p/maps
done
