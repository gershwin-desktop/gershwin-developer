---
name: zfs-throwaway-pool-tests
description: Use when code that creates, mounts, checks, repairs, ejects or destroys ZFS pools (Disk Utility, installers, backup or snapshot tools) has to be tested for real on Linux, FreeBSD or NextBSD without touching a real disk - pools named dutest* on files attached as loop or md devices, as an ordinary user with sudo. Covers setup and guarded cleanup, recorded zpool output as fixtures, what differs between the systems (labels readable only by root, lsblk, parsing zpool import), and the ZFS traps found - zpool create refusing a non-empty mount folder, the NextBSD zfs self-deadlock when one command moves several mounts, export and "last used by another system", scrub on an ejected pool with import -N. Also for testing mount and eject of a removable disk on Linux without the desktop noticing - a scsi_debug disk in a private mount namespace. And for testing code that erases, partitions, restores or clones disks with any file system - what to compare after a copy, larger and smaller destinations, old signatures, identifiers, compressed and damaged images, and why udev and an automounter make writes to a disk fail now and then.
---

# Test ZFS code on throwaway pools

Worked example: `gershwin-components/DiskUtility/Tests/TestLiveZFS.m` (real
pools), `Tests/TestZFS.m` (recorded output), design in
`DiskUtility/Documentation/ZFS.md`.

## Rules

- Only devices the test attached itself, only pools whose name starts with
  `dutest`. Before destroying, check both: the name, and that every disk of the
  pool is one of ours.
- Look first: `zpool list`, `losetup -a` or `mdconfig -l` (needs root). Devices
  that were there before are not ours (a live system may run from md0).
- Look again afterwards. Never export, scrub or import a pool of the user's
  to try something out; looking at it is fine (`zpool import` without a name,
  `lsblk -f`).
- On NextBSD use `sudo -A` with stdin from `/dev/null`; do not reboot and do not
  restart diskarbitrationd.

## Setup

320 MB sparse files are enough (a device needs at least 64 MB).

```sh
truncate -s 320M "$DIR/dutest-0.img"
sudo losetup -fP --show "$DIR/dutest-0.img"     # Linux, prints /dev/loopN
sudo mdconfig -a -t vnode -f "$DIR/dutest-0.img" # BSD, prints mdN
```

Cleanup: `zpool destroy`, then `losetup -d` or `mdconfig -d -u mdN`, then the
files. On Linux run `udevadm settle` before reading `lsblk` again, or new
labels are missing.

Programs hide loop and md devices from users, so the test hands the code a
backend that lists only the test disks.

## What to cover

Single disk, mirror, RAID-Z, spare; encrypted; snapshot and rollback; replace
and offline; send and receive; eject and mount. Do each of these from EVERY row
a user can select: the pool, its partition, the whole disk, mounted AND ejected.
The gap users hit first was the partition of an ejected pool, which offered
nothing, while every test used the pool row.

To get a checksum error to repair, write junk into the middle of one side of a
mirror with `dd conv=notrunc`, never near the ends: the labels are there.

## Traps

- `zpool create` refuses a mount folder that is not empty; mounting over a
  folder in use hides what is in it. Choose a free folder first.
- NextBSD: one `zfs` command that moves two or more mounted volumes (rename,
  changing an inherited mount point) never returns: libzfs locks
  `/var/run/mountd.pid` against itself. Unmount them one by one before it.
- Names, sizes and labels of an ejected pool: on Linux everybody may read them
  (`lsblk -P -o FSTYPE,UUID,LABEL`, type `zfs_member`, UUID is the pool guid).
  On the BSDs only root can (`zdb -l`, `zpool import -d NODE`).
- Import by guid and with `-d` for the known disks: names can repeat, and a scan
  of everything is slow and misses some kinds of devices.
- "last used by another system" needs `-f`. Ask the user every time.
- A scrub needs an imported pool. To check an ejected one: `import -N` (mounts
  nothing), scrub, export, so it is left as it was found.
- A finished resilver replaces the scrub result in `zpool status`; it is not
  a check of all data.
- Exit status of `zpool status` is 0 for a damaged pool; read the text.
- `LC_ALL=C` for everything that is parsed, `-H -p` where it exists.

## Recorded output

- Keep the output of each system as fixture files, BSD ones separately.
- Do not name them `*.txt` or `*.log`: `.gitignore` may drop them and CI then
  fails on files that exist on your disk. Check with
  `git check-ignore -v Tests/Fixtures/ZFS/*`.
- A test runner must fail when a tool exits with an error, not only when a line
  says "Failed": a missing fixture ends the tool early, with every line before
  it "Passed". Compare the number of passed checks between systems.

## Do not disturb the desktop

