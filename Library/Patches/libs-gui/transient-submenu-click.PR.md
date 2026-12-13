With `NSMenuInterfaceStyle` set to `NSWindows95InterfaceStyle`, a context menu ignores the release of the right click that opened it. When the pointer then moves into one of its submenus, `-_trackWithEvent:startingMenuView:` starts over in the submenu and ignores one more release, so the first click on a submenu item does nothing and a second click is needed.

`Tests/gui/NSMenuView/transientSubmenuClick.m` opens a context menu with a submenu, releases the opening click, moves the pointer onto the first submenu item and clicks it once; a second click is posted only if tracking is still running 2 seconds later. Against master:

```
Passed test:       transientSubmenuClick.m:140 ... the context menu and its submenu are transient
Passed test:       transientSubmenuClick.m:182 ... the submenu item was chosen
Failed test:       transientSubmenuClick.m:184 ... one click on a context submenu item chooses it
```

and with this change:

```
Passed test:       transientSubmenuClick.m:140 ... the context menu and its submenu are transient
Passed test:       transientSubmenuClick.m:182 ... the submenu item was chosen
Passed test:       transientSubmenuClick.m:184 ... one click on a context submenu item chooses it
```

`clickOutside.m`, `menuBorderRadius.m` and `menuItemAreaInsets.m` in `gui/NSMenuView` pass the same with and without the change.

Tracking that moves into a submenu or back to an ancestor menu now passes on, through the new `finishOnMouseUp:` argument, whether the next release already ends it. #943 calls the old selector in its test; whichever of the two is merged second needs that one line adjusted.

cc @pkgdemon
