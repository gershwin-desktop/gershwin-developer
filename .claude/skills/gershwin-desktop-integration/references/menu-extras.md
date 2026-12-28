# Menu extras (`.gsmenuextra`, gershwin-components/Menu/MenuExtras)

Extras are bundles loaded into Menu.app (Battery, Clock, WLAN, Sound, Brightness, CPU, RAM, Keyboard, Bluetooth, BuildMonitor; Media and Notifications with libdbus). Everything they do on the main thread stalls the whole menu bar, every app's menus included. Testing and installing: menu-extras-testing.md. A rewrite exists elsewhere: status-items.md.

## Protocol (`Menu/GSMenuExtra.h`)

The header is the truth; `Menu/MenuExtras/README.md` can lag behind it.

- Required: `-menu`, `-image`, `-title`.
- Optional:
  - `-menuExtraWillOpenMenu` runs before `-menu` on each open: kick the refresh here. `-menuExtraDidCloseMenu`.
  - `-menuExtraDidLoad`, `-menuExtraWillUnload`.
  - `-setContext:` keep the `GSMenuExtraContext`: `-invalidatePresentation` rebuilds menu and icon in place, `-invalidateWidth`, `-preferencesItemForPane:label:`, `-openPreferencePane:`, `-openURLInBrowser:`.
  - `-isCompatibleWithSystem` (NO: not loaded and not listed in preferences, e.g. Battery without a battery).
  - `-enabledByDefault` (added once to `GSMenuExtraEnabled` when first seen; use for extras a media or hardware key acts on).
  - `-customView`; `-preferredWidth` (title plus own padding; the bar adds icon and padding); `-totalWidthInMenuBar` (whole width, replaces preferredWidth; icon-only extras need neither); `-isHiddenFromMenuBar` (take no room at all: a width of 0 still leaves the padding as a gap).

Enabled set and order are saved as `GSMenuExtraEnabled` and `GSMenuExtraOrder`.

## Layout and adding one

- `Menu/MenuExtras/<Name>Extra/`: `<Name>Extra.{h,m}`, `<Name>Info.plist`, GNUmakefile; put pure logic in its own Foundation-only class so it is testable.
- GNUmakefile: `BUNDLE_NAME`, `BUNDLE_EXTENSION = .gsmenuextra`, `<Name>_PRINCIPAL_CLASS`, `GNUSTEP_INSTALLATION_DOMAIN = SYSTEM`, `ADDITIONAL_OBJCFLAGS += -I../.. -fobjc-arc -fobjc-arc-exceptions` (ARC: the bundles hand out objects they create).
- Add the directory to `MENU_EXTRA_DIRS` and `<Name>Extra/<Name>` to `MENU_EXTRA_BUNDLES` in `Menu/GNUmakefile.in` (regenerate the GNUmakefile), or it is neither built nor installed.

## Share a backend with the preference pane, do not copy it

When a pane (Energy, Sound) and an extra change the same setting, both must show the same list and use the same privilege path: `Libraries/SoundBackend`, `Libraries/CPUGovernorBackend` and so on (pattern in settings-persistence.md). Extra side: `Battery_BUNDLE_LIBS += -lCPUGovernorBackend` with `-I/System/Library/Headers/CPUGovernorBackend`. Switching the governor goes through `sudo tee`: do it on a background queue, it can take a while.

## Never block the menu bar

- No exec (`nmcli`, `ifconfig`, sysctl tools, `sudo`) and no network I/O synchronously in `-menu`, `-menuExtraWillOpenMenu` or `-menuExtraDidLoad`. NetworkBackend has no cheap local reads: `isAvailable`, `isWLANEnabled`, `scanForWLANs`, `connectedWLAN` are all process execs (nmcli on Linux, ifconfig in BSDBackend), a second or more. SSID fallbacks and captive-portal checks too. `-menu` renders cached state only.
- A background block needs `@autoreleasepool` (dispatch threads have none).
- Check action handlers: `WLANExtra -updateState` still executes backend calls on the main thread after some actions; do not add callers, move them to the refresh path.

## The WLAN refresh: keep it one path

