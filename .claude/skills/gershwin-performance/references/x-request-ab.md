# Proving a change sends fewer X requests

Counting with a small probe on a private Xvfb takes minutes and is more
precise than a desktop session.

## Find the traffic first (passive)

```sh
P=$(pgrep -u $USER -x Filer)
t0=$(awk '{print $14+$15}' /proc/$P/stat); sleep 20; t1=$(awk '{print $14+$15}' /proc/$P/stat)
echo "ticks/20s: $((t1-t0))"
sudo timeout 20 strace -f -c -p $P -o $T/st.txt; grep -E 'poll|writev|recvmsg|clone3|statfs|openat' $T/st.txt
```

`writev` on the X socket tracks request count, `clone3` shows threads spawned
per round, `openat` of /etc/mtab plus `statfs` shows mount polling. A short
`strace -f -tt` shows cadence and which thread does the work (grep the id
returned by clone3).

Never read app state with gdb function calls on the live app
(`call objc_msgSend(...)`, `valueForKey:`): it can segfault it. Backtraces are
fine; anything else belongs in a slot or a probe.

## Build old and new side by side

Compile the unit under test twice into a tiny tool, old from `git show`, new
from the working copy, so the tree is untouched. scripts/probe.m is the
example from Workspace, the retired file manager (X11AppSupport.m of
gershwin-workspace plus what it links); adapt its workload to
mimic your real caller. Guard new-only API with `#ifdef` so one probe source
builds both.

```sh
mkdir -p $T/probe/old $T/probe/new
git show HEAD:Workspace/X11AppSupport.m > $T/probe/old/X11AppSupport.m
git show HEAD:Workspace/X11AppSupport.h > $T/probe/old/X11AppSupport.h
cp Workspace/X11AppSupport.[hm] $T/probe/new/
cp Workspace/GWProcessOwnership.[hm] $T/probe/
for v in old new; do X=""; [ $v = new ] && X=-DHAVE_SNAPSHOT
  clang $(gnustep-config --objc-flags) $X -Wno-unused -I$T/probe/$v -I$T/probe -IWorkspace \
    probe.m $T/probe/$v/X11AppSupport.m $T/probe/GWProcessOwnership.m \
    $(gnustep-config --gui-libs) -lX11 -o probe-$v
done
```

The probe takes `XNextRequest(dpy)` before and after and prints the difference
and wall time.

## Play window manager

A bare Xvfb has no `_NET_CLIENT_LIST`. `xprop -set` writes CARDINAL, not a
WINDOW list, so use scripts/fake-wm-client-list.c: it publishes all root
children as `_NET_CLIENT_LIST` (type WINDOW) and gives the i-th
`_NET_WM_PID = 100000+i`.

```sh
D=<free display number>; [ -e /tmp/.X11-unix/X$D ] && { echo busy; exit 1; }
Xvfb :$D -screen 0 1024x768x24 -nolisten tcp & XP=$!
[ "$(tr -d ' ' </tmp/.X$D-lock)" = "$XP" ] || exit 1      # must be your server
export DISPLAY=:$D
for i in $(seq 0 29); do xmessage -title "Window $i" x & PIDS="$PIDS $!"; done; sleep 2
cc fake-wm-client-list.c -lX11 -o setup && ./setup
./probe-old 15; ./probe-new 15; ./probe-new 15 snapshot    # each twice
kill $PIDS $XP
```

Read `hits` first: hits=0 means the fixture is wrong, not that the code is
fast. Compare `requests`; Xvfb wall time is only a sanity check. Put the
numbers in the commit message.

## Round trips per window

`XGetWindowProperty`, `XGetWindowAttributes`, `XGetClassHint` and an uncached
`XInternAtom` are one round trip each; pid, skip-taskbar, map state, title and
class is about five, and a fresh connection per scan re-interns atoms. Fetch
the owner of every window once, the rest lazily only for windows a question
looks at, and build result objects from what was already read.

## After installing

Install to SYSTEM from a clean worktree of the exact commit, have the user
restart the app, and repeat the passive measurement (ticks, writev, clone3 per
20 s).
