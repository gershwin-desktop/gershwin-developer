NSMenuView: size pop-up menus by the heights of their rows

A pop-up menu whose theme draws separators lower than items (`-[GSTheme menuSeparatorHeight]`) opens in a window that is too high: `-setWindowFrameForAttachingToRect:onScreen:preferredEdge:popUpSelectedItem:` makes the window the height of one item times the number of items, counting each separator as a whole item. The menu view itself is sized by `-heightForItem:`, so the extra height stays empty, as a band of menu background above the first item (about 21 points per separator with a theme whose separators are 1 point high). The selected item is placed the same way, so an item below a separator does not cover the pop-up button but lies that much lower.

To reproduce, use a theme with `-menuSeparatorHeight` lower than `-menuItemHeight` and open a pop-up button whose menu has a few separators: the menu shows an empty band above its first item.

The test added here (`cd Tests && gnustep-tests gui/NSMenuView/popUpSeparators.m`, under Xvfb) attaches a menu with five items and two separators under a theme whose separators are 1 point high. Master 8f804fd:

```
Failed test:     popUpSeparators.m:74 ... two separators make the menu window two separator heights higher
Failed test:     popUpSeparators.m:80 ... the selected item below a separator covers the pop-up button
```

With this change both pass. The window is now as high as `-totalHeight`, and the selected item is placed by the heights of the rows above it (`-heightForItem:`). The NSMenuView, NSMenu, NSMenuItem, NSPopUpButton and NSPopUpButtonCell test groups give the same results as on master otherwise (`menuItemAreaInsets.m` fails here on master too, because the machine's theme is not GSTheme's own).

cc @pkgdemon
