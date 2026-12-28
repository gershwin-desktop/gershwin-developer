#!/bin/sh
# One-time setup in the current directory: kernel and initrd out of the ISO,
# and an empty persistence disk.   ISO=/path/to.iso sh setup.sh
set -e
: "${ISO:?set ISO to the Live ISO}"
# An existing disk holds the state of earlier tests.
[ -e persist.img ] && { echo "persist.img exists; move it away first" >&2; exit 1; }
xorriso -osirrox on -indev "$ISO" -extract /live/vmlinuz vmlinuz -extract /live/initrd.img initrd.img
mkdir pdir && echo "/ union" > pdir/persistence.conf
truncate -s 1G persist.img
mkfs.ext4 -q -L persistence -d pdir persist.img
rm -r pdir
echo "ready: vmlinuz initrd.img persist.img"
