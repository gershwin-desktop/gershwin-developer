#!/bin/sh
# build-initrd.sh OUTDIR - initrd.gz with busybox, the 9p/overlay modules of
# the running kernel and initrd-init (next to this script) as /init.
# Needs: busybox (dynamic is fine, its libs are copied), xz, cpio.
set -eu
out=${1:?output dir}
here=$(cd "$(dirname "$0")" && pwd)
k=$(uname -r)
w=$out/initrd
mkdir -p "$w"/bin "$w"/m "$w"/lib64 "$w"/lib/x86_64-linux-gnu \
  "$w"/proc "$w"/sys "$w"/dev "$w"/lower "$w"/upper "$w"/new
cp "$(command -v busybox)" "$w/bin/busybox"
# order matters in the init script: netfs, 9pnet, 9pnet_virtio, 9p, overlay
for m in netfs:fs/netfs 9pnet:net/9p 9pnet_virtio:net/9p 9p:fs/9p overlay:fs/overlayfs; do
  n=${m%%:*}; d=${m#*:}
  f=/lib/modules/$k/kernel/$d/$n.ko
  if [ -e "$f.xz" ]; then xz -dc "$f.xz" > "$w/m/$n.ko"
  elif [ -e "$f" ]; then cp "$f" "$w/m/$n.ko"
  else echo "module $n not found for $k" >&2; exit 1; fi
done
ldd "$w/bin/busybox" | awk '$3 ~ /^\// { print $3 } $1 ~ /^\/lib64\/ld-linux/ { print $1 }' | while read -r l; do
  case $l in /lib64/*) cp "$l" "$w/lib64/";; *) cp "$l" "$w/lib/x86_64-linux-gnu/";; esac
done
cp "$here/initrd-init" "$w/init"; chmod +x "$w/init"
( cd "$w" && find . | cpio -o -H newc 2>/dev/null | gzip -9 > "$out/initrd.gz" )
echo "$out/initrd.gz"
