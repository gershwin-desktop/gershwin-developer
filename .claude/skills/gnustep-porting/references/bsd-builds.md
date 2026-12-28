# Building on the BSDs

A Linux-clean port can fail with dozens of errors on FreeBSD, NextBSD,
OpenBSD. Use `gmake` (BSD make chokes on GNU makefiles).

## Never name CoreFoundation/SystemConfiguration types in shims

- Typedef shims (`CFIndex`, `CFStringRef`, `Boolean`, `CFRelease`, `CFSTR`)
  work only because Linux lacks the headers; NextBSD ships them and Foundation
  includes them (check `clang -H`): collisions.
- `__has_include` guarding is a trap: shim semantics differ (`(CFStringRef)x`
  needs `__bridge` with real types under ARC; no-op `CFRelease` becomes wrong).
- Remove the dependency: compile the feature out behind the project gate
  (`ENABLE(X)`; reachability, Spotlight/SearchKit, IOKit idle all amount to "no
  result"); constants with no Foundation name on macOS (ISO 8859 past Latin-2)
  (Cocoa only reaches them via
  `CFStringConvertEncodingToNSStringEncoding(kCFStringEncodingISOLatin3)`) go
  in one helper with one `#ifdef GNUSTEP` (GNUstep has
  `NSISOLatin3StringEncoding`, `NSISOCyrillicStringEncoding`, ...); opaque
  pointers are `const void *`.
- Audit port headers: grep `\bCF[A-Z]`, `kCF`, `\bBoolean\b`, `SCNetwork` =
  zero.

## TARGET_OS_OSX

CoreFoundation's `CFTargetConditionals.h` sets it to `TARGET_OS_DARWIN` = 0 on
BSD, already pulled in via Foundation, so `#ifndef` never fires and UIKit
branches compile (`UIFont`, `NSLinkAttributeName` errors). In every injected
header:

```objc
#undef TARGET_OS_IPHONE
#define TARGET_OS_IPHONE 0
#undef TARGET_OS_OSX
#define TARGET_OS_OSX 1
```

## Sockets

glibc leaks `sockaddr_in(6)` via `netdb.h`; BSDs need `<sys/types.h>`,
`<sys/socket.h>`, `<netinet/in.h>` ("incomplete definition of type").

## libxml2 / libxslt live under /usr/local

```make
XML2_CONFIG := $(shell command -v xml2-config)
ifeq ($(XML2_CONFIG),)
$(error xml2-config not found; install the libxml2 development files)
endif
ADDITIONAL_CPPFLAGS += $(shell $(XML2_CONFIG) --cflags)
MyApp_OBJC_LIBS += $(shell $(XML2_CONFIG) --libs)
```

`xslt-config` likewise (also yields `-L`).

## Feature switches

Define `-DENABLE_X=0` in every makefile; merely undefined is invisible to
tooling (Build.app preflight refuses over a header never compiled).

## Exits at start: "function to establish argv ... was not called"

- Cause: with `GS_FAKE_MAIN`, argv exists only after GNUstep's private main,
  and `+load` runs earlier. Touching a Foundation/AppKit class (`exposeBinding:`,
  `class_getInstanceMethod`) triggers `+initialize` -> NSUserDefaults ->
  NSProcessInfo -> `exit(1)`. Linux reads `/proc/self/cmdline` first, so it
  works there.
- Fix: do nothing from `+load`; one installer (bindings, swizzles) called first
  in `main`, before `NSApplicationMain` loads nibs.
- Check: `grep -n GS_FAKE_MAIN /System/Library/Headers/GNUstepBase/GSConfig.h`
  (`1`; `nm` then shows `gnustep_base_user_main`). Backtrace names the
  `+load`:

```sh
ssh <host> 'sh -c ". /System/Library/Makefiles/GNUstep.sh; DISPLAY=<display> lldb -b -o \"b exit\" -o run -o bt -- <path>/App.app/App 2>&1"'
```

## Verify from a fresh clone

Errors come in waves; a fresh clone catches missing files:

```sh
ssh <host> 'rm -rf "$HOME/t" && git clone -q --depth 1 -b <branch> <url> "$HOME/t" && cd "$HOME/t" \
  && sh -c ". /System/Library/Makefiles/GNUstep.sh; gmake -j4 2>&1" \
  | grep -iE "error|warning:|\*\*\*" | head -30'
```

While iterating `scp` single changed files; commit once green.
