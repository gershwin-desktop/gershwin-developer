`-[CairoGState GSReadRect:]` sizes the returned image from the requested rect after the ctm, even when that rect reaches past the surface. The image comes back larger than the content that exists, with the content shifted by the part that is missing, so the bits do not match what was drawn (seen when an application applies its own scale transform inside an image cache's lock focus and the focused rect maps to more pixels than the cache holds). The art backend already clips such a request to the window.

New `Tests/cairo/readrect.m` (`cd Tests && xvfb-run -a gnustep-tests cairo/readrect.m`) draws the lower half of an 8x8 bitmap context and reads a rect that extends below it, with the backend bundle from this tree:

```
master:     2 Failed tests
with patch: 2 Passed tests
```

The rect is now intersected with the surface before it is sized. Tests/cairo bitmapcontextdraw, compatbitmap and bitmapcontextflush still pass.

cc @pkgdemon

Upstream: https://github.com/gnustep/libs-back/pull/261 (branch probonopd:fix-cairo-readrect-clip)
