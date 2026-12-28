# Where RAM goes

Measure first; every saving should come from a number. For leaks and growth use
gnustep-memory-debugging.

## Split PSS

```sh
sh scripts/pss-breakdown.sh <user>    # WindowManager, Menu, Workspace (Linux)
```

- `[heap]` (main malloc arena) is usually most of the PSS: that is where to
  win.
- anon: arenas of other threads (large reservations, touched part resident) and
  big mmaps; grows with use through fragmentation.
- `/SYSV00000000`: cairo-xlib's SHM pool (one large segment, shared between
  client and Xorg), filled by image uploads and read-backs (`GSReadRect`,
  lockFocus then read pixels). No switch turns it off; avoid read-backs.
- file: many shared libraries (relocation dirt, since libs-gui links heavy
  media and ICU libraries); hard to change without packaging changes.
- Thread stacks, fontconfig caches, libobjc method tables: small, skip.

## Peak versus live

glibc returns only the top of the heap, so one small survivor above a freed
block pins it forever. Ask what made the peak, not only what is live. In a slot,
never on the live desktop:

```sh
sudo -u $U env DISPLAY=:$N ... sh -c '. /System/Library/Makefiles/GNUstep.sh; cd /tmp; exec heaptrack -o /tmp/ht/wm <binary>' &
sleep 60; sudo pkill -9 -u $U -x WindowManager; sleep 8   # live data counts as "leaked"
heaptrack_print -f /tmp/ht/wm.gz -l 0 -p 0 -a 0 -T 0 | grep -E "peak heap|total memory leaked"
heaptrack_print -f /tmp/ht/wm.gz -l 0 -p 1 -a 0 -T 0 -n 8 -s 16 | sed -n '/PEAK MEMORY/,/MEMORY LEAKS/p'
heaptrack_print -f /tmp/ht/wm.gz -l 1 -p 0 -a 0 -T 0 -n 30 -s 30 | sed -n '/MEMORY LEAKS/,/^total/p'
```

`/tmp/ht` must be mode 1777; files written by the test user need sudo to remove.

Prove free-but-resident memory (slot only):

```sh
sudo timeout 20 gdb -p $PID -batch -ex "call (int)malloc_trim(0)" >/dev/null 2>&1
```

The heap drops by exactly that amount. `malloc_trim(0)` is glibc only
(`#ifdef __GLIBC__`; jemalloc on FreeBSD and OpenBSD malloc return pages
themselves), costs some ms on a fragmented heap. Call it once after launch and
after known big one-off work, deferred one run loop pass so the pool has
drained; never per event. Then shrink the peak at its source.

## Bug classes

- Autorelease inside a loop with no pool: per-item `invertedSet` (each copies a
  large Unicode bitmap), formatter, calendar, character set, image decode. It
  can sit in theme activation and cost every app tens of MB. Hoist the object
  out of the loop and add `@autoreleasepool`. Test: `ru_maxrss` growth of a
  second call inside one outer pool.
- Decodes piling up: `iconForFile:` returns full-size autoreleased images;
  walking a repository or directory accumulates strings. One pool per item, and
  create the enumerated object inside the pool:
  `while (more) { @autoreleasepool { rel = [e nextObject]; ... } }`.
- Round trips through encodings: `-TIFFRepresentation` then decode again;
  `initWithFocusedViewRect:` inside the same lockFocus gives the same bitmap.
  Parse big plists in their own pool before decoding images so peaks do not
  add up; purge stale entries from them.
- The same picture decoded twice (wallpaper plus its preference preview):
  load previews when the pane is shown (`-prefView`); parse help text only when
  used.
- Full-size icons kept for a tiny menu row: scale once to the drawn size by
  averaging bitmap pixels.

## Memory only a transient job needs

Long-lived processes keep what a short job needed, because freed pages are not
returned. Do the job in something that exits.
- Login screen wallpaper: decode and paint in a short-lived copy that sets the
  root background and exits; destroy the `XImage` after `XPutImage`.
- Root-owned gdnc/gpbs started for the login screen keep running beside the
  user's: stop them once the session started (they restart on demand).
- Compositor full-screen Present flip pixmaps: create with the first paint,
  free after a few idle seconds. Count X-side pixmaps (ram-x-server.md), not
  RSS.

Method: take PSS per process on an idle box, sort, and ask of the top ones
which bytes are needed now and which were needed once. Re-measure after login,
logout and login again.

## Growth versus fragmentation

Drive ten minutes of use (launch an editor, move it, switch windows, open and
close a viewer and a menu, quit). Growth that a trim removes is fragmentation,
not a leak.

## Pitfalls

- Escape after opening a menu from a script can leave Menu tracking, and every
  app activating the theme then blocks in DO for minutes. Close menus by
  clicking elsewhere; check gdb bt for `trackWithEvent`.
- Menus are translucent: compare crops over the same background.
- `grep -c` with 0 matches exits 1 and breaks `&&` chains.
