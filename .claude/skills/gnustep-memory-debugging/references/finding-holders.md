# From class to creator to holder

## Big pieces: who asks for mappings

`profiler allocations <pid> --min 1M --for 60 --top 5` puts nothing into the
process, so it works on one running for days. By hand:

```sh
sudo perf record -e syscalls:sys_enter_mmap --filter 'len > 1048576' \
     --call-graph dwarf,16384 -p $PID -o $T/alloc.data -- sleep 60
sudo perf script -i $T/alloc.data | grep -E "^\S|_i_[A-Z]" | head -40
```

## Many small objects: break on init

```
set pagination off
set breakpoint pending on
break -[NSMenu initWithTitle:]
commands
silent
printf "@@ created\n"
bt 12
continue
end
continue
```

```sh
sudo gdb -p $PID -batch -x leak.gdb > leak.out 2>&1 &
sleep 12; grep -A 12 "@@ created" leak.out | grep -E "^#[1-6]" | sort | uniq -c | sort -rn
```

A class cluster has no single init: use heaptrack (cost "Memory never freed")
or break on the suspected caller. On release builds break on the mangled local
symbol (`nm <bin> | grep`, `_i_Class__selector_parts_`); the `-[Class sel:]`
form may never hit, especially for multi-part inits.

To check whether a teardown really frees objects, count deallocs without
stopping the process:
`dprintf -[XCBWindow dealloc],"dealloc %s\n",(char*)object_getClassName((id)$rdi)`

## Peaks: per-item allocations

A census counts live objects, so allocate-and-free per item is invisible there
yet sets the high-water mark.

```sh
sudo -u $U env DISPLAY=:$N HOME=<test user home> \
  sh -c '. /System/Library/Makefiles/GNUstep.sh; cd /tmp; heaptrack -o /tmp/ht <app> &'
# reproduce, stop the app so the file is finalized
heaptrack_print /tmp/ht.gz | sed -n '/PEAK MEMORY CONSUMERS/,/^$/p'
```

Look for anything per item that builds a character set, formatter, calendar,
date formatter or color space: expensive to make, safe to cache.
`-[NSCharacterSet invertedSet]` copies the whole Unicode bitmap on every call.

## Who holds it: retain-count watchpoint

In libobjc2 the count is in the word before the object:
`*(unsigned long *)((char *)obj - 8)` = `0x8000000000000000 | (retainCount-1)`.
Confirm once by calling `retain` from gdb and watching it change.

scripts/watch-retaincount.gdb arms a watchpoint on the first object a given
init creates (adjust the break line to the `nm` name); open and close ONE
window, move the pointer, stop gdb, then `python3 -I scripts/agg.py watch.out`.
The caller left at +1 is the holder.

- gdb speaks no ObjC here: use `objc_msgSend(obj, sel_registerName(...))`,
  `object_getClassName`, `objc_getClass("NSApplication")`, with function
  pointer casts. `((Class*)$rdi)->ivar` does not work. x86_64: `$rdi` self,
  `$rsi` _cmd, then `$rdx $rcx $r8 $r9`.
- A second gdb cannot attach. To trigger the object's death from the one
  attached, put a breakpoint on something you can fire from outside (e.g.
  `-[GWAppDelegate application:openFile:]`) and do the work in its command list.
- Rule out a lazy pool first (scripts/objc-state.gdb: retain count above 0
  with `autoreleaseCountForObject:` 0 means a real owner).
- Attach with `timeout` only to slot processes, never to the live desktop.

## Heap scan for the single referrer

Set `$target` in scripts/who.gdb (keep who.py beside it):

```sh
sudo timeout 120 gdb -p <pid> -batch -x who.gdb 2>&1 | grep '@@'
```

It scans writable heap and anonymous mappings for the pointer and walks back
from each hit to the nearest isa resolving to an OBJC_CLASS symbol, i.e. the
owner whose ivar holds it. A hit without owner is malloc'd collection storage:
`x/48gx` around it, set `$target` to the buffer start, find the
GSMutableArray/Dictionary pointing at it, then scan for that collection.
`info symbol *(void**)0xADDR` names a candidate's class.

## Runaway growth in seconds (OOM kill)

Almost always a loop that never advances. Cap, sample, backtrace:

```sh
(ulimit -v 8000000; ./App.app/App >/dev/null 2>&1 &)   # malloc fails with NSMallocException instead of the OOM killer
P=$(pgrep -n -x App)                                   # your own process
for i in $(seq 1 120); do
  sleep 1; R=$(awk '/VmRSS/{print $2}' /proc/$P/status 2>/dev/null)
  [ "${R:-0}" -gt 800000 ] && { sudo gdb -p $P -batch -ex "thread apply all bt 12" > bt.txt; kill -9 $P; break; }
done
```

- Flat RSS then a jump means one particular input triggers it: repeat the
  action under the sampler. `dmesg | grep -i oom-kill` confirms a kill
  (anon-rss huge).
- The same frame in every sample of a busy thread is the loop.
- Trap: `scanUpToCharactersFromSet:[[NSCharacterSet whitespaceCharacterSet]
  invertedSet]` in `while (![scanner isAtEnd])` never advances on a line
  starting with a non-whitespace character. Use
  `componentsSeparatedByCharactersInSet:`.
- NSThread block threads have no autorelease pool: wrap per-line work of reader
  threads in `@autoreleasepool`; cache constant character sets.
- Child processes (mkfs, dd) survive the app and keep writing: check `pgrep`
  after a crash in a destructive operation.
