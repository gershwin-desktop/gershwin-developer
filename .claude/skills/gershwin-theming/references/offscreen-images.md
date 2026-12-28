# Drawing offscreen with NSImage, tinting and resizing

Anything that renders theme artwork into an NSImage to get its pixels (the WM
does this for every titlebar) runs into two GNUstep behaviors:

- **Every `-lockFocus` on an image that has no cache yet creates an X
  window.** GNUstep cannot draw into a plain bitmap: libs-back's `GSContext`
  accepts only an NSWindow as destination, so
  `+[NSGraphicsContext graphicsContextWithBitmapImageRep:]` does not work, and
  `-lockFocus` backs the image with an `NSCachedImageRep`, whose `GSCacheW` is
  a real (unmapped) NSWindow and X window. A new NSImage per render means an X
  window created and destroyed per render. Reuse one image per size instead, and fill the whole image with
  `NSCompositeCopy` of `clearColor` first so nothing of the last render stays.
- **`-TIFFRepresentation` adds the bitmap it makes to the image**
  (`addRepresentation:`) when the image has no bitmap rep. Code that then
  looks for an `NSBitmapImageRep` in `[image representations]` gets that
  stale bitmap on every later render of a reused image: e.g. all titlebars show
  the first one's title. Read the pixels while the image is still focused
  instead:

  ```objc
  [image lockFocus];
  /* draw */
  NSBitmapImageRep *bitmap = [[NSBitmapImageRep alloc] initWithFocusedViewRect:
                                 NSMakeRect(0, 0, size.width, size.height)];
  [image unlockFocus];
  ```

  That is what `-TIFFRepresentation` does inside anyway, minus the TIFF
  encode and decode. With the cairo backend the data is premultiplied
  ARGB turned into RGBA byte order.

- **To resize an image, do not draw it at all.** Scaling an icon down for a
  menu or a list needs no context and no window: take the biggest
  `NSBitmapImageRep` of the image, average its pixels into a new bitmap rep
  of the size wanted, and build an NSImage around that. Pure C over
  `-bitmapData`, so a thousand icons cost neither an X window nor a
  graphics context. Handle what icons really are: 8 or 16 bits per sample,
  gray or color, with or without alpha (`-bitsPerSample`, `-samplesPerPixel`,
  `-hasAlpha`, `-isPlanar`), and hand back the original untouched for
  anything that does not match, so a picture is never lost to a resize.
  Avoid `-colorAtX:y:` for this: a 1024x1024 icon is a million calls.

- **To tint a glyph (white icon on a dark selected fill), render it once
  and paint through its alpha.** GNUstep's NSImage has no `isTemplate`, and
  app glyphs are often custom `NSImageRep` subclasses whose `-draw` sets a
  hard-coded color and strokes a path (custom choice-icon and glyph reps), so there is no bitmap to recolor and no color
  to override. What works for every rep kind (Eau `EauInsetGlyph.m`):

  ```objc
  white = [[NSImage alloc] initWithSize: size];   /* same size: same pixels */
  [white lockFocus];
  [image drawInRect: rect fromRect: NSZeroRect
          operation: NSCompositeSourceOver fraction: 1.0];
  pixels = [[NSBitmapImageRep alloc] initWithFocusedViewRect: rect];
  if (isDarkMonochrome(pixels))   /* decide BEFORE painting */
    {
      [[NSColor whiteColor] set];
      NSRectFillUsingOperation(rect, NSCompositeSourceIn);
    }
  [white unlockFocus];
  ```

  The cache window is backed at device resolution, so a vector glyph
  stays as sharp at GSScaleFactor 1.5 as the dark original. Decide "glyph or full-color icon" from the pixels:
  every pixel with alpha >= 0.1 has chroma (max-min of RGB) <= 0.12 and
  brightness <= 0.6. Cache the result per image AND scale factor with
  `objc_setAssociatedObject` (one hidden X window per glyph, once), and
  cache the "not a glyph" answer too (`NSNull`).
- **Getting a different image into a control libs-gui draws itself:**
  libs-gui's `-[NSSegmentedCell drawSegment:inFrame:withView:]` draws the
  segment image inline. Swizzle it, and around the call to the original
  `-setImage:forSegment:` the tinted copy, then put the original back.
  That setter only assigns (no `setNeedsDisplay`), so there is no redraw
  loop, and the original method still does all the drawing.

Count the windows with a breakpoint on
`_i_NSCachedImageRep__initWithSize_pixelsWide_pixelsHigh_depth_separate_alpha_`
(the ObjC-selector form of the breakpoint stays pending for this method) and
`bt 8`; group by the caller frames.
