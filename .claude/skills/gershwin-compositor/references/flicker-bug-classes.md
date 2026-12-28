# Known compositor bug classes

Recognize these before debugging from scratch; keep the invariants when changing
the code.

## Fresh-region bookkeeping in paintAll:

`paintAll:` fills damage with background, composites bottom to top, adds each
repainted sub-rect to `freshRegion`, and composites shadows only inside it. A
window that `paintWindow:` skips (first-content gate after map, finished minimize,
missing picture) must NOT be added, or shadows above darken with every small
damage anywhere. `paintWindow:` returns whether it composited; keep that right on
every new early return.

Windows clip to `paintedBBox` intersected with their own rect, so `paintedBBox`
must not grow per window (only animating windows expand it for their union).
`freshRegion` gets the repainted sub-rect, never the window rect; a damage that
touches only a shadow yields an empty clip while `paintWindow:` still runs to
stage the ring.

## WM restart flicker

Without care a restart shows: clients unframed (unavoidable), only wallpaper,
windows popping in one by one, titlebars blinking as each adopted window is
focused. Invariants: `activateCompositing` maps the overlay (background None,
keeps the last picture) BEFORE redirecting; painting is held (`paintingHeld`,
checked in `addDamage:`, `performRepair`, `hasPendingDamage`) until adoption is
done and damage is quiet (`releasePaintingWhenSettled`, bounded); adopted windows
are drawn inactive and only the topmost focusable one is focused, once. All paint
goes through `performRepair`, so a hold needs only that gate.

## Hidden X window per titlebar render

GNUstep cannot draw into a bitmap; `-[NSImage lockFocus]` on an image without a
cache creates an `NSCachedImageRep` backed by a real unmapped X window. Creating
an image per render shows as floods of `cmsg _GNUSTEP_WM_ATTR` and `destroy` from
the WM's id base. Keep one image per titlebar size
(`+[URSThemeIntegration renderImageOfSize:]`; both render paths first fill the
whole image with NSCompositeCopy).

Trap when reusing: `-[NSImage TIFFRepresentation]` ADDS its bitmap to the image,
and code that reads the first `NSBitmapImageRep` then shows the first render
forever. Read pixels with `-[NSBitmapImageRep initWithFocusedViewRect:]` before
`unlockFocus` (cairo premultiplied data in RGBA byte order).

To count renders break on the `nm` symbol (a selector breakpoint stays pending):

```
break _i_NSCachedImageRep__initWithSize_pixelsWide_pixelsHigh_depth_separate_alpha_
commands
silent
bt 8
continue
end
```

then group frame `#3` lines with `sort | uniq -c`. Drive renders with
`xdotool search --name "^A$" windowactivate`. Compare old and new titlebars with
`compare -metric AE`; only transparent corner pixels may differ.

## Shadows missing after a restart

Shadows of 32 bit windows wait for `detectTransparentBackground:`, which returns
-1 while `cw.damaged` is NO, so a window considered "never drawn" gets no shadow
until it repaints (never, for static windows). Invariants: set
`compositingActive` and `paintingHeld` before `addAllWindows` (`addWindow:`
returns early while inactive); add existing windows through `addShownWindow:` (a
viewable window counts as drawn), also in lazy adds; mark every viewable record
drawn in `endPaintingHold`. Note `unregisterWindow:` on a client at
ReparentNotify drops the whole group including the frame's record.

## Windows move down a titlebar on every restart

The save-set reparents clients to root where their CONTENT was. Adoption must
subtract left and top of the `_NET_FRAME_EXTENTS` the previous WM left
(`adoptingExistingWindows` in `handleMapRequest:`); clients without it were never
framed. Check frame positions before and after several restarts with `pkill -9`
and SIGTERM, with a GNUstep app and an X client.

## Titlebars blink on Alt-Tab

- Keyboard grab release sends a FocusIn with mode `UNGRAB` to the old window.
  Titlebar state follows only mode `NORMAL` or `WHILE_GRABBED`.
- The FocusIn arrives after the app takes focus, so the switcher draws titlebars
  together with the raise
  (`+[URSThemeIntegration showTitlebarsWithActiveFrame:connection:]`).
- Redraw only titlebars whose state changes: the drawn state is recorded
  (`noteFrame:drawnActive:`, cleared by `forgetFrameBorder:`). Every new
  titlebar drawing path must use the render methods, or records go stale.

Measure with `xdotool keydown alt keydown Tab keyup Tab keyup alt` (longer Alt
shows the switcher), about 1 s apart; print the mean gray of each titlebar strip
per frame (`-crop 600x18+X+Y -colorspace gray -format "%[fx:int(1000*mean)]"`):
a clean switch changes all strips in ONE frame. Use non-overlapping windows. Count
renders with dprintf on
`_c_URSThemeIntegration__renderGSThemeToWindow_frame_title_active_` and
`_c_URSThemeIntegration__renderGSThemeTitlebar_title_active_` (`_c_` class
method, `_i_` instance); expect 2 per switch regardless of window count.

## False signal: stale active titlebar on a new window

A just-mapped window can render with the previous window's active/inactive style
while `_NET_ACTIVE_WINDOW` and input focus already name it. It is intermittent
and predates any change you are testing: run many interleaved A/B samples before
blaming a change. Separate focus from paint: compare `xdotool getwindowfocus`
with `xprop -root _NET_ACTIVE_WINDOW` (mismatch: focus manager; match with wrong
pixels: paint) and drive focus both ways with `windowactivate`.
