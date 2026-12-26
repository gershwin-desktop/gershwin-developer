Cocoa applications observe `NSFontSetChangedNotification` to learn that the set of available fonts has changed; GNUstep only posts `GSFontManagerAvailableFontsDidChangeNotification`, so such code never hears about a refresh.

```
$ gnustep-tests gui/NSFontManager/fontSetChanged.m

# master
fontSetChanged.m: undefined symbol: NSFontSetChangedNotification

# with this change
Passed test: the notification has the name Cocoa uses
Passed test: refreshing the available fonts posts NSFontSetChangedNotification
Passed test: the font manager is the object of the notification
```

`-refreshAvailableFonts` now posts `NSFontSetChangedNotification` on the default notification center, with the font manager as the object, in addition to the existing GNUstep notification. It complements #960, which lets another process trigger the refresh.

cc @pkgdemon
