A view that names its pages only through the older -knowsPagesFirst:last: is paginated automatically, because the default -knowsPageRange: ignores it, and subviews of a printed view that rebuild their coordinates look up the window and scroll view the view sits in on screen and print in the wrong place.

The new tests print such a view to PDF. On master:

```
$ cd Tests && gnustep-tests gui/NSPrintOperation/paged.m
Failed test:  paged.m:117 ... the three named pages are printed (1 drawn)
Failed test:  paged.m:143 ... a subview of the printed view lands where it sits in the view (at {x = 50; y = 352; width = 200; height = 100})
      2 Passed tests
      2 Failed tests
```

With the change:

```
Passed test:  paged.m:117 ... the three named pages are printed (3 drawn)
Passed test:  paged.m:143 ... a subview of the printed view lands where it sits in the view (at {x = 50; y = 632; width = 200; height = 100})
      4 Passed tests
```

The default -knowsPageRange: now asks -knowsPagesFirst:last:, and the view being printed is treated as the root of its page when its coordinates are rebuilt, as it already is when it has no window. Run on Xvfb with `-GSTheme GNUstep -GSScaleFactor 1`. The margin offset and NSPrintTotalPages for views that name their pages are left to #1036, which fixes those.

cc @pkgdemon
