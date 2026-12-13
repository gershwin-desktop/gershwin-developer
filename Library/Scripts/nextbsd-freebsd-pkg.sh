#!/bin/sh
#
# Copyright (c) 2026 Simon Peter
#
# SPDX-License-Identifier: BSD-2-Clause
#
# Run a pkg subcommand against FreeBSD's package repository on NextBSD:
#   nextbsd-freebsd-pkg.sh install -y <packages...>
#
# NextBSD's own repository carries only the OS (nextbsd/nextbsd#545), so
# Gershwin's dependencies come from FreeBSD's. NextBSD's pkg only accepts
# packages for the NextBSD:<major>:<arch> ABI, so FreeBSD's ABI is set for
# this one pkg run only; pinning it system-wide would hide NextBSD's packages
# from "pkg upgrade". For the same reason the FreeBSD repository is configured
# disabled and only ever named with -r, which also keeps pkg itself coming from
# NextBSD's repository. This mirrors what the NextBSD image build does
# (gershwin-desktop targets/nextbsd/build.sh).
set -e

if [ "$(sysctl -n kern.ostype)" != "NextBSD" ]; then
    echo "nextbsd-freebsd-pkg.sh: not running on NextBSD" >&2
    exit 1
fi
if [ "$#" -lt 1 ]; then
    echo "usage: nextbsd-freebsd-pkg.sh <pkg subcommand> [args...]" >&2
    exit 1
fi

ARCH=$(pkg config ABI)
ARCH=${ARCH##*:}
# NextBSD's base is FreeBSD's userland (freebsd-compat), so its packages must
# be built for that FreeBSD release: 15.1-RELEASE-p7 -> ABI 15, OSVERSION 1501000.
FREEBSD_RELEASE=$(freebsd-version -u)
FREEBSD_RELEASE=${FREEBSD_RELEASE%%-*}
FREEBSD_MAJOR=${FREEBSD_RELEASE%%.*}
FREEBSD_MINOR=${FREEBSD_RELEASE#*.}
OSVERSION=$((FREEBSD_MAJOR * 100000 + FREEBSD_MINOR * 1000))

# NextBSD ships no FreeBSD keys, so FreeBSD's published repository key is kept
# here (identical to freebsd-src share/keys/pkg/trusted/pkg.freebsd.org.2013102301)
# and the catalogue stays signature-checked.
KEYS_DIR=/usr/local/share/keys/pkg
REPO_CONF=/usr/local/etc/pkg/repos/FreeBSD.conf
mkdir -p "$KEYS_DIR/trusted" "$KEYS_DIR/revoked" "$(dirname "$REPO_CONF")"
cat > "$KEYS_DIR/trusted/pkg.freebsd.org.2013102301" <<EOF
function: "sha256"
fingerprint: "b0170035af3acc5f3f3ae1859dc717101b4e6c1d0a794ad554928ca0cbb2f438"
EOF
cat > "$REPO_CONF" <<EOF
# Written by gershwin-developer Library/Scripts/nextbsd-freebsd-pkg.sh.
# Disabled on purpose: only used through that script, with FreeBSD's ABI.
FreeBSD: {
  url: "pkg+https://pkg.FreeBSD.org/FreeBSD:${FREEBSD_MAJOR}:${ARCH}/latest",
  mirror_type: "srv",
  signature_type: "fingerprints",
  fingerprints: "${KEYS_DIR}",
  enabled: no
}
EOF

SUBCOMMAND=$1
shift
exec env ABI="FreeBSD:${FREEBSD_MAJOR}:${ARCH}" OSVERSION="$OSVERSION" \
    IGNORE_OSVERSION=yes pkg "$SUBCOMMAND" -r FreeBSD "$@"
