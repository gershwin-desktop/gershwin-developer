---
name: gnustep-porting
description: Use when porting a macOS AppKit/Foundation app (Xcode project, nib/xib, .strings, Mac-only APIs, vendored libraries) to GNUstep on Linux or the BSDs, when a port that builds on Linux fails on FreeBSD/NextBSD/OpenBSD, when a ported app crashes at runtime unlike on the Mac, or when designing or reviewing portable Cocoa architecture (no GCD, adapters, y-up layout).
---

# Porting and portable architecture

## Which job

- Existing Mac app: follow the porting workflow below.
- New or refactored GNUstep code: follow
  [references/architecture.md](references/architecture.md), not the porting
  rules.

## Porting rule: maximum upstream fidelity, minimum divergence

Keep upstream sources byte-identical where possible. Put every portability
fix in a small isolated compatibility layer. This keeps re-basing on new
upstream releases cheap and the diff reviewable.

## Workflow

1. Triage Mac-only APIs, nibs, vendored libraries, `.lproj` resources and
   scripting support.
2. Add `Compatibility.h/.m` and inject the header with `-include`; stubs are
   safe whether or not they are called.
3. Write the GNUmakefile: subprojects, exception flags, per-file ARC
   settings, SYSTEM domain (never LOCAL), build obj dirs first on the link
   line.
4. Build from a clean tree; then build on the BSDs from a fresh clone.
5. Check `ldd` so every library resolves where intended, run under gdb/lldb,
   drive the UI with DriveUI.
6. Test at the GSScaleFactor in real use, and back up the app's defaults
   before UI tests.

## Core rules

- A run that dies silently is usually a SIGSEGV: go to a debugger.
- Check stale installed libraries first when "it worked on the Mac" crashes.
- Never name CoreFoundation or SystemConfiguration types in shims.
- `#undef` and redefine `TARGET_OS_OSX`, never `#ifndef` it.
- Do nothing from `+load`; call an installer first thing in `main`.
- No GCD/libdispatch as a dependency of portable code.
- Require zero warnings in code you own; leave vendored warnings alone.

## References

| Task | File |
|---|---|
| Triage, compatibility layer, Mac-only API stubs | [references/compatibility-layer.md](references/compatibility-layer.md) |
| GNUmakefile, linking, nibs, plist, localization, shipping | [references/build-and-resources.md](references/build-and-resources.md) |
| Runtime crashes, ARC cells, themes, debugging | [references/runtime-pitfalls.md](references/runtime-pitfalls.md) |
| BSD build failures, TARGET_OS, +load, fresh-clone verify | [references/bsd-builds.md](references/bsd-builds.md) |
| Architecture, concurrency, communication, layout | [references/architecture.md](references/architecture.md) |
