# Builds under test

Test from the build tree while iterating; install once at the end.

## Uninstalled binaries in a slot

A WM, Menu or Workspace from any worktree runs straight from it if the test
user can read the tree. Wait until the session's own copy runs, kill only
that, start yours:

```sh
sudo pkill -u $U -x Menu; sleep 2
sudo -u $U env DISPLAY=:$N HOME=/home/$U GNUSTEP_USER_ROOT=/home/$U/.GNUstep \
  FONTCONFIG_FILE=/System/Library/Preferences/fonts.conf \
  sh -c '. /System/Library/Makefiles/GNUstep.sh; cd /tmp; \
         <tree>/Menu/Menu.app/Menu >/tmp/uitest'$N'_mymenu.log 2>&1 &'
pgrep -u $U -ax Menu     # exactly one, the build tree path
```

- The built WindowManager exits at once on a bare Xvfb: swap it into a running
  `uitest-session.sh` slot.
- Launching the installed app with `openapp` replaces your swapped-in build
  (single instance): start yours again.
- Before blaming the branch, check the installed component supports what you
  expect: `strings <binary> | grep -c <selector>`.
- Global shortcuts grabbed by Menu fire with `xdotool key ...`; confirm in its
  log.

### Libraries: the installed copy wins by default

`GNUstep.sh` puts `/System/Library/Libraries` in `LD_LIBRARY_PATH`, which
beats `DT_RUNPATH` (only `DT_RPATH`, `-Wl,--disable-new-dtags`, wins). An
uninstalled app therefore loads the INSTALLED framework and your fix never
runs. Prepend the tree's library directory and prove it:

```sh
LD_LIBRARY_PATH=<tree>/FSNode/FSNode.framework/Versions/1:$LD_LIBRARY_PATH
sudo grep -o "/[^ ]*libFSNode[^ ]*" /proc/$PID/maps | sort -u   # ldd only predicts
```

A change in the app binary itself needs `<tree>/.../<App>.app/<App>` started
directly.

### Uninstalled theme

Write the test user's `GSTheme` to the absolute bundle path before starting
the session (`defaults write NSGlobalDomain GSTheme <tree>/My.theme`, or per
app domain). A bundled font goes into the user's `Library/Fonts/<Name>/`,
then `fc-cache -f` as that user. Delete both afterwards.

Switching mid-session: a theme is identified by its last path component, so
writing `<tree>/Eau.theme` while `Eau` is current is a no-op; use one path for
the whole run. Running apps re-read defaults only every 30 seconds; post
`GSThemePreferenceDidChangeNotification` on
`NSDistributedNotificationCenter` from a tiny tool run as the test user.

### Menu with a changed menu extra

Menu loads extras from the `MenuExtras` directory next to Menu.app, then
`Library/MenuExtras` of the System, Local and User domains, skipping an
already loaded identifier, so an uninstalled copy of an installed extra is
never loaded. Either link the extra's classes into a standalone probe, or
mirror the layout around a copy of the app on its own session bus (on the
desktop bus it fights the real Menu for `com.canonical.AppMenu.Registrar`):

```sh
cp -r /System/Library/CoreServices/Applications/Menu.app $S/run/
mkdir $S/run/MenuExtras
cp -r /System/Library/CoreServices/Applications/MenuExtras/*.gsmenuextra $S/run/MenuExtras/
# check where the installed extras really are, then overwrite with the build under test
cp -r <tree>/MenuExtras/X/X.gsmenuextra $S/run/MenuExtras/
ADDR=$(dbus-daemon --session --fork --print-address)
DISPLAY=:<n> DBUS_SESSION_BUS_ADDRESS=$ADDR timeout 40 $S/run/Menu.app/Menu -GSTheme GNUstep
# exit 124 = still alive after 40 s (startup crashes come within seconds)
```

Run this as the test user. `-GSTheme GNUstep` is required: with Eau, Menu and
AppKit tools wait minutes in `_ensureMenuServerConnection` on a display with
no menu server. Kill the private bus and leftover Menu (a stale DO name hangs
the next run). The real Menu ignores SIGTERM; a `*.gsmenuextra.broken`
directory means someone stopped a crash loop by hand.

## Restarting the WindowManager after install

```sh
WMPID=$(pgrep -u $U -x WindowManager) && sudo kill $WMPID && sleep 3
sudo pkill -0 -u $U -x WindowManager && sudo pkill -9 -u $U -x WindowManager
# start it again as above, log to /tmp/uitest<N>_wm.log, verify exactly one
```

