# gershwin-developer

This builds and installs the Gershwin desktop from source, for advanced users and developers only.

If you just want to use Gershwin, you might prefer to download a ready-made ISO or image file from [gershwin-desktop](https://github.com/gershwin-desktop) instead.

This is mainly tested on NextBSD and Devuan; for other distributions see [OSSupport](Library/OSSupport).

## What you need

* Administrator (root) access
* Git
* An internet connection

Run the commands below as root.

## Install

**main** is the regular version:

```
git clone https://github.com/gershwin-desktop/gershwin-developer.git /Developer
cd /Developer && make install BRANCH=main
```

**dev** has the newest work and may break:

```
git clone -b dev https://github.com/gershwin-desktop/gershwin-developer.git /Developer
cd /Developer && make install BRANCH=dev
```

If `/Developer` already exists, skip the clone: run `cd /Developer && git switch main` (or `dev`), then the `make install` line.

## Prepare the system

After the first install, run this once so that the desktop works properly. It gives users and programs the permissions and system settings that the desktop needs:

```
sh /System/Library/Scripts/SystemPrepare.sh
```

If it ran properly, the Gershwin login window appears automatically after a restart. The script does not cover every system yet.

## Update

Run the `make install` line again.

## Rebuild one part

After a full install, you can rebuild a single part, for example the file manager:

```
cd /Developer && make workspace
```

## Uninstall

This removes Gershwin from `/System`:

```
cd /Developer && make uninstall
```

## More

See [README-more.md](README-more.md) for more details.
