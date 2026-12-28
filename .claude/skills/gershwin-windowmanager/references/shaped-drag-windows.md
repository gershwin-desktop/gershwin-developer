# Shaped windows that follow the pointer or fly to a target

For a custom drag image, floating icon or overlay that shows a rectangle of
leftover screen, changes look mid-drag, loses parts of a label or sits off the
pointer (especially at GSScaleFactor != 1). Examples:
`gershwin-workspace/FSNode/FSNIconDragSession.m`, `libs-gui/Source/GSDragView.m`.
`NSImage *FSNShapeableImage(NSImage *picture, CGFloat scale)` (FSNode,
`FSNFunctions.h`) builds a suitable image: draw the picture in points with
lockFocus, pass `[[window screen] userSpaceScaleFactor]`, feed the result to
`restrictWindow:toImage:`. It walks pixels through NSColor, so use it once per
window, not per hover frame: draw hover changes on top and keep the outline.

## Build the image so the X shape fits

libs-back's `-[GSDisplayServer restrictWindow:toImage:]` shapes from the image's
bitmap, pixel for pixel, keeping alpha > 158/256 (`ALPHA_THRESHOLD`,
`XGServerWindow.m`).

- The image must hold an `NSBitmapImageRep`. A lockFocus-cached image has none:
  no shape, rectangular window.
- The window is points x GSScaleFactor pixels, so the bitmap must be device
  size: draw into a lockFocus image in points, grab with
  `initWithFocusedViewRect:`, resample into a new rep of
  `lrint(w*scale) x lrint(h*scale)`, then `[bitmap setSize: pointSize]`.
- Without a compositor a pixel is shown or not: make alpha binary (below the
  threshold fully transparent, else blended over white to opaque), or translucent
  plates and soft edges show screen leftovers. Draw label plates solid; a
  translucent plate vanishes leaving only thin text.
- `+[NSGraphicsContext graphicsContextWithBitmapImageRep:]` does not work in
  libs-back (crashes in cairo); use lockFocus plus `initWithFocusedViewRect:`.

## The window

- Borderless, `NSBackingStoreNonretained`, `NSPopUpMenuWindowLevel`, clear
  background (as GSDragView).
- Call `restrictWindow:toImage:` BEFORE the first `orderFront:`; a window shown
  unshaped once keeps showing what was under it.
- Take the pointer offset at mouse-down in window base coordinates; later it can
  be a frame behind.
- Use the floating window from the first movement, over the home view too, and
  leave originals in place until the drop, so the item never changes looks.
- A custom `nextEventMatchingMask:` loop must include `NSAppKitDefinedMask` and
  `[NSApp sendEvent:]` those, or uncovered and spring-loaded windows never redraw
  until the drag ends.

## Fly to a target (Move to Trash)

Reference: `gershwin-workspace/Workspace/GWTrashFlightPath.m` (math) and
`GWTrashFlight.m` (window and timer).

- One shaped overlay window for ALL icons of one operation, not one per icon.
- Cubic Bezier from source to target, bowed off the chord by about 0.30 of the
  distance, upward for mostly horizontal paths so it arcs over windows.
- Smoothstep easing. A 60 Hz NSTimer computes the position from ELAPSED time,
  not a per-tick increment, so a stalled tick catches up.
- Hide the source representations when the flight starts; restore them ONLY if
  the operation is refused (restoring on flight end flashes the icon).
- Read the target rect from the Dock's Trash icon at flight time.
- Measure it from a recording (gershwin-compositor, animation measurement).

## App or compositor?

The WM composites by default (`-dc` turns it off) and honors XShape. When a
shape looks wrong:

- `xwininfo -id W -shape` or `XShapeGetRectangles` shows the server's shape. Right
  shape but rectangle on screen: compositor.
- Control: a small Xlib program with an override-redirect red window and a
  circular `XShapeCombineMask`, moved over an `xmessage`, with and without `-dc`.
- `import -window root` shows what was painted; do not dismiss a rectangle as a
  screenshot artifact. `xwd -id` shows only that window's pixmap and looks fine
  either way.
- In the compositor, cache the shape region RELATIVE to the window and place it
  through the clip origin; screen coordinates go stale on move paths that skip
  the configure handler.
