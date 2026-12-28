# AddressSanitizer and LeakSanitizer

ASan reports a bad access at the instruction with the stacks of access, free
and allocation. Fastest route from "crashes now and then" to the line.

## Reports in Objective-C terms

| Report | Usual cause here |
|---|---|
| heap-use-after-free | over-release: extra -release, unretained ivar, delegate/target not nil'ed in dealloc, block capturing self unretained, timer or observer outliving its owner. "freed by" shows who dropped the last retain. Also finds C buffers, unlike zombies |
| heap-buffer-overflow | off-by-one, strlen+1 forgotten, NSData read past length, wrong struct size, X property data (XGetWindowProperty returns n items, not n bytes) |
| stack-buffer-overflow | sprintf into char buf[N], XGetWindowAttributes outputs |
| global-buffer-overflow | table indexed by an enum with a missing case |
| stack-use-after-return | returned &local, block stored past its scope (needs detect_stack_use_after_return=1) |
| stack-use-after-scope | pointer kept from an inner block |
| double-free, free of non-malloc'ed address | free() of object storage, NSZoneFree mixed with free, interior pointer |
| alloc-dealloc-mismatch | malloc/delete or new[]/delete in C++ parts |
| memcpy-param-overlap | use memmove |
| SEGV on unknown address | wild or null+offset pointer; uninitialized pointer or message to freed object (see "address is located in") |
| detected memory leaks | +alloc never released, malloc without free, retain cycle through C |
| odr-violation, initialization-order-fiasco | class in both app and bundle ("Loading two versions of X"), global used before init |

Not found: uninitialized reads (MSan, or -ftrivial-auto-var-init=pattern),
data races (TSan, a separate build; noisy with uninstrumented GNUstep and
libdispatch), signed overflow, bad shifts (UBSan, -fsanitize=undefined), logic
errors, reachable but useless memory.

Always read all three stacks of a use-after-free. The fix is nearly always at
the free or at the holder that kept an unretained pointer, not at the access.

## Running

```sh
export ASAN_OPTIONS=detect_leaks=1:detect_stack_use_after_return=1:strict_string_checks=1:\
check_initialization_order=1:log_path=$EVIDENCE/asan:symbolize=1
export ASAN_SYMBOLIZER_PATH=$(command -v llvm-symbolizer)
export LSAN_OPTIONS=suppressions=$EVIDENCE/lsan.supp:print_suppressions=0
```

- `log_path` writes `asan.<pid>`; an empty directory after a long run is the
  good result. It must be writable by the test user.
- The first report aborts. To collect all in a stress run compile with
  `-fsanitize-recover=address` AND run with `halt_on_error=0`; the option alone
  does nothing.
- `abort_on_error=1` dumps core at the report.
- `malloc_context_size=30` for deep allocation stacks
  (`fast_unwind_on_malloc=0` if stacks are cut); `quarantine_size_mb=256`
  catches use long after free at a RAM price.
- 2-3x slower and 2-3x RSS; quarantine and shadow dominate memory.
- LSan does not work under ptrace (gdb, strace): run leak checks without them.
  Leaks print at exit: SIGTERM the process, closing open menus first (a
  tracking menu blocks exit). For a running process
  `call __lsan_do_recoverable_leak_check()` from gdb (a separate run from the
  leak-at-exit one).
- Keep ASAN_OPTIONS and instrumented libraries out of the live session.
- Run in a slot and exercise the code: a clean report covers only paths run.
  Stress open/close of windows and menus, scale and screen size changes, launch
  and quit, cancel halfway, kill and resume peers.

## Noise

- libobjc2 class, selector and method cache tables show as leaks; suppress by
  allocating frame (`leak:objc_registerClassPair`), and
  `leak:class_createInstance` only after seeing nothing of ours below it.
- Pools and +initialize singletons are reachable and not reported. A "Direct
  leak" with NSRunLoop in the stack: who should have invalidated the timer or
  removed the port?
- Stacks of only libc/ld often come from dlclose'd bundles.
- Known third-party suppressions: `leak:libfontconfig.so`,
  `leak:gs_jpeg_memory_src_create`.
- Xlib errors (BadWindow) are not ASan reports.

## X11 and ARC traps sanitizers surfaced

- XQueryTree, XGetWindowAttributes, XGetClassHint, XGetWMName return NONZERO on
  success. `== Success` takes the failure path on a healthy display: leaks the
  child list and may read an uninitialized count. Grep X calls compared with
  `Success`; fixing it turns dead code live, so review it as a behavior change.
- The `[copy]` into performSelectorInBackground leak (leak-patterns.md).

## Fix and prove

1. Reduce to the smallest trigger (headless ObjectTesting case if possible,
   else a probe window).
2. Test first: RED under ASan, fix, GREEN under ASan and a normal build
   (gnustep-testing).
3. Re-run the stress as long as it took to find the bug.
4. Keep reports, stacks and commands somewhere durable, not /tmp.

## ASan and RAM use

LSan lists lost blocks with sizes, biggest first: that finds real leaks in
long-lived hosts. ASan also shows over-releases introduced by "fixing" leaks.
`ASAN_OPTIONS=print_stats=1:atexit=1` gives peak heap for a test program, not a
desktop process. Reachable growth, fragmentation, mappings, fonts and images
are invisible to it: use the census and smaps. Recipe: measure and name the
leak on a normal build, get allocation stacks from LSan on the same scenario,
fix, verify on a normal build.
