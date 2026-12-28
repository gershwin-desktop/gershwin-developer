# Known leak classes and their fixes

## ARC source compiled without ARC

Every method returning a new object returns +1 which an ARC caller treats as
borrowed (menu extras leaked every menu plus its two windows).

```sh
grep -c fobjc-arc */GNUmakefile                        # 0 means MRC
grep -cE '\b(retain|release|autorelease)\]' */*.m      # 0 means code is not MRC either
```

Prove it: a ~20-line probe loads the bundle, calls the factory 100 times in an
autorelease pool and asks the census how many are alive. Fix:
`ADDITIONAL_OBJCFLAGS += -fobjc-arc -fobjc-arc-exceptions`, re-run. Bundles
that need symbols from their host cannot be probed: change the flag and say it
is unverified.

The reverse in a non-ARC file: `[block copy]` passed to
`performSelectorInBackground:` leaks one block per call (copy +1, perform
retains again). Use `[[block copy] autorelease]`; test with a witness object
captured by the block that must be released.

## Rebuilding what nobody sees

A status item reporting every second rebuilt its closed submenu each time
(menu, view and two windows thrown away). Update only what is on screen (title,
icon); build the rest in `menuNeedsUpdate:`.

## Pictures

When a process holds far more than its work needs, check what it draws.
- An icon costs what it is stored at (1024x1024 is 4 MB), not the size drawn.
  Scale once to the drawn size and keep only that. Do not scale by drawing:
  `graphicsContextWithBitmapImageRep:` renders nothing in GNUstep and
  `lockFocus` opens a server window per image; average bitmap pixels by hand
  (gershwin-theming).
- A cache keeps everything hanging off an image: `-TIFFRepresentation` adds its
  bitmap, drawing caches a rep per size. Measure after caching.
- Re-decoding on every scan versus holding everything: measure both halves.
- Tinting or highlighting reads pixels and materializes a full bitmap the image
  keeps. Tint only what is meant to be tinted (named images), never app icons.
- On cairo every drawn NSImage gets an unmapped `GSCacheW` X window with a
  server pixmap, alive as long as the image. A video viewer drawing a new image
  per frame and keeping a frame cache piles them up. Count:
  `drive_ui get_full_tree | awk -F'\t' '$2 == "GSCacheW"' | wc -l`. For images
  drawn about once use `[image setCacheMode: NSImageCacheNever]`; leave images
  you `lockFocus` into alone.
- Check drawing changes by saving a PNG and screenshotting the real app in a
  slot before installing: a scaler producing empty images builds cleanly.

## Timers parked in a mode that never runs

`performSelector:withObject:afterDelay:inModes:` adds a timer to every mode, and
libs-base drops a fired or invalidated timer from a mode only when that mode
next runs. NSModalPanelRunLoopMode runs only during a modal panel, so each
round leaves a dead timer, and later passes walk the list. Cancelling the
previous request first does not help. A local patch,
/Developer/Library/Patches/libs-base/nsrunloop-unrun-mode-timers.patch,
addresses this; verify it is installed.

- Census sign: NSTimer live climbing with ever-made, GSTimedPerformer staying
  at 1-2.
- Find the creator with a breakpoint on `-[NSRunLoop addTimer:forMode:]`
  (delayed performs do not go through `scheduledTimer...`):
  scripts/addtimer-trace.gdb. One timer in three modes hits three times.
- Fix: one repeating timer added once; restart by moving its fire date
  (`setFireDate:`), park it at `distantFuture` after firing, weak target
  (Eau's `EauRestartableTimer`). Never invalidate and recreate.
- Test headless by counting live NSTimers: replace NSTimer's designated
  initializer and `-dealloc` with counting IMPs (`+alloc` is not reliable),
  take the baseline after touching `[NSRunLoop currentRunLoop]`, restart 50
  times while only the default mode runs.
- An NSProgressIndicator drawn into titlebars makes the WindowManager hit
  theme progress code too.

## Per-window leaks in long-lived hosts

WindowManager, Menu and Workspace live for the session, so one graph per closed
window never goes away. Method: census in a slot
(scripts/wm-census.sh), snapshot, 60 open/close cycles (scripts/cycles.sh),
snapshot, diff: "+60 per class for 60 cycles" names the graph. Then watchpoint
and heap scan one instance.

Case: a registry `NSMutableArray` of titlebars only ever added to kept every
closed window's frame, cursor, shape and attributes alive. Fix: a
Foundation-only registry over `[NSHashTable weakObjectsHashTable]` so the real
owner decides lifetime and no removal call can be forgotten. Test with a fake
titlebar whose `-dealloc` counts frees; do every read and add inside an inner
autorelease pool (reading autoreleases), compile the registry with ARC
(per-file flags) and the PASS test main without. Make sure the test fails again
with strong storage.

Also from that hunt:
- A retain cycle whose cleanup lives in `-dealloc` is unreachable: break it
  from the teardown path.
- Teardown re-entered for each cascading DestroyNotify is harmless for memory.
- Verify helper or grep claims that code is dead: search all subdirectories.

## Related: anon memory

Several 64 MB-aligned anonymous mappings are per-thread malloc arenas
(fragmentation), not a leak.

## Static review checklist

- `[[Class alloc] init]` passed straight into `addObject:` or a setter with no
  release: one leak per item.
- `[x retain]` where `[x release]` was meant in a re-cache or replace method.
- `RETAIN` in one branch of a comparator or sort block without `RELEASE`.
- Factory returning +1 assigned straight to an ivar nobody releases.
- `ASSIGN(ivar, x)` in init without `RELEASE(ivar)` in dealloc.
- Repeating `NSTimer` with `target:self` never invalidated: keeps the object
  alive and may fire into a closing window.
- Observer on a singleton never removed.

```sh
grep -rn 'addObject: \[\[' --include=*.m .
grep -rn 'retain\];$' --include=*.m . | grep '='
for f in */*.m; do echo "$f: $(grep -c scheduledTimerWithTimeInterval "$f") sched, $(grep -c invalidate "$f") invalidate"; done
paste <(grep -ho 'ASSIGN *([A-Za-z_]*' *.m | sort -u) <(grep -ho 'RELEASE *([A-Za-z_]*' *.m | sort -u)
```

Reading cannot tell a fast leak from a trivial one; measure for priority.
