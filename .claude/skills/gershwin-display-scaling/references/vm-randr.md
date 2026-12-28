# RandR transforms in QEMU

Dummy, Xvfb and Xephyr cannot do CRTC transforms (`RRSetCrtcTransform`), and
the only DRM device drives the real desktop. A VM booting the host's kernel
with the host root read-only (9p, under a tmpfs overlay) gives a private
modesetting device and runs host builds without installing. Needs `/dev/kvm`,
`qemu-system-x86_64`, busybox, xz, cpio; written for a Debian-style Linux host.
`run.sh` gives the VM 6 GB: check `free -m` first.

## Files (scripts/)

| File | Role |
|---|---|
| `build-initrd.sh OUT` | initrd with busybox, netfs/9pnet/9p/overlay modules of `uname -r`, `initrd-init` as /init |
| `initrd-init` | mounts host `/` read-only, tmpfs overlay, evidence share `/mnt/ev` |
| `guest.sh` | PID 1: tmpfs on /root /run /tmp /var/log, waits for `ev/go`, loads virtio_gpu, Xorg `:5`, runs `ev/test.sh`, powers off |
| `xorg-ms.conf` | modesetting, no acceleration, `Virtual 8192 8192` |
| `run.sh` | one run (~1 min): QEMU, shotd, rfb_setsize |
| `rfb_setsize.py` | VNC SetDesktopSize on head 1, which "connects" the second monitor |
| `shotd.py` | guest touches `ev/req-NAME`, host dumps both heads to `ev/out/NAME-head{0,1}.ppm`, writes `ev/ack-NAME` |
| `test-sample.sh` | example test: looks-like steps, grid images, pointer edges, save/apply, pane captures |

## Run

```sh
V=$HOME/randr-vm; mkdir -p $V; cp scripts/* $V/
sh $V/build-initrd.sh $V
cp $V/test-sample.sh $V/test.sh       # edit: WT and steps
sh $V/run.sh
ls $V/ev/out                          # guest.log, Xorg.log, captures
```

QEMU essentials: `-kernel /boot/vmlinuz-$(uname -r)`,
`-virtfs local,path=/,mount_tag=hostroot,security_model=none,readonly=on`,
`-device virtio-gpu-pci,max_outputs=2`, two `-vnc` servers (`head=N`),
`-monitor` unix socket for `screendump FILE gpu0 HEAD`, `-vga none`. Head 0 is
3840x2160 (Virtual-1), head 1 1920x1080 (Virtual-2); env `W H W2 H2` change
them.

## Checks in the guest

- `xrandr --verbose | grep -A2 Transform`.
- Head dumps are the evidence: `xwd -root` is NOT what the panel scans out with
  a transform. Draw a full-root grid with a size label
  (`display -window root grid.png`), `shot`, view head dumps: scaled heads show
  it zoomed, a wrong framebuffer shows a cut.
- `xdotool mousemove` past edges, then `getmouselocation`: the server clamps to
  the scaled areas.
- Run the app with `-GSScaleFactor 2 -GSTheme GNUstep` (Eau hangs on a display
  without its services).
- For auto-reverting confirmations sleep past the timeout and shoot again.

## Pitfalls

- Load `virtio_gpu` only after the second head was requested (`ev/go`), or one
  output is probed.
- Modules may be `.ko.xz` (decompressed by the build script); a new kernel
  needs a new initrd.
- Host root is read-only: write only to `/mnt/ev` or tmpfs (`HOME=/root`);
  build the code under test on the host first.
- The host's `/etc/ld.so.preload` may break the guest (removed in the overlay).
- No D-Bus session, host DISPLAY or network in the guest; add `-nic none` to
  `run.sh` to enforce the latter.
- Kill only your QEMU (`$V/qemu.pid`).
