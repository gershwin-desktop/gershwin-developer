GSDragView: size the drag window in device pixels

At a scale factor other than 1 (e.g. `GSScaleFactor 1.25`) the image of a drag that leaves the application is cut off on every side and shown as a rectangle instead of in its shape. `-_setupWindowFor:mousePosition:imagePosition:` sets the window frame to the image size, which is in points, while window frames (and `iPoint`) are in device pixels, so the window comes out too small by the scale factor and the shape made from the image no longer fits it.

![drag image at GSScaleFactor 1.25, without and with the change](IMAGE_URL)

The new test `Tests/gui/GSDragView/scaleFactor.m` sets `GSScaleFactor` to 1.5 and sets the drag window up for a 40x30 image:

```
without the change:
Passed test:     scaleFactor.m:52 ... drag window uses the GSScaleFactor of the test
Failed test:     scaleFactor.m:60 ... drag window is the image size in device pixels (got 40x30)
Failed test:     scaleFactor.m:62 ... drag view covers the image in points

with the change:
Passed test:     scaleFactor.m:52 ... drag window uses the GSScaleFactor of the test
Passed test:     scaleFactor.m:60 ... drag window is the image size in device pixels (got 60x45)
Passed test:     scaleFactor.m:62 ... drag view covers the image in points
```

The change converts the image size with `-frameRectForContentRect:`, which applies the user scale factor unless `NSUnscaledWindowMask` is set, before setting the frame; at a scale factor of 1 nothing changes.

cc @pkgdemon