- A SIGTERM'd GNUstep desktop process can HANG: the signal handler runs
  AppKit termination, the Eau theme makes a DO call and blocks on the Xlib
  lock the interrupted code holds. Then old and new WM both manage. In new
  code a signal handler only sets a flag or writes a byte to a pipe.
- Do not delete the WM's log while it runs (its fd follows the deleted inode);
  read `/proc/<pid>/fd/1` if you did.

## Never overwrite a loaded library or bundle in place

A running process maps these files. Writing new bytes into the same inode
crashes it later at a random moment (jump to a nonsense address).

- Install as a NEW file: `install -m 755 new path`, or copy to `path.new` and
  `mv -f`.
- gnustep-make installs a library `.so` with a new inode, but copies bundles
  (`.app`, `.prefPane`, `.bundle`, `.theme`, `.gsmenuextra`) INTO the existing
  directory with `tar | tar`. `cp -a`/`cp -r` over a bundle and
  `rsync --inplace` are unsafe too. Compare `ls -i` before and after.
- Safest for bundles: `make install DESTDIR=<stage>`, move the old bundle
  aside, `mv` the new one in; or restart its users right after installing
  (ask first).
- Check who maps it: `sudo grep -l <name> /proc/[0-9]*/maps`. `(deleted)` in
  maps after install is the safe state.

## Install

```sh
make -j2 >build.log 2>&1 || exit 1
grep -ciE "warning|error" build.log
sudo make install GNUSTEP_INSTALLATION_DOMAIN=SYSTEM     # never LOCAL; gmake on BSD
```

- Build as yourself; sudo only for install. A `sudo make` leaves root-owned
  `obj/` and `.app` files that break the next build
  (`sudo find <tree> -user root -exec chown -h $USER: {} +`).
- Some bundles under `/System` are root-owned: `make install` without sudo
  prints "Installing ..." and silently keeps the old binary. Verify with `cmp`.
- A build from a shared tree contains everyone's uncommitted changes: say so.
- An agent permission check may refuse an install to SYSTEM or gdb calls that
  change state on the desktop: ask for explicit approval, do not work around
  it. For a stuck desktop app, restart it rather than poking it from gdb.

## Which build is actually running

Before blaming a change for a regression, prove the binary (it may come from
another branch or worktree installed over yours):

```sh
P=$(pgrep -x WindowManager); readlink /proc/$P/exe; ps -o lstart= -p $P
I=$(readlink /proc/$P/exe); md5sum $I; ls -l $I
find <source roots> -maxdepth 7 -name WindowManager -type f -perm -u+x \
  -newermt "$(date +%F)" | xargs md5sum           # which tree built it
strings $I | grep -c <newSelectorOrIvar>          # contains the change?
```

Check that tree's branch and base
(`git merge-base --is-ancestor <tip> HEAD`) and say whose build it is before
reinstalling over it. `gershwin-session` respawns Workspace, Menu and
WindowManager: after install, kill the pid (only with permission) and check
one new instance runs from the new binary.

Also check the MACHINE for timing symptoms (audio underruns, dropped frames,
deadline flakes): `uptime`, `ps -eo pid,pcpu,etime,args --sort=-pcpu | head`.

## A/B and bisecting

- Build each commit in a detached worktree, never by checking out in a shared
  tree:

```sh
W=$HOME/wm-bisect; git -C <repo> worktree add -q --detach $W <commit>
for c in <old> <new>; do
  (cd $W && git checkout -q $c && cd WindowManager && make -j2 >bisect.log 2>&1)
  chmod -R a+rX $W
  # restart the slot's WM from $W/..., reproduce, label the screenshot with $c
done
git -C <repo> worktree remove --force $W && git -C <repo> worktree prune
```

- Every build shows the bug: look at what it loads at runtime (the theme).
- Start both sides the same way. A hand-started Workspace can behave
  differently from the script-started one (viewer placement off by a menu bar
  height), which is not your change.
- Delete `.DS_Store` files in the test home and the app's plist before a suite
  run: they change where viewers open.

## Reproducing with desktop settings

A bug that will not reproduce in a slot often depends on a default (viewer
type, theme options, scale). Compare
`defaults read NSGlobalDomain | grep -iE "Eau|GSTheme|GSScale"` for both users,
or copy the whole domain plist from
`$HOME/Library/Preferences/<domain>.plist` to the test user's (app stopped,
`chown`; this copies personal data, so only with consent and delete it
afterwards). GNUstep defaults live in `~/Library/Preferences`, not
`~/GNUstep/Defaults`. Restore the slot before running the suite there: foreign
settings fail otherwise green tests.
