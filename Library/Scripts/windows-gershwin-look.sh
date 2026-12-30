#!/bin/sh
# windows-gershwin-look.sh - give the Windows /System the look of the other
# systems: the Eau theme, and gershwin-system's settings for Filer (the
# desktop picture, the place and style of the Dock).
#
# Usage: windows-gershwin-look.sh <gershwin-eau-theme> <gershwin-system>
#
# Run after "make filer" and before windows-bundle-runtime.sh, inside the
# UCRT64 shell. This is not part of the core system, which knows neither
# repository, so a change to the theme does not rebuild that. CC is taken
# from the environment, for ccache.
set -e

EAU="$(cd "$1" && pwd)"
SETTINGS="$(cd "$2" && pwd)/Library/Preferences/GlobalDefaults"
DEFAULTS=/System/Library/Tools/GlobalDefaults

. /System/Library/Makefiles/GNUstep.sh

echo "Installing the Eau theme..."
make -j4 -C "$EAU" CC="${CC:-clang}"
make -C "$EAU" install CC="${CC:-clang}"

echo "Installing the settings..."
cp "$SETTINGS/org.gnustep.Workspace.plist" "$DEFAULTS/"
# There is no window manager of ours on Windows, so the theme draws the title
# bars itself instead of leaving them to Windows.
LOOK="$(mktemp)"
printf '{ GSTheme = Eau; GSBackHandlesWindowDecorations = NO; }\n' > "$LOOK"
/System/Library/Tools/plmerge "$DEFAULTS/NSGlobalDomain.plist" "$LOOK"
rm -f "$LOOK"
