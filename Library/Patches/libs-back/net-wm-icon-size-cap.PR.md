`_NET_WM_ICON` is built from the application icon at its full size and set on every window of the application, panels included, and the X server keeps a copy for each window. An application icon stored at 512x512 costs 1 MB of server memory per window (`xprop -id <window> _NET_WM_ICON | wc -c`), although window managers and task bars show it at 16 to 64 pixels.

The icon is now reduced to at most 128 pixels on its longer side, keeping its proportions, by averaging the source pixels under each target pixel (weighted by alpha). Icons that are small enough are published unchanged.

New `Tests/x11/netwmicon.m` (`cd Tests && xvfb-run -a gnustep-tests x11/netwmicon.m`), run with the backend bundle from this tree:

```
master:     2 Failed tests (large icon not reduced), 1 Passed (small icon unchanged)
with patch: 3 Passed tests
```

cc @pkgdemon

Upstream: https://github.com/gnustep/libs-back/pull/260 (branch probonopd:fix-net-wm-icon-size-cap)
