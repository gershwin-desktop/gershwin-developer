# Measuring and naming leaks

## profiler

`/System/Library/Tools/profiler` shares its engine with Profiler.app (source in
gershwin-components/Profiler), so numbers agree. Needs no display.

```sh
profiler memory <pid> [--by kind|file]      # where its RSS sits
profiler memory --all                       # every process, biggest first
profiler objects <program> [--for 60] [--top 20]   # which classes pile up
profiler allocations <pid> [--min 1M] [--for 60]   # who asks for big pieces
profiler record <program>|--pid N [--memory [--cost leaked]] [-o out.folded]
profiler report out.folded [--top 20] [--tree [--inverted]]
```

`--json` on any; exit 0 with the answer on stdout, 1 with the reason on stderr.
`record` and `allocations` need sampling rights. Heap recording attached to a
running process injects heaptrack and can crash it.

A leak regression test:

```sh
grown=$(profiler objects ./myapp --for 60 --json |
  python3 -c 'import json,sys; d=json.load(sys.stdin); print(d["liveAfter"]-d["liveBefore"])')
[ "$grown" -lt 100 ] || { echo "myapp grew by $grown objects"; exit 1; }
```

"Show Memory in Use" groups by kind or file; "Its own" (private) is what would
really be freed. It reads /proc/<pid>/smaps on Linux and KERN_PROC_VMMAP on
FreeBSD and NextBSD; OpenBSD reports only the claimed range. By hand on Linux:

```sh
awk '/^[0-9a-f]+-/{p=$6} /^Rss:/{r[p]+=$2}
     END{for (k in r) if (r[k]>1000) printf "%9.1f MB  %s\n", r[k]/1024, (k==""?"[anonymous]":k)}' \
  /proc/$P/smaps | sort -rn | head
```

## The object census by hand

libPRCensus interposes the runtime's `class_createInstance` and
`object_dispose`, so it sees every object of every class (cost about 1 ms per
census). It must be loaded before the first object: a running process cannot be
attached.

```sh
LD_PRELOAD=/System/Library/Libraries/libPRCensus.so PR_CENSUS_SOCKET=/tmp/census <program> &
# socket: /tmp/census.<pid>
python3 -I scripts/census.py rate /tmp/census.<pid> 60
python3 -I scripts/census.py snap /tmp/census.<pid> a.json
python3 -I scripts/census.py diff a.json b.json
```

Run as the owner of the process. Protocol: send `census`, read
`live peak total class` lines up to a lone `.`.

Read rates and ratios:
- NSMenuPanel : NSMenu = 2 : 1 means menus are being built (each makes two
  panels), even if NSMenu is not listed.
- Thousands of GSMutableString with hundreds of NSMenuItem per minute: menu
  data arriving from applications.
- `ever == live` for a class over the whole run: never freed, not "not yet".
- A large steady base of strings, arrays and dictionaries is background noise.

## Census lies

- A census right after closing a window in a headless slot: no events arrive,
  so the run loop's pool is not drained and everything looks leaked. Move the
  pointer a few times first:
  `for i in 1 2 3; do DISPLAY=:$N xdotool mousemove $((100+i*40)) 200; sleep 1; done`.
- A reproduction may not reproduce: growth on a busy desktop can be absent in
  an empty session. Measure where the problem is.

## Census in an app the session starts

In a slot, kill the slot's copy and start the build-tree binary with LD_PRELOAD
yourself (scripts/wm-census.sh). For a live app: `gershwin-session` launches
apps as `/usr/bin/env <Name>`, resolved through PATH (`~/Library/Tools` first).
- Preferred: a wrapper script named like the app in `~/Library/Tools`; no
  /System change.
- Or replace the executable inside the .app: `cp -p Menu Menu.real`, then `mv`
  a new file over it (writing a running binary gives ETXTBSY); use absolute
  paths in the wrapper (`dirname "$0"` is the symlink's directory); the process
  name becomes Menu.real, which `pgrep -x` and the theme's process snapshot no
  longer find.

Restart the app once, restore and restart as soon as measured, check the
directory is clean. A sandboxed agent may be refused; hand the user the exact
commands including removal. Ask before touching a live session.

## Pitfalls

- A second instance of a GNUstep app hands over and exits 0: the census socket
  vanishes and the shim looks broken. Check `pgrep` including other users.
- Helpers inherit LD_PRELOAD and the socket stem: socket per pid,
  close-on-exec, and unlink at exit only from the process that bound it.
- `sudo gmake install` leaves root-owned obj/ and .app; the next build fails
  ("Operation not permitted", "cannot open output file"): `sudo rm -rf` them.

## GNUstep switches

- `GSDebugAllocationActive(YES)` is a function called from code, not an
  environment variable; counts start at the call. It hooks `-[NSObject init]`
  and `-dealloc`, which class clusters never reach, so strings, arrays and
  dictionaries are invisible: fine for app classes and views only. Check
  `NSDebug.h` in /System/Library/Headers before using other GSDebug functions.
- `-trackOwnership` (GNUstep extensions) logs retain/release/dealloc for one
  object or class; check the declaration in the installed headers.
- `NSZombieEnabled=YES` diagnoses messages to freed objects;
  `CRASH_ON_ZOMBIE=YES` aborts at one; `NSDeallocateZombies=YES` frees zombie
  memory at the price of weaker detection. Zombies make memory figures
  meaningless.
- Valgrind memcheck for invalid accesses and leaks (very slow);
  `valgrind --tool=massif` then `ms_print` for heap growth over time.
