# Launch time

## Rules

- Private Xvfb, never the live desktop. Plain apps may run as yourself;
  WindowManager, Menu and Workspace only as a test user (gershwin-ui-testing).
- Pass `-GSTheme GNUstep` unless the theme is what you measure.
- `unset LD_PRELOAD` (the session may preload a library) or say you kept it.
- Say whether the cache was warm or cold.
- One callgrind run of a simple app needs about 1 GB; check `free -m`.

## Time to first window, CPU to idle

`xdotool search --sync` polls every 0.5 s (every launch reads ~0.5 s and
differences vanish) and hangs with `--pid` without a WM. Either bracket (start,
sleep a fixed delay, `xdotool search --onlyvisible --name '^App$'`, kill,
repeat shorter) or poll every few ms (perl script below). CPU used during
launch is the better signal:

```sh
App & p=$!; sleep 1.5; awk -v T=$(getconf CLK_TCK) '{print ($14+$15)*1000/T " ms"}' /proc/$p/stat; kill $p
```

## What the library set costs before main

`LD_DEBUG=statistics` badly under-reports. Time an empty main() instead:

```sh
scripts/load-cost.sh $SCRATCH/x -lgnustep-gui -lgnustep-base -lobjc
```

To predict what dropping a dependency saves without rebuilding: from `ldd` of
the full nop binary remove the subtree reachable only through it (compare `ldd`
of the dependency with `ldd` of everything that stays), relink with
`-l:<soname>`, time again. Normalize with `basename`: merged /usr prints both
/lib and /usr/lib for one file and silently breaks the set arithmetic. With
many libraries, loader time is mostly symbol lookup during relocation (each
lookup walks the whole scope).

## Callgrind of a whole launch

```sh
nm -D /System/Library/Libraries/libobjc.so.4.6 | grep objc_msgSend   # addresses
timeout -s INT 30 valgrind --tool=callgrind --fn-skip='0x<addr1>*' --fn-skip='0x<addr2>*' \
  --callgrind-out-file=cg.out App -GSTheme GNUstep
callgrind_annotate --inclusive=yes --tree=calling --threshold=100 cg.out > tree.txt
python3 -I scripts/cg-drill.py tree.txt 'Functions.m:NSApplicationMain' 6000000 5
```

- valgrind shows the msgSend trampoline by address, not name, so
  `--fn-skip='objc_msgSend*'` does nothing and inclusive costs exceed 100%.
- Per-library totals: sum `callgrind_annotate` lines by the `[object]` column.
- Callers: `--tree=caller`. `do_lookup_x` from `_dl_relocate_object` is load
  time relocation, from `_dl_fixup` lazy binding.
- Inclusive numbers under performSelector/notification recursion overlap.

## Where launch time tends to go

- `-[NSApplication _init]`: display server creation (cursor setup through
  NSCursor/NSImage/NSColor +initialize; `XOpenIM` parsing Compose files), user
  bundles (DriveUI, CrashHandler), font enumeration (`FcFontList`).
- `+[NSColor initialize]` unarchives every .clr file in the color list
  directories, so cost depends on the user's files.
- Image name to path search; main gorm/nib load, where menu connections redraw
  the menu view per item.
- libobjc2 selector registration and dtable creation; `+[NSWorkspace
  initialize]` reading the app list; `GSModelLoaderFactory +initialize`;
  charset bitmap work in +initialize of MIME and plist classes.
- Already addressed by local patches in /Developer/Library/Patches (verify
  installed): movie codecs loaded on demand (libs-gui), color lists on demand
  (libs-gui), lazy iconv encoding table (libs-base), XIM on first key and
  screen list without output probe (libs-back).
  `XRRGetScreenResources` costs a full output probe (tens of ms on ARM boards);
  use `XRRGetScreenResourcesCurrent`. A/B a backend without installing:
  a probe calling `[GSCurrentServer() screenList]` run with
  `-GSBackend <name>`.
- strace slows loader-heavy phases severalfold: use it for ordering and gaps in
  the main thread (`strace -f -ttt`), not durations.

On ARM boards what remains is mostly libobjc (selector registration locks,
msgSend), the dynamic loader, and +initialize work in libs-base. Past such fixes only a fork server or apps that stay running cut launch time
substantially.

## NextBSD

No valgrind and possibly no Xvfb.
- CPU: `procstat -r <pid>` (`ps -o cputime` shows 0).
- Per-thread syscall timeline: `ktrace -i -t cn -f kt <app>` then
  `kdump -T -H` (`-i` follows children, which exposes spawned helpers).
- Empty-main trick with `clang`. configure needs
  `CC=clang OBJC=clang --build=<arch>-nextbsd-freebsd`; there is no `cc`.
- Real X waits show as single-fd `poll(...,1,-1)` gaps in the main thread.
- A/B a theme bundle per process:
  `-GSAppKitUserBundles '("<dir>/GershwinBehaviors.bundle")'` (Eau skips its
  own load when the behaviors are already present). The bundle may spawn child
  processes at launch; `ktrace -i` shows them.
- DTrace: run dtrace as root filtering `execname`, start the app separately as
  the normal user (never `dtrace -c`, it would run as root), start the app a few
  seconds later. `profile-4999` with `umod`/`ufunc` works; `ustack()` may be
  depth 1, so get callers from callgrind of the same build elsewhere.
- Time to window with a 5 ms poll (child stdin must be /dev/null or the app may
  die when started over ssh; kill with KILL):

```perl
use Time::HiRes qw(time sleep); my ($be,$te)=@ARGV; my $t0=time;
my $p=fork; if(!$p){open STDIN,'</dev/null';open STDOUT,'>/dev/null';open STDERR,'>/dev/null';exec $te,'-GSBackend',$be;}
while(1){my $w=`xdotool search --onlyvisible --pid $p 2>/dev/null`; last if $w=~/\d/ or time-$t0>10; sleep 0.005;}
printf "%d\n",(time-$t0)*1000; kill 'KILL',$p; waitpid $p,0;
```
