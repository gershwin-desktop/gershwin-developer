#!/bin/sh
# One VM run: boot, switch the second head on through VNC, let the guest
# run ev/test.sh, wait for power off.
V=$(cd "$(dirname "$0")" && pwd)
# flat layout: this directory holds guest.sh, xorg-ms.conf, test.sh (your
# test, see test-sample.sh), shotd.py, rfb_setsize.py and initrd.gz
# (build-initrd.sh); ev/ is the 9p share the guest writes its evidence to.
mkdir -p $V/ev/out
cp $V/guest.sh $V/xorg-ms.conf $V/test.sh $V/ev/ || exit 1
rm -f $V/ev/go $V/ev/req-* $V/ev/ack-*
W=${W:-3840}; H=${H:-2160}; W2=${W2:-1920}; H2=${H2:-1080}
qemu-system-x86_64 -enable-kvm -cpu host -m 6144 -smp 4 \
  -kernel /boot/vmlinuz-$(uname -r) -initrd $V/initrd.gz \
  -append "console=ttyS0 quiet panic=-1" -no-reboot \
  -virtfs local,path=/,mount_tag=hostroot,security_model=none,readonly=on \
  -virtfs local,path=$V/ev,mount_tag=evidence,security_model=none \
  -device virtio-gpu-pci,id=gpu0,max_outputs=2,xres=$W,yres=$H,max_hostmem=2147483648 \
  -vga none -display none \
  -vnc 127.0.0.1:61,id=v0,display=gpu0,head=0 -vnc 127.0.0.1:62,id=v1,display=gpu0,head=1 \
  -monitor unix:$V/monitor.sock,server,nowait -serial file:$V/serial.log \
  -name host-randr-vm -pidfile $V/qemu.pid &
QP=$!
python3 -I $V/shotd.py $V/ev $V/monitor.sock $V/qemu.pid > $V/ev/out-shotd.log 2>&1 &
python3 -I $V/rfb_setsize.py 127.0.0.1 5962 $W2 $H2 3 > $V/ev/out-rfb.log 2>&1
touch $V/ev/go
wait $QP
