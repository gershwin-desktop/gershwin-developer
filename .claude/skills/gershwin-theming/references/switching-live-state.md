# State a theme leaves behind, and delivering the switch

## What a theme hands to live objects

`-[GSTheme activate]` marks windows for display and nothing else. Everything a
theme has put **into** an object stays there across the switch:

| given out by | stays behind |
|---|---|
| `standardWindowButton:forStyleMask:` | the buttons a window got when it opened |
| a swizzled `orderFront:` | a resize grip parked in the content view |
| `drawFocusFrame:` | a focus overlay view on the content view |
| a swizzled `NSProgressIndicator` | a hosted progress view drawn in its place |
| `[image setName:]` | every icon name the theme took over |
| a swizzled `+[NSFont systemFontOfSize:]` | the face of every piece of text |

GNUstep never rebuilds those. `GSStandardWindowDecorationView` even observes
`GSThemeDidActivateNotification`, but only calls `-updateRects` - it never asks
for new buttons.

So the bundle needs one watcher, registered in `+load`, that runs on
**every** `GSThemeDidActivateNotification` whatever theme posted it, and puts
each of those back according to the theme that is now current:

```objc
+ (void) load
{
  [[NSNotificationCenter defaultCenter] addObserver: self
    selector: @selector(themeDidActivate:)
        name: GSThemeDidActivateNotification object: nil];
}
```

For each window: rebuild the title bar buttons from
`[NSWindow standardWindowButton:forStyleMask:]` (which asks the current theme),
add or remove the grip and the overlay depending on the flag, walk the view
tree for the controls the theme hosts a view inside, and redisplay. A window
whose frame view is not a `GSStandardWindowDecorationView` is decorated by the
backend and has no buttons to rebuild.

Schedule one full `[window display]` on the **next run loop pass**
(`performSelector:withObject:afterDelay:0.0` in the common modes) as well: other
observers of the same notification re-measure their contents after yours runs,
and a relayout only invalidates the items themselves.

## Menus

Three separate things go wrong, all worth knowing before debugging one of them.

**Cached cell widths.** `NSMenuItemCell` caches the width it measured, and
`-[NSMenuView _themeDidActivate:]` only does `[[self menu] sizeToFit]` - the
menu's **own** representation. A menu bar held by a foreign view (Menu.app's
`AppMenuView` is a subview of its widget, not the menu's `_view`) is never
re-measured, so it keeps the widths of the theme that has gone and clips key
equivalents and submenu arrows off the right-hand edge. Re-measure from the
watcher: for every `NSMenuView` reachable, `setNeedsSizing: YES` on each cell,
then on the view, then `sizeToFit`. `NSMenu` creates its `NSMenuView` in
`-init`, so recursing through `[[item submenu] menuRepresentation]` is safe and
reaches menus that have never been opened.

**The in-application menu bar.** A theme served by an external menu bar hides
the application's own with `modifyRect:forMenu:isHorizontal:` returning
`NSZeroRect` and `proposedVisibility:forMenu:` returning NO. Two asymmetries:

- `-[NSMenu setMain:]` displays a menu that is not showing yet and **never
  hides one that is**. Coming back from a theme that showed the bar, close it
  explicitly in `-activate`.
- Going the other way, nothing re-establishes it, because the incoming theme's
  `setMain:` finds a menu it believes is already handled. Call
  `[[NSApp mainMenu] setMain: YES]` at the end of `-deactivate`.

**Connect the IPC before `[super activate]`.** `[GSTheme activate]` calls
`[[NSApp mainMenu] setMain: YES]`, which asks `proposedVisibility:forMenu:`
while the bar is being re-established. Answering "visible" because the menu
server is not reached yet maps the application's own bar on top of the global
one for the rest of the session. Start the connection first, then call super.

Symmetrically, `-deactivate` has to withdraw this application from the menu
server (`unregisterWindow:clientName:` for every window, then
`unregisterApplication:`) and drop the registered DO name, or the instance a
later switch builds cannot claim `MenuClient.<pid>` and is invisible to the
menu bar.

