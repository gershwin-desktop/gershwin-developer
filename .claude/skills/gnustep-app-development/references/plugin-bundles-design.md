# Plug-in bundles: contract, state, third-party code, I/O, testing, menus

Layout, build, discovery:
[plugin-bundles-build.md](plugin-bundles-build.md).

## Contract: the app knows no backend

- Class-side principal class (identifier, display name, account class).
- Plug-ins and framework are Foundation-only (headless testable). Settings are
  declared: `+accountSettingFields` -> {key, label, type
  text/secure/number/checkbox, placeholder, default, required}, plus optional
  `+validationErrorForSettings:` and presets; the app renders one form.
- Replace every `isFooProtocol` branch with a capability bit mask (search,
  history paging, mute, IRC commands, group directory, server-managed
  networks, reports connection loss ...); grep until gone.
- One framework account base class owns transport, protocol, model state and
  the connect/reconnect/backoff/pending-queue machine. Subclasses supply hooks
  `newTransportClient`, `newProtocol...`, `openConnection`,
  `closeConnection`. Hop transport callbacks to the main thread once, in the
  base.
- List transient settings (password traded for token) per account class and
  never write them; settings file 0600 in a 0700 dir.

## State per plug-in, combined view

- Protocols sharing one model each assume ownership (a reconnect deletes the
  others' data, resume ids computed over foreign messages). One state per
  account; the UI gets a read-only subclass resolving queries at call time
  (setters raise).
- Server integer ids collide: give each account a slot (2^56 ids, owner =
  `id >> 56`) and add the base in protocols. A protocol that must use server
  ids verbatim declares it, gets slot 0 (one such account; document).

## Third-party code (ARC into MRC, GPL)

- Build upstream files as a `subproject.make` with
  `ADDITIONAL_OBJCFLAGS += -fobjc-arc`, listed in `xxx_SUBPROJECTS`; glue stays
  MRC.
- An ARC engine with strong delegate retains the MRC glue: clear it on close.
  ARC does not retain `self` in its methods: `autorelease`, never `release`,
  the engine inside its callbacks.
- Portability gaps (`CFSwapInt*`, `UInt16`): compat header force-included
  (`-include Compat.h`) only into upstream sources. GCD uses need a real,
  marked patch, not stub macros.
- Fix upstream warnings; no suppression flags.
- Mark changed files "Modified for <app> (<year>): ..." at top (GPL-3 5a),
  never touch existing headers. README in the bundle records origin URL and
  commit; ship COPYING; new glue `BSD-2-Clause OR GPL-3.0-or-later`. App and
  framework stay BSD; the loaded combination is GPL, confined to the bundle.
- MRC tests link the ARC objects (build the bundle first):

```make
t_x_OBJC_FILES = t_x.m $(wildcard $(DIR)/Backend/*.m)
t_x_OBJ_FILES = $(addprefix $(DIR)/Engine/,$(shell cat $(DIR)/Engine/obj/subproject.txt))
```

## Sockets on the main run loop (no GCD, no polling)

- `[[NSRunLoop currentRunLoop] addEvent:(void *)(intptr_t)fd type:ET_RDESC
  watcher:self forMode:m]`, `-receivedEvent:type:extra:forMode:`
  (`RunLoopEvents`).
- Level-triggered: watch read only while wanted, write only while
  connecting/handshaking/pending.
- Modes Default, `NSModalPanelRunLoopMode`, `NSEventTrackingRunLoopMode` so
  traffic continues under alerts.
- Run loop retains watchers: `removeEvent:...all:YES` in teardown.
- `GSTLSSession`: drain while `[tls pending] > 0` (decrypted data does not
  make the fd readable).
- `getaddrinfo` on a detached `NSThread` (dead DNS freezes UI), hop back with
  `performSelectorOnMainThread:`; add a connect timeout.

## Testing

- Fake backend registered via `registerBackendClass:`: sorting, plist-only
  discovery, API refusal, slots, routing, combined view, pending queue,
  persistence (transient keys, kept orphans).
- Protocol plug-in: local mock server via `NSTask` (port from pid, wait for
  it), spin the run loop with `RunUntil(seconds, ^BOOL{...})`, assert model.
  Extend upstream mocks, mark changes.
- Notification feedback loops (UI reacts, calls back, engine reports
  synchronously, UI calls again): observer re-invokes the call, assert bounded
  change count; notify only on real change.
- Uninstalled app in an isolated session (skill gershwin-ui-testing): copy app
  and framework lib where the test user can read, set `LD_LIBRARY_PATH`, drive
  forms with DriveUI (pop-up items are not in the tree: click pop-up, then
  mousedown/mouseup at item coordinates).

## Menus

Generic items in fixed menus (File: New Account; Conversation; top of
Account: connect, settings, remove), disabled not hidden. Backend-only
commands in one bottom section of Account built from capability flags, rebuilt
on selection change to a backend with other capabilities, not in
`-menuNeedsUpdate:` (menus are mirrored to Menu.app over Distributed
Objects). Preferences tabs General | Accounts: list with +/-, backend form,
Revert/Apply, resolve unapplied edits before switching; treat an account as
new after Apply so failures show inline instead of silent retry.