Filer warns "Volume Removed Unexpectedly" about every volume that vanishes
unannounced, test pools included. Post `NSWorkspaceWillUnmountNotification`
(userInfo `NSDevicePath` = mount point) BEFORE the unmount; Filer then expects
it for 30 seconds. A Foundation-only tool posts on
`NSDistributedNotificationCenter` with the object `@"GSWorkspaceNotification"`.
Renaming a mounted volume or destroying its pool removes its folder too, so
unmount with an announcement first; never clean up with `zpool destroy` alone.

## A removable disk nobody sees (Linux)

Loop devices count as disc images, so code that ejects a DISK needs a real
`/dev/sdX`. `scsi_debug` makes one in memory, and in a private mount namespace
Filer sees none of its mounts, so there is nothing to announce. Worked example:
ejecting pools in gershwin-filer `Platform/GWVolumes.m`.

```sh
ls /sys/block | sort > "$S/before"
sudo modprobe scsi_debug dev_size_mb=300 removable=1; sleep 3
D=$(ls /sys/block | sort | comm -13 "$S/before" - | grep '^sd')
# Never write without this check: a real disk may have been plugged in.
[ "$(cat /sys/block/$D/device/model | xargs)" = scsi_debug ] || exit 1
sudo timeout 60 unshare -m sh -c "
mount --make-rprivate /
printf 'label: gpt\\n,140M\\n,\\n' | sfdisk -q /dev/$D; udevadm settle
mount -t tmpfs t /Volumes
zpool create -f -m /Volumes/dutestA dutestA /dev/${D}1
zfs create dutestA/Films
zpool create -f -m none dutestB /dev/${D}2
sudo -u $USER env HOME=$HOME $S/program-under-test /Volumes/dutestA
zpool list -H -o name"
sudo modprobe -r scsi_debug
```

- The tmpfs on `/Volumes` keeps the mount folders off the real disk.
- Only mounts are private. Pools are global: after a failed run they are still
  imported, and `modprobe -r` says "in use". Look at `zpool list`, export the
  `dutest*` ones by name, then remove the module.
- Run the program as the user, not as root, or the password route is untested.
- Cover the case of a volume inside the pool and of a second pool without any
  mount: both were bugs (the outer volume was unmounted first and was busy; the
  unmounted pool stayed in use after the eject).
- Partitions under 64 MB are refused, hence 300 MB in two halves.
- To read the disks of a pool: `zpool list -vHPL`, no root needed. Groups such
  as `mirror-0` are listed there too, so take only names that begin with `/`.

## Erase, restore and clone on throwaway disks (Linux)

Worked example: `gershwin-components/DiskUtility/Tests/TestLiveRestore.m`. It
runs in seconds on two sparse files (128 MB source, 200 MB destination).

Run it twice: between loop disks, and with a `scsi_debug` disk as the
destination, this time WITHOUT a private mount namespace. An automounter (devmon)
leaves loop disks alone but takes removable ones, so only the second run finds
the races below. Repeat it: they do not show every time.

What to check:

- Refusals come before the first write: `sha256sum` of the destination is the
  same after a source that is too large, a disk copied onto its own partition
  and an image that is cut off.
- A larger destination: `sfdisk -V` says "No errors detected". After a plain
  copy the second GUID table is in the middle of the disk;
  `sfdisk --relocate gpt-bak-std DISK` moves it (`gpart recover` on FreeBSD).
- Compare only as many bytes as were copied. Reading the destination to its end
  into something that stops earlier hangs, and only with a larger disk.
- Exact copy: PTUUID, UUID and PART_ENTRY_UUID of every node (`blkid -p`) equal
  those of the source. Copy with new identifiers: none is equal, and `fsck -n`
  of every file system and a file put there before are still fine.
- ISO images with a partition table: written byte for byte (`cmp -n`), never
  "repaired".
- Old signatures: put a RAID mark (`mdadm --metadata=1.0`), a pool or an ISO
  there first. They sit at the start AND the end of the disk and of each
  partition, and outlive a new partition table.
- Partition types: `blkid -p -o value -s PART_ENTRY_TYPE`. exFAT and NTFS need
  basic data (GUID) or 7 (MBR), or Windows does not show them.

Traps:

- Whenever a program that had a disk open for writing closes it, udev may take
  the nodes of the partitions away and make them again. The next command then
  fails with "No such file or directory", or "in use" once the automounter was
  faster. Run `udevadm settle` first, and on a failure unmount and try again a
  few times.
- The automounter may mount a fresh copy before it is compared, and mounting
  changes ext4. Unmount before comparing or checking.
- `modprobe -r scsi_debug` says "in use" for the same reason: settle, unmount
  what is on that disk, try again.
- To read an unmounted ext4 volume use `debugfs -R 'cat /file' NODE`, to write
  one `debugfs -w -R 'write FILE NAME' NODE`: nothing gets mounted.
- Run the test as the user with `SUDO_ASKPASS` set, as the application does.
- NTFS needs `mkntfs` from ntfs-3g. Without it, say that NTFS is untested.
