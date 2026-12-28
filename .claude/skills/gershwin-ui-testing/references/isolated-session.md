# Isolated uitest session

A slot N is display `:N`, user `uitestN`, logs `/tmp/uitestN_*.log`. Slot 99
belongs to the test suite (plain user `uitest`, display `:99`, logs
`/tmp/uitest_*`): never reuse, reset, reconfigure or screenshot it for your
own test. Start picking at 98 and count down to 80. If all are busy, ask.

## Pick and claim a slot

Treat any hit as occupied. One check alone is not enough: an idle session can
show no user processes for seconds, and its Xvfb is root-owned.

```sh
[ -e /tmp/.X11-unix/X$N ] || [ -e /tmp/.X$N-lock ]        # display
pgrep -u uitest$N; sleep 1; pgrep -u uitest$N             # twice
pgrep -f "^Xvfb :$N " || pgrep -f "^Xephyr :$N "          # root-owned server
[ -e /tmp/uitest-session.$N.owner ]                       # claimed
find /tmp -maxdepth 1 -name "uitest${N}_*.log" -mmin -120 | grep -q .   # live logs
```

Claim atomically, so two agents cannot take one slot:

```sh
sudo sh -c "set -C; echo uitest$N > /tmp/uitest-session.$N.owner" 2>/dev/null \
  || { echo "slot $N already claimed"; exit 1; }
touch /tmp/uitest${N}_claim.log
```

- Re-run the checks BEFORE EVERY restart of `uitest-session.sh`: it begins
  with `pkill -9 -u uitestN` and wipes whatever another agent runs there (the
  owner check cannot tell two users of one slot apart).
- If apps vanish or unknown ones appear (`pgrep -u uitest$N -a`), stop, undo
  what you changed, move to a fresh slot and declare the earlier run void.
- If X says "server already running" although checks passed, someone raced
  you: take another number instead of retrying.
- Give each agent the rule "check, claim, tear down", not a fixed number.

A leftover `/tmp/.X11-unix/X<n>` or `/tmp/.X<n>-lock` after a hard kill makes
a slot look busy forever. It is stale only if ALL hold: no Xvfb/Xephyr for it,
no live pid in the lock file, no owner file, no log touched in two hours, and
`DISPLAY=:N xdpyinfo` fails. Remove it only if you made it.

## Create a test user

```sh
U=uitest$N
id $U >/dev/null 2>&1 || {
  case "$(uname -s)" in
    FreeBSD|NextBSD|DragonFly) sudo pw useradd $U -m -s /bin/sh ;;
    *) sudo useradd -m -s /bin/sh $U ;;
  esac
}
getent passwd $U        # home directory
getent passwd | grep '^uitest'
```

Leave created users in place for reuse and mention them in the report. The
test user cannot read the desktop user's private files or a 0700 scratch
directory: put scripts and test data somewhere it can read (`chmod a+rX` on
the file and every parent).

## Start the desktop

From the top of the gershwin-developer checkout:

```sh
cd /tmp   # the test user must be able to read the cwd
sudo env UITEST_ISOLATED_USER=$U UITEST_ISOLATED_DISPLAY=:$N \
  sh <checkout>/Library/Scripts/uitest-session.sh --headless
for i in $(seq 1 30); do pgrep -u $U -x Menu >/dev/null && break; sleep 1; done
sleep 10
DISPLAY=:$N xdpyinfo >/dev/null && echo up
```

It writes `/tmp/uitest<N>_{wm,menu,ws}.log` and `_dbus.txt`, refuses a display
owned by another user, and leaves the root-owned Xvfb running after
`pkill -u`, so a restart reuses it. `run-uitests.sh` (the suite) uses the
fixed `/tmp/uitest_*` paths. An older copy of the session script may also use
fixed paths and truncate another slot's logs: `grep UITEST_LOG_PREFIX` first.

### Larger screen

The script's Xvfb is 800x600. After one normal run: `sudo pkill -9 -u $U`,
kill the root Xvfb of `:$N`, start
`Xvfb :$N -screen 0 1920x1080x24 -nolisten tcp -ac` yourself and run the
script again (it reuses a display whose owner file names your user).

## Run things as the test user

```sh
sudo -u $U env DISPLAY=:$N HOME=/home/$U GNUSTEP_USER_ROOT=/home/$U/.GNUstep \
  FONTCONFIG_FILE=/System/Library/Preferences/fonts.conf \
  sh -c '. /System/Library/Makefiles/GNUstep.sh; cd /tmp; <command>'
```

Defaults are per user, so writing them for `$U` disturbs no other slot; never
write them for another slot's user. `defaults` may not be on the test user's
PATH: call `/System/Library/Tools/defaults` with explicit `HOME`,
`GNUSTEP_USER_ROOT`, `GNUSTEP_MAKEFILES`.

Across parallel slots the Eau theme can find another slot's Menu ("Failed to
capture Menu process snapshot"): harmless for layout tests, but do not trust
menu behavior then.

## Private Xvfb for test suites

A window-creating suite (for example WM `test-*` tools) must never inherit
`DISPLAY`: it would run a mini window manager against the desktop. A socket
being present does not prove the server is yours; root-owned Xvfbs are other
sessions.

```sh
D=250                                   # high, unused number
[ -e /tmp/.X11-unix/X$D ] || [ -e /tmp/.X$D-lock ] && { echo busy; exit 1; }
Xvfb :$D -screen 0 1280x800x24 -nolisten tcp >$HOME/xvfb$D.log 2>&1 &
XP=$!
for i in $(seq 1 50); do [ -e /tmp/.X11-unix/X$D ] && break; sleep 0.1; done
[ "$(tr -d ' ' </tmp/.X$D-lock)" = "$XP" ] && kill -0 $XP || { echo "not mine"; exit 1; }
DISPLAY=:$D gnustep-tests <suite-dir>
kill $XP
```

`ps -o user,pid,args -C Xvfb` shows owners. Some suites hard-code their
display (test-repairflush uses `:90`): start that one yourself.

- `gnustep-tests <dir>` only descends into directories containing a (usually
  empty) `TestInfo` file; without it: "No tests found". Where a tool
  directory with its own GNUmakefile is not a gnustep-tests layout, build it
  and run `./obj/<tool>`. Check the tally is not zero.
- gnustep-tests may rewrite a committed test GNUmakefile: check `git diff`.

## When sudo is blocked

Agent-launched processes can carry `NoNewPrivs=1`
(`grep NoNewPrivs /proc/self/status`): no slot can be set up, and session apps
must NOT be started as yourself. Use a probe tool on a private Xvfb instead
(references/private-xvfb.md) and report what still needs a real session (WM
animations, full screen, menus).

## Teardown and proof

```sh
sudo pkill -9 -u $U                       # only your slot's processes
kill $FIXTURE_PIDS                        # record $! at launch
sudo pkill -f "^Xvfb :$N "                # only your display
sudo rm -f /tmp/uitest-session.$N.owner
# delete per-user defaults you set (GSTheme, GSScaleFactor, ...)
pgrep -u $U | wc -l; pgrep -af "^Xvfb :$N "       # 0 and nothing
ls /Local/Applications /Local/Library/Libraries /Local/Library/Frameworks
```

Never `pkill Xvfb` or `pkill -u <you> -x Xvfb`: it takes down every private
display of every session.
