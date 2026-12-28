#!/bin/sh
#
# Copyright (c) 2026 Simon Peter
#
# SPDX-License-Identifier: BSD-2-Clause
#
# run-wm-suites.sh - run every gershwin-windowmanager test suite and print one
# result line per suite.
#
# Usage: sh run-wm-suites.sh <gershwin-windowmanager checkout, already built>
# Environment: BARE_DISPLAY (default 90), WM_DISPLAY (default 91).
#
# Two private Xvfbs so no suite can touch a desktop in use: one without a
# window manager, one running the WindowManager built in the tree for the
# suites that need it (see AGENTS.md). Fails if a display is taken. Run as a
# user that owns no other WindowManager session.
R=${1:?usage: run-wm-suites.sh <wm-checkout>}
cd "$R" || exit 1
WM=$PWD/WindowManager/WindowManager.app/WindowManager
if [ ! -x "$WM" ]; then
  echo "build first: $WM is missing" >&2
  exit 1
fi
BARE=${BARE_DISPLAY:-90}
MANAGED=${WM_DISPLAY:-91}
PIDS=
trap 'kill $PIDS 2>/dev/null' EXIT
start_x() {
  D=$1
  if [ -e /tmp/.X11-unix/X$D ] || [ -e /tmp/.X$D-lock ]; then
    echo "display :$D busy" >&2
    exit 1
  fi
  FONTCONFIG_FILE=/System/Library/Preferences/fonts.conf \
    Xvfb :$D -screen 0 1280x800x24 +extension Composite -nolisten tcp >/dev/null 2>&1 &
  XP=$!
  PIDS="$PIDS $XP"
  i=0
  while [ ! -e /tmp/.X11-unix/X$D ] && [ $i -lt 50 ]; do
    sleep 0.1
    i=$((i+1))
  done
  if [ "$(tr -d ' ' </tmp/.X$D-lock)" != "$XP" ]; then
    echo "not my Xvfb on :$D" >&2
    exit 1
  fi
}
start_x "$BARE"
start_x "$MANAGED"
DISPLAY=:$MANAGED FONTCONFIG_FILE=/System/Library/Preferences/fonts.conf \
  "$WM" >/dev/null 2>&1 &
PIDS="$PIDS $!"
sleep 5
for t in test-*; do
  if [ ! -d "$t" ]; then
    continue
  fi
  case $t in
    test-focusafterclose|test-switcherlive|test-clickordering|test-clientresize|test-menubarfocus|test-croptop)
      D=$MANAGED ;;
    *)
      D=$BARE ;;
  esac
  DISPLAY=:$D gnustep-tests --sequential $t >/dev/null 2>&1
  echo "$t: $(grep -E 'Passed tests|Failed tests|Failed build|Failed file' tests.sum | tr -s ' ' | tr '\n' ' ')"
done
rm -f oldtests.log oldtests.sum
# A run may regenerate a suite's GNUmakefile: check git diff before committing.
