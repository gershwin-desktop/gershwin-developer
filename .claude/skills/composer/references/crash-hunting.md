# Composer crash and hang hunting

## Crash reports

Reports come from the system-wide `CrashHandler.bundle`
(gershwin-components/CrashHandler), loaded through the `GSAppKitUserBundles`
default; without it there is no report. Composer only posts breadcrumb and
context notifications.

- Newest `~/Library/Logs/Composer-crash-<time>-<pid>.txt` (also on stderr):
  signal, context (document, key window, transport, last plug-in, recovery copy),
  native backtrace, memory map (Linux), last 64 user actions.
- Symbolize:
  `sh /System/Library/Bundles/CrashHandler.bundle/Resources/symbolize.sh <report>`.
- Core dumps: default `GSCrashHandlerEnableCoreDumps` YES.
- `--crash-test <segv|abort|stackoverflow|thread-segv|nsexception>` crashes on
  purpose; `Tests/crash/test-crash-reporter.sh <display>` checks the reporting.

## Hang

`sudo gdb -p <pid> -batch -ex 'thread 1' -ex 'bt 15'` several times. A main
thread always busy in `drawRect:` usually means whole-view invalidation (see
gershwin-performance skill).

## Known causes

- Stale plug-in embed windows after `removed()`.
- Duplicate ObjC class names across plug-ins.
- OpenGL (Pugl/DPF) editors under a 32-bit ARGB parent give BadMatch: the host
  must give the plug-in its own 24-bit child window and probe GL editors in a
  helper.
- Empty RtTimeMap before the first publish.
- DPF asserts if asked for controller 130.

## Unknown cause

1. Reproduce in an isolated slot (gershwin-ui-testing skill), with
   `-CPAudioDevice null`.
2. Drive random actions with a seeded in-process fuzzer (an LD_PRELOAD library
   calling selectors on the main thread; never overwrite a preloaded .so while
   the app runs). Log seed and action sequence.
3. Run a separate ASAN build in its own obj dir, and valgrind on the `Tests/t_*`
   tools (gnustep-memory-debugging skill).
4. Move files aside instead of deleting them.

## Abort in objc_skip_typespec from NSConnection (not Composer code)

Stack: `abort <- sizeof_type <- objc_skip_typespec <- skip_argspec <-
-[NSConnection _service_forwardForProxy:] <- handlePortMessage:`, often after
"Port operation timed out ... port was invalidated". Cause: libs-base ignores
`bycopy` on return values, so the peer (e.g. Menu.app validating a large menu of
an app with the Gershwin behaviors bundle) receives a proxy and uses for-in on it;
serving `countByEnumeratingWithState:objects:count:` into a one-slot buffer
overwrites the server's stack. Root fix:
`Library/Patches/libs-base/nsconnection-bycopy-return.patch` - check the installed
libs-base has it. A caller can also copy a proxy collection element by element.

Method: installed libraries carry DWARF, so `addr2line` or gdb
`info line *(lib+offset)` on every frame gives function and line; reproduce with a
plain Foundation server/client pair.
