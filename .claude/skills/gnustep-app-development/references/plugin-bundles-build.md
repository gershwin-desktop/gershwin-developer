# Plug-in bundles: layout, build, discovery

Shared **framework** + **bundles** whose `NSPrincipalClass` conforms to a
formal protocol; the app talks only to the protocol. Examples come from a chat
client with protocol backends. Contract, state, I/O, testing:
[plugin-bundles-design.md](plugin-bundles-design.md).

## Layout

```
GNUmakefile          aggregate.make: SUBPROJECTS = Kit Backends App
Kit/                 framework.make, flat dir
Kit/Kit.make         include fragment for in-tree consumers
Backends/            aggregate.make over bundle.make dirs (A/AInfo.plist)
App/                 application.make, copies bundles in
Tests/               test-tool.make; Tests/Tools/demos stay out of aggregate
```

- Order: framework, backends, app.
- Keep the framework flat (`xxx_HEADER_FILES` are relative to one
  `HEADER_FILES_DIR`). Build it once first: library in
  `Kit.framework/Versions/0/libKit.so*`, headers `<Kit/X.h>` via
  `derived_src/Kit -> Headers`.
- Plug-ins cannot link to classes in the app executable (not exported), so
  shared code must be in the framework.

`Kit/Kit.make` (include after `common.make`):

```make
KIT_DIR := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
ADDITIONAL_INCLUDE_DIRS += -I$(KIT_DIR) -I$(KIT_DIR)/derived_src
KIT_LIBS = $(KIT_DIR)/Kit.framework/Versions/Current/libKit.so
```

- Link by path, not `-lKit`: `-L/System/Library/Libraries` precedes your
  `-L`, so the installed stale copy links silently (new symbols undefined).
- Consumers: `ADDITIONAL_GUI_LIBS` (app), `xxx_BUNDLE_LIBS` (bundle),
  `ADDITIONAL_TOOL_LIBS` (tools) `+= $(KIT_LIBS)`.
- Uninstalled tools: `LD_LIBRARY_PATH=.../Kit.framework/Versions/Current`
  (not the framework root). Under `sh -c ". GNUstep.sh; ..."` export it after
  sourcing, which prepends `/System/Library/Libraries` (symbol lookup error or
  silently old code).

## Bundle makefile

```make
BUNDLE_NAME = Chat
BUNDLE_EXTENSION = .msgbackend
Chat_PRINCIPAL_CLASS = ChatBackend
Chat_STANDARD_INSTALL = no       # ships inside the app only
Chat_OBJC_FILES = $(wildcard Backend/*.m Protocol/*.m)
Chat_BUNDLE_LIBS += $(KIT_LIBS) -lcurl
include $(GNUSTEP_MAKEFILES)/bundle.make
```

`ChatInfo.plist` merges into the bundle's `Resources/Info-gnustep.plist`.

## Copying into the app

`-[NSBundle builtInPlugInsPath]` is `Foo.app/PlugIns`, not
`Resources/PlugIns`.

```make
# after include application.make
BACKEND_BUNDLES = $(wildcard ../Backends/*/*.msgbackend)
copy-backends = rm -rf $(1)/PlugIns && mkdir -p $(1)/PlugIns && \
	for b in $(BACKEND_BUNDLES); do cp -R $$b $(1)/PlugIns/ || exit 1; done && \
	rm -f $(1)/PlugIns/*.msgbackend/stamp.make
# "sudo make install" reruns all as root; a root-owned in-tree copy breaks the next user build
after-all::
	if [ "$$(id -u)" != 0 ]; then $(call copy-backends,$(APP_NAME).app); fi
after-install::
	$(call copy-backends,$(GNUSTEP_APPS)/$(APP_NAME).app)
```

A stamp dependency does not work (every make re-copies bundle resources). Ship
license texts via `xxx_RESOURCE_FILES` (GPL bundles need COPYING). Verify
`ls /System/Applications/Foo.app/PlugIns` and `ldd` each bundle binary
(framework resolves from `/System/Library/Libraries`).

## Discovery

| Info.plist key | Purpose |
|---|---|
| `NSPrincipalClass` | conforms to the protocol |
| `XXBackendIdentifier` | stable id stored with accounts |
| `XXBackendDisplayName` | shown without loading code |
| `XXBackendAPIVersion` | must equal the app's `#define`, else refuse |

Registry: per bundle `bundleWithPath:` + `infoDictionary`; register only with
all keys and matching version (log and skip, never try anyway). On first use
`-load`, `-principalClass`, check `conformsToProtocol:` and identifier. Offer
`registerBackendClass:` for tests. Keep and report saved records whose backend
is missing; never drop them on next save.

## Builds and links clean, plug-in never appears, nothing logged

Cause: `-Wl,--as-needed` plus an INSTALLED library that lacks a referenced
class: the library is dropped from `NEEDED`, `dlopen` fails at runtime.
`make install` does not relink an unchanged bundle. Fix: install the library
first, `gmake clean` the consumer, rebuild, install via the PARENT makefile (a
subdirectory `gmake install` can go to the wrong place for some bundle kinds,
e.g. `.gsmenuextra`: skill gershwin-desktop-integration). Verify both:

```sh
ldd <bundle-binary> | grep <library>
grep <bundle-name> /proc/<host-pid>/maps    # after restarting the host
```

## Pitfalls

- Check make's exit code; localized errors ("Fehler") evade `grep error`. Use
  `LC_ALL=C` when grepping.
- A BOOL property named `self` crashed clang's backend with dot syntax
  (`Cannot select ... bitcast`); call `-isSelf`.
- Center a panel before mapping; `-center` after resizing a mapped window is
  ignored by the WM.
- `pkill -f` kills your own shell; find PIDs via `/proc/*/cmdline`.
- Migrate user data once, keep old files until confirmed, no fallback code.
