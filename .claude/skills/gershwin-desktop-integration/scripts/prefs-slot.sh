#!/bin/bash
#
# Copyright (c) 2026 Simon Peter
#
# SPDX-License-Identifier: BSD-2-Clause
#
# prefs-slot.sh - drive System Preferences and an uninstalled
# gershwin-apply-settings inside an isolated uitest slot you have CLAIMED
# (see the gershwin-ui-testing skill), to prove a pane setting survives a restart.
#
# Usage: SLOT=98 TREE=<gershwin-components worktree> prefs-slot.sh <cmd> [args]
#   prefs <PaneName>      open System Preferences on a pane, wait for DriveUI
#   ui <drive_ui args>    drive_ui as the slot user against System Preferences
#   quitprefs             quit System Preferences (it saves on the way out)
#   defaults <domain>     defaults read <domain> as the slot user
#   tool [--dry-run]      run the build-tree gershwin-apply-settings as Gershwin.sh would
#   xstate                setxkbmap -query and the DPMS part of xset q
# Why LD_LIBRARY_PATH: the backend libraries are not installed while testing;
# the tool must load the ones from the tree, never a stale /System copy.
: "${SLOT:?set SLOT to your claimed slot number}"
: "${TREE:?set TREE to the gershwin-components worktree}"
DRIVEUI=${DRIVEUI:-/System/Library/Tools/drive_ui}
U=uitest$SLOT
D=:$SLOT
AS="sudo -u $U env DISPLAY=$D HOME=/home/$U GNUSTEP_USER_ROOT=/home/$U/GNUstep"
LIBS=$TREE/Libraries/MouseBackend/obj:$TREE/Libraries/KeyboardBackend/obj:$TREE/Libraries/EnergyBackend/obj:$TREE/Libraries/CPUGovernorBackend/obj:$TREE/Libraries/ColorProfileBackend/obj

case "$1" in
  prefs)
    $AS sh -c ". /System/Library/Makefiles/GNUstep.sh; cd /home/$U; /System/Applications/SystemPreferences.app/SystemPreferences $2 >/home/$U/sp.log 2>&1 &"
    timeout 25 bash -c "until P=\$(pgrep -u $U -x SystemPreferenc) && [ -S /tmp/driveui.\$P.sock ]; do sleep 0.5; done"
    pgrep -u $U -x SystemPreferenc ;;
  ui)
    shift; P=$(pgrep -u $U -x SystemPreferenc)
    $AS "$DRIVEUI" --pid $P "$@" ;;
  quitprefs)
    P=$(pgrep -u $U -x SystemPreferenc); [ -n "$P" ] && sudo kill $P ;;
  defaults)
    $AS sh -c ". /System/Library/Makefiles/GNUstep.sh; defaults read $2" ;;
  tool)
    shift
    $AS sh -c ". /System/Library/Makefiles/GNUstep.sh; export LD_LIBRARY_PATH=$LIBS:\$LD_LIBRARY_PATH; export PATH=$TREE/SettingsApply/obj:\$PATH; cd /home/$U; gershwin-apply-settings $*" ;;
  xstate)
    DISPLAY=$D setxkbmap -query; DISPLAY=$D xset q | sed -n '/DPMS/,$p' ;;
  *) echo "usage: SLOT=N TREE=dir $0 prefs|ui|quitprefs|defaults|tool|xstate" >&2; exit 1 ;;
esac
