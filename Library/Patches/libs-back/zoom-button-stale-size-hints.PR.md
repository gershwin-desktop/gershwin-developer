A window is created with one style and given its final one with `-stylewindow::`. If the first style is not resizable, `setNormalHints()` has already published equal min and max sizes (the workaround for window managers that ignore the non-resizable flag), and nothing publishes the hints again once the style is resizable, so a window manager sees a fixed-size window and hides its zoom button.

Reproduced with the new `Tests/x11/stylehints.m` (`cd Tests && xvfb-run -a gnustep-tests x11/stylehints.m`), with the backend bundle from this tree:

```
master:     Failed test: ... a window given a resizable style is no longer published as fixed size
with patch: 2 Passed tests
```

`-stylewindow::` now calls `setNormalHints()` after updating the size hints for the new style. Tests/x11 frameextents, reparentoffsets and decorationfallback still pass.

cc @pkgdemon

Upstream: https://github.com/gnustep/libs-back/pull/259 (branch probonopd:fix-zoom-button-stale-size-hints)
