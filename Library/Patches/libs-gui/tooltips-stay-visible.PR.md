Tool tips can vanish while the pointer rests on their item, never show for some views, and flicker near the bottom right corner of the screen. Seen with a window holding several buttons, one of which rebuilds its tool tips from a timer.

Measured on a private Xvfb (the pointer stops on the item, then stays 4 s; times are from the pointer stopping):

```
                                           before                   with this PR
button while another view rebuilds its tips  shown 303 ms, gone 692 ms   shown 301 ms, stays up
button created with an empty frame           never shown                 shown 303 ms, stays up
long tip in the bottom right corner          shown 301 ms, gone 301 ms   shown 301 ms, stays up
```

The tool tip window is shared by all views, and -_endDisplay: took it down whenever any view removed, rebuilt or lost its tips, so one view refreshing its tips hid the tip of the view under the pointer. Near the bottom right corner the tip was pushed back onto the screen right under the pointer, so the pointer left the view for the tip, which hid it and showed it again on the next mouse move. -setToolTip: covered the bounds of the view at the time of the call, so a view created with an empty frame and sized later never had a tip area. -addToolTipRect:owner:userData: refused every rectangle while the delay timer of any tip was running.

Five commits, one per fix: only the view and rectangle that showed a tip hide it; rectangles are accepted while a tip is pending; whole-view tips follow the view's bounds (new bit in the flags of GSTrackingRect); the tip is placed above or to the left of the pointer when it would cover it; a key press hides the tip.

The three cases above were run with a small probe application, once against a libs-gui build from before this change and once against this branch.

cc @pkgdemon
