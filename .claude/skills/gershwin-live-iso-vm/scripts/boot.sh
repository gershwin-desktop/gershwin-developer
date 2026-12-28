#!/bin/sh
# Boot a Gershwin Live ISO with a persistence disk, daemonized so it survives
# the calling session. Needs vmlinuz, initrd.img and persist.img next to it
# (setup.sh).   ISO=/path/to.iso sh boot.sh
: "${ISO:?set ISO to the Live ISO}"
cd "$(dirname "$0")" || exit 1
rm -f monitor.sock
exec qemu-system-x86_64 -enable-kvm -cpu host -m "${VM_MEMORY:-4096}" -smp "${VM_CPUS:-4}" \
  -cdrom "$ISO" -kernel vmlinuz -initrd initrd.img -append "boot=live persistence" \
  -drive file=persist.img,format=raw,if=virtio \
  -nic user,model=virtio-net-pci,hostfwd=tcp:127.0.0.1:"${SSH_PORT:-2222}"-:22 \
  -vnc 127.0.0.1:"${VNC_DISPLAY:-5}" \
  -monitor unix:"$PWD"/monitor.sock,server,nowait -serial file:"$PWD"/serial.log \
  -name gershwin-test -daemonize -pidfile "$PWD"/qemu.pid
