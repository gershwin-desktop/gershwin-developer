#!/bin/bash
#
# Copyright (c) 2026 Simon Peter
#
# SPDX-License-Identifier: BSD-2-Clause
#
# Setup script for a Claude Code cloud environment (Ubuntu 24.04 VM, run as
# root before the session starts). Paste into the environment's setup script:
#
#   curl -fsSL https://raw.githubusercontent.com/gershwin-desktop/gershwin-developer/dev/Library/Scripts/cloud-setup.sh | bash
#
# The VM is not Debian, so the Gershwin binaries cannot run on it directly.
# Instead the root filesystem of the newest Debian dev live ISO is unpacked to
# /gershwin and used as a chroot: it already holds the built /System and the
# /Developer source tree, so a session starts with a complete build
# environment and only rebuilds what it changes. The environment cache
# snapshots /gershwin, so this runs again only when the snapshot expires
# (about two days) or this script changes, which also picks up a newer ISO.
#
# Usage of the result: Library/Documentation/CloudBuild.md

set -euo pipefail

ROOT=/gershwin
RELEASE_API=https://api.github.com/repos/gershwin-desktop/gershwin-desktop/releases/tags/debian-dev
WORK=/var/tmp/gershwin-iso

export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq squashfs-tools xorriso curl jq >/dev/null

iso_url=$(curl -fsSL "$RELEASE_API" | jq -r '[.assets[] | select(.name | endswith(".iso"))] | sort_by(.updated_at) | last | .browser_download_url')
if [ -z "$iso_url" ] || [ "$iso_url" = "null" ]; then
  echo "No ISO found on the debian-dev release" >&2
  exit 1
fi
iso_name=${iso_url##*/}
echo "Using $iso_name"

rm -rf "$WORK" "$ROOT"
mkdir -p "$WORK"
curl -fL --retry 3 -o "$WORK/$iso_name" "$iso_url"
xorriso -osirrox on -indev "$WORK/$iso_name" -extract /live/filesystem.squashfs "$WORK/filesystem.squashfs" >/dev/null 2>&1
rm "$WORK/$iso_name"
unsquashfs -q -n -d "$ROOT" "$WORK/filesystem.squashfs"
rm -rf "$WORK"
echo "$iso_name" > "$ROOT/.gershwin-iso"
# The live system also installs from its own medium, which is not there; apt-get
# update would fail for it.
sed -i '\|file:/run/live/medium|d' "$ROOT/etc/apt/sources.list"

cat > /usr/local/bin/gershwin <<'EOF'
#!/bin/bash
# Runs a command as root inside the Gershwin chroot with the GNUstep
# environment loaded. Mounts do not survive a VM pause or a restore from the
# environment cache, so they are (re)made on every call.
set -euo pipefail
ROOT=/gershwin
for m in proc sys dev dev/pts; do
  if ! mountpoint -q "$ROOT/$m"; then
    case $m in
      proc) mount -t proc proc "$ROOT/proc" ;;
      # Where mounts are shared, as systemd makes them, unmounting the copy
      # below would unmount the original as well ("target is busy").
      *) mount --rbind "/$m" "$ROOT/$m" && mount --make-rslave "$ROOT/$m" ;;
    esac
  fi
done
# The cloud VM reaches the internet through a TLS-inspecting proxy, so the
# chroot must trust the VM's CA bundle and resolve names like the VM.
if ! mountpoint -q "$ROOT/etc/ssl/certs"; then
  mount --bind /etc/ssl/certs "$ROOT/etc/ssl/certs"
fi
cp -L /etc/resolv.conf "$ROOT/etc/resolv.conf"
cd_to=${GERSHWIN_CWD:-/Developer}
exec chroot "$ROOT" /usr/bin/env -i \
  HOME=/root TERM="${TERM:-dumb}" PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
  HTTP_PROXY="${HTTP_PROXY:-}" HTTPS_PROXY="${HTTPS_PROXY:-}" NO_PROXY="${NO_PROXY:-}" \
  http_proxy="${http_proxy:-}" https_proxy="${https_proxy:-}" no_proxy="${no_proxy:-}" \
  /bin/bash -c ". /System/Library/Makefiles/GNUstep.sh && cd \"$cd_to\" && $(printf '%q ' "$@")"
EOF
chmod 755 /usr/local/bin/gershwin

# The ISO's tree is a shallow checkout of pinned commits; move every repository
# that has a dev branch onto it, since dev is where all work happens.
git -C "$ROOT/Developer" fetch -q --depth 1 origin +refs/heads/dev:refs/remotes/origin/dev
git -C "$ROOT/Developer" checkout -q -B dev --track origin/dev
gershwin env SHALLOW=1 PINNED=1 BRANCH=dev ./Library/Scripts/checkout.sh
# Leave no mounts behind in the filesystem the environment cache snapshots.
umount -R "$ROOT/etc/ssl/certs" "$ROOT/dev" "$ROOT/sys" "$ROOT/proc"

echo "Gershwin chroot ready: $(cat "$ROOT/.gershwin-iso")"
