The window offsets learned from the window manager are cached per window style in `generic.offsets[16]`, indexed by `style & 15`. `NSUtilityWindowMask` is bit 4, so a utility panel shares its entry with an ordinary window that has the same titled/closable/miniaturizable/resizable bits. When the window manager draws a different (shorter) title bar on a utility panel, the offsets reported by the reparent are compared with the cached ones of the other window; in `XGServerEvent.m` a mismatch is only logged ("Ignore ... offset change") and never applied, so the panel keeps the wrong top offset.

Seen with a window manager whose utility panel title bar is shorter than that of a document window: after a resize the strip that the offset was too large by stayed unpainted.

The cache is now indexed by `style & GSOffsetStyleMask` (31, with 32 entries) at the three places that use it (`-_checkStyle:`, `-styleoffsets:::::` and the reparent handling).

Tested: libs-back built against current master and Tests/x11 frameextents, reparentoffsets and decorationfallback run under Xvfb (all pass, unchanged). I did not add a test: the cache entry is only filled for a utility panel by a real reparent of a window with a differing title bar, which the fake window manager of Tests/x11 does not do.

cc @pkgdemon

Upstream: https://github.com/gnustep/libs-back/pull/257 (branch probonopd:fix-utility-panel-offset-bucket)
