#!/bin/sh
# apply-all.sh PROJECT LANG MAP.plist FIXUPS.plist DISPLAY
# Makes <LANG>.lproj copies of every English.lproj/*.gorm below PROJECT
# (top level and one level of subdirectories, e.g. a Preferences bundle).
# Fixup keys: "Foo.gorm" for PROJECT/English.lproj, "Sub/Foo.gorm" for
# PROJECT/Sub/English.lproj. Needs a private X display and a GNUstep
# config file with its own defaults directory (GNUSTEP_CONFIG_FILE, 0600).
set -u
K=$(cd "$(dirname "$0")" && pwd)
P=$1; L=$2; MAP=$3; FX=$4; DPY=${5:?private X display required}
: "${TOOL:?path of the built gorm-l10n tool}"
WORK=$(mktemp -d)
cd "$P" || exit 1
for e in English.lproj */English.lproj; do
  [ -d "$e" ] || continue
  d=$(dirname "$e"); [ "$d" = . ] && pre="" || pre="$d/"
  mkdir -p "${pre}$L.lproj"
  for g in "$e"/*.gorm; do
    n=$(basename "$g")
    echo "== ${pre}$n"
    rm -rf "$WORK/work.gorm"; cp -r "$g" "$WORK/work.gorm"
    DISPLAY=$DPY timeout -s KILL 60 "$TOOL" apply "$WORK/work.gorm" "$MAP" "$FX" "${pre}$n" \
      -GSTheme Eau 2>/dev/null || { echo "FAILED $? on ${pre}$n"; continue; }
    rm -rf "${pre}$L.lproj/$n"; cp -r "$WORK/work.gorm" "${pre}$L.lproj/$n"
  done
done
rm -rf "$WORK"
