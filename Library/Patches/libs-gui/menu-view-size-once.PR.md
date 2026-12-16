Title: NSMenuView: do not re-size the menu for every changed item

When a nib connects its menu items, every changed attribute of every item calls `-[NSMenuView itemChanged:]`, which calls `-setNeedsDisplayForItemAtIndex:`. That asks for the item rectangle, and since the view needs sizing again after each change, each call runs a full `-sizeToFit`. TextEdit does this 291 times while it starts, before any menu is on screen:

```
$ valgrind --tool=callgrind TextEdit.app/TextEdit -GSTheme GNUstep   # launch to idle
before: 706.5M instructions, -[NSMenuView itemChanged:] 81.7M inclusive
after:  645.3M instructions, -[NSMenuView itemChanged:] 0.6M inclusive
```

While the view still needs sizing, the whole view is now marked as needing display instead; it is sized once before it is drawn. Menus show the same items, titles, key equivalents and enabled state.

cc @pkgdemon

Upstream: https://github.com/gnustep/libs-gui/pull/1081 (branch probonopd:fix-menu-view-size-once)
