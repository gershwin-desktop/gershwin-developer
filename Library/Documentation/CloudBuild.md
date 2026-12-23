# Building in a cloud VM

`Library/Scripts/cloud-setup.sh` prepares an Ubuntu 24.04 x86_64 VM for
building Gershwin. It unpacks the root filesystem of the newest Debian dev live
ISO to `/gershwin`, moves its source tree to the `dev` branches and installs the
`gershwin` command, which runs a command as root inside that chroot with the
GNUstep environment loaded. Run it as root:

```
curl -fsSL https://raw.githubusercontent.com/gershwin-desktop/gershwin-developer/dev/Library/Scripts/cloud-setup.sh | bash
```

## Layout

* `/gershwin/Developer` is the source tree, with the repositories in
  `/gershwin/Developer/Library/Sources`. Inside the chroot it is `/Developer`.
* `/gershwin/System` holds the binaries of the live ISO. They may be slightly
  older than the sources; rebuild and install what you need.

## Usage

Edit files and run git on the VM side:

```
git -C /gershwin/Developer/Library/Sources/gershwin-workspace status
```

Build and run inside the chroot. `GERSHWIN_CWD` sets the directory, as seen
from inside, and defaults to `/Developer`:

```
GERSHWIN_CWD=/Developer/Library/Sources/gershwin-workspace gershwin make -j4
```

Update the tree to the newest `dev`:

```
gershwin env SHALLOW=1 BRANCH=dev ./Library/Scripts/checkout.sh
```

The VM's filesystem is lost when the VM is reclaimed, so work that is not
pushed is lost with it.