## Colors, images and fonts the theme takes over globally

**The color list.** `+[NSColor themeDidActivate:]` completes a theme's system
color list with the default colors the theme omits. A list loaded from a
bundle in `/System` is not editable, so that raises
`NSColorListNotEditableException`, the activation is **cut short before
`NSSystemColorsDidChangeNotification`**, and every application logs it on every
switch. Return a copy that accepts the additions:

```objc
- (NSColorList *) colors
{
  NSColorList *list = [super colors];
  if (list == nil || [list isEditable]) return list;
  /* copy every key into [[NSColorList alloc] initWithName: [list name]] once,
   * and drop the copy in -activate so it follows the bundle. */
}
```

**Image names.** `[old setName: nil]; [new setName: registered];` is
irreversible: the name now belongs to the theme's drawing for good, and after
switching away the desktop shows whatever GNUstep falls back to instead of the
incoming theme's icons. Keep the displaced image (retain it **before** taking
the name away, which is what releases it) and put it back in `-deactivate`.
Record only the first time, or a second activation records the theme's own
drawing as the image to restore.

**Font faces.** A theme that swizzles `+[NSFont systemFontOfSize:]` and friends
keeps serving its faces forever. Symptom after switching away: every label in
the application is set in the old theme's face while everything else already
looks like the new theme. The guard belongs in the one helper all those class
methods funnel through, so it is a single line.

## Getting the switch to the running applications at all

`+[GSTheme setTheme:]` only ever runs in a process that hears about the change.
Two gaps:

- **An application that started on the default theme never hears anything.**
  GSTheme registers its `NSUserDefaultsDidChangeNotification` observer inside
  `+setTheme:`, in the branch taken only when the theme actually changes - and
  at start-up `+initialize` calls `+defaultsDidChange:`, which for
  `GSTheme = GNUstep` changes nothing. Such an application keeps its theme for
  the whole run. Fixed by registering the observer in `+initialize`
  (`/Developer/Library/Patches/libs-gui/theme-follows-default-change.patch`).
  An equivalent fix has `+preferenceDidChange:` call `+defaultsDidChange:`;
  check whether the pinned libs-gui already has either.
- **Nothing posts the distributed notification.** With only the defaults
  written, applications pick the change up when they next re-read their
  defaults by themselves, driven by `GSHousekeeping` - up to 30 seconds, and
  the desktop changes piecemeal, window by window. The Themes preference pane
  now posts `GSThemePreferenceDidChangeNotification`; `+preferenceDidChange:`
  synchronizes, which posts `NSUserDefaultsDidChangeNotification` locally, and
  the switch lands in about a quarter of a second.

**Theme identity is `[name lastPathComponent]`.** `/Developer/.../Eau.theme`
and `Eau` are the same theme to `+defaultsDidChange:`, so you cannot switch
between an installed theme and a build-tree copy of the same name - the write
is silently a no-op. Pick one path and stay with it for a whole test run.

## What still does not follow a theme change

Know these before spending time on them:

- **Menu.app** keeps an application's last menu on screen after that
  application stops publishing, until focus moves to another application.
  `-[AppMenuWidget handleFocusChange:]` deliberately keeps a menu on a
  same-PID reload, to survive transient nil loads.
- **Workspace's Dock** holds the `NSImage` objects it resolved earlier;
  `FSNodeRep` clears its own icon cache on theme activation, the Dock's icon
  views do not re-fetch.

gershwin-windowmanager does follow: it observes
`GSThemeDidActivateNotification` and re-reads the titlebar height, frame inset
and artwork (`-[URSHybridEventHandler redecorateManagedWindows]`).
**Check the argument conventions of a duck-typed theme contract against the
stock implementation, not only against one theme**: `-drawWindowBorder:...state:`
takes an input state, and passing a `GSThemeControlState` makes GSTheme index a
three-element array out of bounds.
