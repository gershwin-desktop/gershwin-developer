# Scrolling image grids

Example: `gershwin-components/AppGarden/` (Services/AGImageCache.m,
Views/AGAppGridView.m, Controllers/AGMainWindowController.m,
Tests/appgarden.uitest): 1000+ items, large PNG icons.

## Memory grows without bound

- Cause: libs-base `NSCache` evicts only objects implementing
  NSDiscardableContent; NSImage does not, so `countLimit`/`totalCostLimit` are
  no-ops.
- Fix: own LRU keyed by URL with byte budget (`AGImageMemoryCache`: dicts of
  images and costs, use-ordered keys, evict head, keep newest; main thread
  only). Cost = `bytesPerRow * pixelsHigh`.
- Downscale in the decode `NSOperation` to 2x the largest display size
  (256 px; a 512 px icon is 1 MB plus a cached `GSCacheW` window). No off-main
  resampling API is safe: box filter over 8-bit meshed RGB/RGBA
  `NSBitmapImageRep` (`AGDownscaledBitmap`); leave other formats. Disk cache
  keeps original bytes.
- RSS stays high after eviction: glibc per-thread arenas keep freed buffers
  (`pmap -x` anon blocks, `Private_Dirty`). Judge by
  `drive_ui get_full_tree | grep -c GSCacheW`, not RSS.

## Lazy loading

Request only visible range + look-ahead on clip-view
`NSViewBoundsDidChangeNotification` (the document view's bounds never change
while scrolling), cancel scrolled-past, remember dead URLs, coalesce
duplicates. Prove by counting disk cache files after a long scroll. Reset
offset (`scrollPoint:NSZeroPoint` in `setApps:`) on list change.

## Defaults override ignored by the app

A bundled app reads `$HOME/Library/Preferences/<CFBundleIdentifier>.plist`; a
bare tool reads `<processname>.plist` (so a probe tool proves nothing). Use
`defaults write <bundle id> AGFeedURL file:///...` with a plain value (no
`-string`). A fresh cache beats the override: wipe the cache dir in .uitest.

## Global menu shows stale enabled state

`validateMenuItem:` is not rerun on navigation (`drive_ui menu` shows Back
disabled). After each navigation:
`for (item in [[NSApp mainMenu] itemArray]) [[item submenu] update];`.

## Keyboard focus in a custom grid

- Up/Down/Tab from search field: custom field editor via
  `windowWillReturnFieldEditor:toObject:` overrides `moveUp:`/`moveDown:` and
  catches Tab in `keyDown:` (`insertTab:` is never called; key-view chain does
  not reach a plain NSView).
- Escape on a page without focusable view: container
  `acceptsFirstResponder`, make first responder, handle in `keyDown:`.
- The theme's NSSearchField clears itself on Escape (plan tests).

## Driving it (skill gershwin-ui-testing)

- `drive_ui click` uses `screen_frame`, off by the title bar height once the
  WM placed the window. `drive_ui capture`, read position from PNG, click with
  xdotool, re-capture before next click (window can move).
- Reach search with `menu_select "Edit/Find"` + `xdotool type`
  (`type --text` with `--class` in between is rejected).
- Modal NSAlert is invisible to `get_full_tree`: screenshot, click with
  xdotool.
- Off-viewport recycled cards do not exist, so `wait until "<name>"` matches
  only first rows; give the card view a `-title` for role-less queries.
- `run_uitest` launches only installed apps (`/System/Applications`).