- `-refreshAsyncForMenuOpen:` serves both the timer (every `kWLANRefreshTicks`th tick) and `menuExtraWillOpenMenu`, which resets the tick counter so no second scan follows at once.
- `_refreshInFlight` coalesces concurrent requests into one scan; `_menuOpenPending` remembers that a menu open arrived during a tick scan, so its extra work (SSID fallback, captive check: menu open only) still runs. Clear the flags on exceptions, or the extra never scans again.
- `-refreshAfterCommand` queues one more refresh if one is in flight, since it began before the command finished.
- Capture `backend` on the main thread before `dispatch_async` (`menuExtraWillUnload` nils it).
- The connected network comes from the scan result, `connectedWLAN` as fallback; an empty scan keeps the known connection; the list is assigned through `WLANMenuListPolicy`; repaint the icon only on change.
- The periodic tick scans even while connected (live signal). That contradicts the energy rule below; ask the maintainer before changing it either way.

## Empty results never replace a cached list

A WLAN list vanished while connected because an empty scan overwrote it. Empty scans while associated are normal: many drivers suppress off-channel scanning. `WLANMenuListPolicy +networkListAfterScan:cachedList:connected:` (empty never replaces non-empty) is used at every assignment. Any refresh whose source can legitimately return nothing must not wipe known-good data.

Energy: an active scan takes the radio off its channel (power draw, small risk to the live link); a cached list is free. Prefer refreshing on menu open over a periodic scan while connected.

## Timers while a menu is open

Menu tracking runs the run loop in `NSEventTrackingRunLoopMode`; a default-mode timer is silent until the menu closes:

```objc
[[NSRunLoop currentRunLoop] addTimer:t forMode:NSDefaultRunLoopMode];
[[NSRunLoop currentRunLoop] addTimer:t forMode:NSEventTrackingRunLoopMode];
```

For a submenu that updates while open, create it in `menuWillOpen:` and invalidate in `menuDidClose:` (Clock "Global" submenu, 60 s). In a long-lived host never invalidate and re-add per event in a mode that may not run: invalidated timers stay in that mode's list until it runs (gnustep-memory-debugging).

## A build of `-menu` must never touch the previous build's objects

MenuExtraManager hangs every returned menu off a new menu bar item, is the delegate of each, and on `menuNeedsUpdate:` asks for a fresh menu while the previous one is still attached. `replaceMenu:withMenu:` does not swap menus: it moves the fresh items into the old menu and removes the old ones.

So a submenu kept across builds fails either way. Handing it to the new item raises "submenu already has supermenu" (GSMenuExtraInstance turns that into nil: empty dropdown). Detaching it first (`[oldItem setSubmenu:nil]`) makes the old menu run `itemChanged:` -> `update` -> `menuNeedsUpdate:` -> `[provider menu]` re-entrantly (`_needsUpdateGuard` only stops nesting inside the manager) -> the old items are freed while the outer build is inside `setSubmenu:` on one of them: Menu crashes, and the supervisor restarts it again and again (backtrace ends in `gw_setSubmenu:` in `MenuItemSubmenuSwizzle.m`).

Rule: build everything fresh on every `-menu`; delegate callbacks act on the menu they are handed; remember only the open submenu, for the timer. `ClockExtra -menu` is the reference; `t_ClockMenu` replays the manager's build order including the re-entrant delegate. The manager skips `menuNeedsUpdate:` for a menu that is on screen, so an open submenu is not rebuilt under the pointer: fresh data shows at the next open.

Selector aside: that swizzle compares `savedAction != @selector(submenuAction:)` by pointer. With libobjc2 typed selectors a SEL stored by libgnustep-gui can differ from a bundle's untyped one; `sel_isEqual` is the reliable comparison.

## NSMenuDelegate conformance trap

This GNUstep's `NSMenuDelegate` has no `@optional` section, so declaring `<NSMenuDelegate>` on a partial implementation warns. Do not declare it; cast at the call site, `[submenu setDelegate:(id<NSMenuDelegate>)self];`, with a comment why (MenuExtraManager and ClockExtra do).

## World clock presentation (design decision)

The Clock's "Global" submenu groups by UTC offset with one representative city per offset, marks the user's zone, and sorts by offset relative to it (earlier, me, later). Alphabetical by abbreviation was rejected: abbreviations collide (two "CST") and related zones scatter. Pure logic in `WorldClockList +worldClockEntriesForDate:userTimeZone:` (curated city table); test with a fixed date.

## ARC check

Before assuming a file is ARC: `grep -nE 'release\]|retain\]|autorelease\]|dealloc' File.m` and the GNUmakefile's `-fobjc-arc`.

## Related

Hardware keys handled in Menu: hardware-keys.md. Root work and sleep inhibitors: privileged-helper.md. A dropdown that never opens again: gnustep-debugging. Closed submenus rebuilt in a storm: gershwin-performance.
