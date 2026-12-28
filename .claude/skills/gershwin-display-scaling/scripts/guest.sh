#!/bin/sh
# Runs inside the VM as PID 1: a private Xorg on virtio-gpu (modesetting), then
# the test in /mnt/ev/test.sh, then power off.  Output lands in /mnt/ev.
export PATH=/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin
mount -t proc proc /proc; mount -t sysfs sys /sys
# GNUstep uses the passwd home of root, which the read-only host root
# cannot provide (0700 on the host).
mount -t tmpfs tmpfs /root
mount -t tmpfs tmpfs /run; mount -t tmpfs tmpfs /tmp; mount -t tmpfs tmpfs /var/log
mkdir -p /dev/pts /dev/shm; mount -t devpts devpts /dev/pts; mount -t tmpfs tmpfs /dev/shm
rm -f /etc/ld.so.preload 2>/dev/null
export L=/mnt/ev/out; mkdir -p $L
{
  echo "guest up: $(uname -r)"
  # The host switches the second head on before the driver probes it.
  for i in $(seq 1 100); do [ -e /mnt/ev/go ] && break; sleep 0.1; done
  modprobe virtio_gpu && echo "virtio_gpu loaded"
  sleep 1; ls -la /dev/dri
  /usr/lib/xorg/Xorg :5 -config /mnt/ev/xorg-ms.conf -logfile $L/Xorg.log -nolisten tcp -ac -noreset &
  for i in $(seq 1 50); do [ -e /tmp/.X11-unix/X5 ] && break; sleep 0.2; done
  export DISPLAY=:5
  sh /mnt/ev/test.sh
} > $L/guest.log 2>&1
sync
echo o > /proc/sysrq-trigger
poweroff -f
