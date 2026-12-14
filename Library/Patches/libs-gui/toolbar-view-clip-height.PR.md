On every change of width the window decoration sizes the toolbar view to a height of 100, reloads it and sets the real height back. The clip view autoresizes along, and where the toolbar height is fractional (an icon-only toolbar at `GSScaleFactor` 1.5 is 42.27 high) it ends up a little shorter than the toolbar view, which cuts off the top of the items. At a scale factor of 1 the heights are whole numbers and nothing is lost, so the new test `Tests/gui/NSToolbar/clipViewHeight.m` only fails when run at a fractional scale:

```
$ cd Tests && xvfb-run -a gnustep-tests gui/NSToolbar/clipViewHeight.m
$ xvfb-run -a gui/NSToolbar/obj/clipViewHeight -GSTheme GNUstep -GSScaleFactor 1.5

master:
Failed test:     clipViewHeight.m:103 ... the clip view keeps the height of the toolbar view through window resizes (40.6667 of 42.2705)

with the change:
Passed test:     clipViewHeight.m:103 ... the clip view keeps the height of the toolbar view through window resizes (41.2705 of 42.2705)
```

With `-GSScaleFactor 1` the test passes with and without the change. The change makes -[GSToolbarView resizeSubviewsWithOldSize:] set the clip view's height from that of the toolbar view inside its borders; with the change the clip view is one point lower than the toolbar view, which is the one point border -setBorderMask: already takes off. The other tests in Tests/gui/NSToolbar give the same results with and without it.

cc @pkgdemon

