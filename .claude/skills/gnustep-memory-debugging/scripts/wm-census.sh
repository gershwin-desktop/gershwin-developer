#!/bin/sh
# wm-census.sh <path to build-tree WindowManager binary> <slot>
# Replace the WindowManager of a running isolated uitest session (slot N,
# user uitestN, started with uitest-session.sh --headless - see
# the gershwin-ui-testing skill) by the given uninstalled build, with the
# object census preloaded. Census socket: /tmp/leak$N/census.<pid>.
# chmod -R a+rX the build tree first so the test user can run it.
BIN=${1:?binary}; N=${2:?slot number}; U=uitest$N
H=$(getent passwd $U | cut -d: -f6); [ -n "$H" ] || { echo "no user $U"; exit 1; }
[ "$N" = 0 ] && { echo "refusing :0"; exit 1; }
mkdir -p /tmp/leak$N && chmod 1777 /tmp/leak$N
sudo pkill -9 -u $U -x WindowManager
sleep 2
sudo -u $U env DISPLAY=:$N HOME=$H GNUSTEP_USER_ROOT=$H/.GNUstep \
  FONTCONFIG_FILE=/System/Library/Preferences/fonts.conf \
  LD_PRELOAD=/System/Library/Libraries/libPRCensus.so PR_CENSUS_SOCKET=/tmp/leak$N/census \
  sh -c ". /System/Library/Makefiles/GNUstep.sh; cd /tmp; $BIN >>/tmp/uitest${N}_wm.log 2>&1 &"
sleep 6
pgrep -u $U -ax WindowManager
ls /tmp/leak$N/
