#!/bin/sh
#
# Copyright (c) 2026 Simon Peter
#
# SPDX-License-Identifier: BSD-2-Clause
#
# Install Gershwin on an installed NextBSD system (e.g. the Raspberry Pi
# server image) from this gershwin-developer clone, as root:
#   sh /Developer/Library/Scripts/install-nextbsd.sh
#
# "make install" alone builds /System, but a NextBSD image without the desktop
# also lacks what the Gershwin NextBSD image adds around that build
# (gershwin-desktop targets/nextbsd/build.sh): room on the root file system,
# an X server, the launchd jobs that start the login window and the D-Bus
# system bus, and DirectoryServices. This script does all of it, in that
# order, and stops at the first failure. Safe to re-run.
set -e

if [ "$(id -u)" -ne 0 ]; then
    echo "install-nextbsd.sh must be run as root." >&2
    exit 1
fi
if [ "$(sysctl -n kern.ostype)" != "NextBSD" ]; then
    echo "install-nextbsd.sh is for NextBSD only." >&2
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
BASE_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
FREEBSD_PKG="sh $SCRIPT_DIR/nextbsd-freebsd-pkg.sh"
ARCH=$(pkg config ABI)
ARCH=${ARCH##*:}

# The NextBSD images ship a root file system of about 2 GB however big the
# disk is, and Gershwin with its dependencies and sources needs well over 10 GB.
# Grow every partition that holds / into the free space behind it, outermost
# first (MBR slice before the BSD partition inside it), then grow UFS online.
MIN_FREE_KB=$((12 * 1024 * 1024))

# Prints "<geom> <index>" for the partition provider $1, nothing if $1 is a disk.
partition_of() {
    gpart list | awk -v p="$1" '
        /^Geom name:/ { geom = $3 }
        /^[0-9]+\. Name:/ { name = $3 }
        /^ *index:/ && name == p { print geom, $2; exit }'
}

grow_partition() {
    _part=$(partition_of "$1")
    [ -n "$_part" ] || return 0
    set -- $_part
    grow_partition "$1"
    # gpart refuses to resize a partition that already ends at the last free
    # block, so only resize when free space follows it.
    if gpart show "$1" | awk -v i="$2" '
            BEGIN { r = 1 }
            found && !next_seen { next_seen = 1; if (/- free -/) r = 0 }
            $3 == i { found = 1 }
            END { exit r }'; then
        echo "==> Growing partition $2 of $1"
        gpart resize -i "$2" "$1"
    fi
}

grow_root() {
    _dev=$(df / | awk 'NR == 2 { sub("^/dev/", "", $1); print $1 }')
    case "$_dev" in
        ufsid/*|gpt/*|gptid/*|label/*|ufs/*)
            _dev=$(glabel status -s | awk -v l="$_dev" '$1 == l { print $3 }')
            ;;
    esac
    if [ -z "$_dev" ]; then
        echo "Cannot find the device that holds /." >&2
        exit 1
    fi
    grow_partition "$_dev"
    echo "==> Growing the root file system"
    growfs -y /
}

if [ "$(df -k / | awk 'NR == 2 { print $4 }')" -lt "$MIN_FREE_KB" ]; then
    grow_root
fi
if [ "$(df -k / | awk 'NR == 2 { print $4 }')" -lt "$MIN_FREE_KB" ]; then
    echo "Less than $((MIN_FREE_KB / 1024 / 1024)) GB free on / even after growing it." >&2
    exit 1
fi

# git, clang and gmake from NextBSD itself; checkout.sh needs git before
# bootstrap.sh has installed anything from FreeBSD.
echo "==> Installing NextBSD-toolchain"
pkg update
pkg install -y NextBSD-toolchain

# What the desktop needs at run time but the build does not: the X server the
# login window starts, and dbus for the global menu and the FileManager1 service
# (README "Optional libraries"; libsquashfs is in the build requirements).
DESKTOP_PACKAGES="dbus xlibre-server xlibre-xf86-input-evdev
    xlibre-xf86-input-keyboard xlibre-xf86-input-mouse xlibre-xf86-input-libinput
    xlibre-xf86-video-scfb mesa-dri setxkbmap xset xinput xdotool"
case "$ARCH" in
    amd64)
        DESKTOP_PACKAGES="$DESKTOP_PACKAGES xlibre-xf86-video-vesa xlibre-xf86-input-vmmouse"
        ;;
esac
echo "==> Installing desktop runtime packages from FreeBSD"
$FREEBSD_PKG install -y $DESKTOP_PACKAGES

# The clone and Library/Sources may belong to another user than root, and git
# refuses to work in them then ("dubious ownership"). Allowed for the git runs
# of this build only, via environment, without touching any git config file.
export GIT_CONFIG_COUNT=1
export GIT_CONFIG_KEY_0=safe.directory
export GIT_CONFIG_VALUE_0='*'

echo "==> Building and installing Gershwin into /System"
cd "$BASE_DIR"
make install

for f in /System/Library/Scripts/LoginWindow.sh /System/Library/Tools/gdomap \
         /usr/local/bin/X /usr/local/bin/dbus-daemon; do
    if [ ! -x "$f" ]; then
        echo "$f is missing after the build." >&2
        exit 1
    fi
done

# The launchd jobs are kept with the NextBSD image build, not in this
# repository, so they are taken from there to stay identical to the image.
echo "==> Installing the launchd jobs of the Gershwin NextBSD image"
OVERLAY_TMP=$(mktemp -d /var/tmp/gershwin-desktop.XXXXXX)
trap 'rm -rf "$OVERLAY_TMP"' EXIT
git clone -q --depth 1 --filter=blob:none --sparse \
    https://github.com/gershwin-desktop/gershwin-desktop.git "$OVERLAY_TMP"
git -C "$OVERLAY_TMP" sparse-checkout set targets/nextbsd/overlays
JOBS_SRC="$OVERLAY_TMP/targets/nextbsd/overlays/System/Library/LaunchDaemons"
if ! ls "$JOBS_SRC"/*.plist >/dev/null 2>&1; then
    echo "No launchd jobs found in gershwin-desktop targets/nextbsd/overlays." >&2
    exit 1
fi
for plist in "$JOBS_SRC"/*.plist; do
    job=$(basename "$plist")
    # alsa-seq-server needs cuse(3), which monolithic NextBSD kernels may lack
    # (nextbsd/nextbsd-kernel#231); launchd would restart it forever.
    if [ "$job" = "io.github.gershwin-desktop.alsa-seq-server.plist" ] \
       && [ ! -c /dev/cuse ]; then
        echo "Skipping $job: this kernel has no cuse device."
        continue
    fi
    install -o root -g wheel -m 0644 "$plist" "/System/Library/LaunchDaemons/$job"
done

echo "==> Preparing the D-Bus system bus"
mkdir -p /var/run/dbus
/usr/local/bin/dbus-uuidgen --ensure

# loginwindow authenticates against DirectoryServices; dscli init creates the
# local node (/Local) and /Volumes. dscli is on PATH only with GNUstep.sh.
echo "==> Initializing DirectoryServices"
. /System/Library/Makefiles/GNUstep.sh
dscli init

echo
echo "Gershwin is installed. Reboot to start the login window."
