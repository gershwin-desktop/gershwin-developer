# Borderless windows with custom chrome

For apps that draw their own title bar, roll-up and resize grip (notes, HUDs,
widgets). Symptoms: window under the menu bar, reopens off screen or too large,
rolls up to the wrong edge, dead or inverted grip, jitter while resizing.
Worked example: `gershwin-components/Stickies` (`StickyNoteWindow.m`,
`StickyNoteView.m`, `StickyWorkArea.m`).

## Nobody constrains it

libs-gui constrains in `-orderWindow:relativeTo:` only if
`NSTitledWindowMask` is set, and the Gershwin WM does not reposition borderless
windows. A title bar under the menu bar can never be grabbed again. So the app
clamps: on title-bar drag clamp the top edge only (off the sides or bottom is
fine); on restoring a saved frame shrink first, then clamp all edges.

## The usable area

`-[NSScreen visibleFrame]` in stock libs-back is unreliable on X11: the
`_NET_WORKAREA` is applied only when the RandR output count is 1, counting all
connectors (a laptop with unused HDMI/DP outputs gets the whole screen; Xvfb has
one output, so tests pass), and with `NSMacintoshInterfaceStyle` the app's own
menu height is subtracted from an area that already excludes the menu bar.
`constrainFrameRect:toScreen:` inherits this. Gershwin patches it in
`/Developer/Library/Patches/libs-back/` (`screen-work-area-*.patch`): check the
installed libs-back carries them (see gershwin-display-scaling), and verify on
real multi-output hardware.

Where the unpatched behavior must be coped with, read `_NET_WORKAREA` directly as
`+[StickyWorkArea usableFrameOfScreen:]` does:

- `(Display *)[GSCurrentServer() serverDevice]`; raise if NULL (not X11). Link
  `-lX11`.
- 4 CARDINALs per virtual desktop, indexed by `_NET_CURRENT_DESKTOP`; Xlib
  returns them as `long`.
- Flip: `y = rootHeight - wa_y - wa_height` (root height from
  `XGetWindowAttributes`). Zeroing y is wrong with bottom panels.
- It spans all monitors: `NSIntersectionRect` with `[screen frame]`; per-monitor
  struts cannot be recovered. No property means nothing is reserved.
- Window and screen frames are device pixels at any GSScaleFactor, so use the
  pixel rect unchanged.

## Geometry (y grows upward)

"Keep the top edge" means keep `NSMaxY`.

- Roll up: `r.origin.y = NSMaxY(expanded) - collapsedHeight`.
- Unroll below the CURRENT title bar (it may have moved while rolled up):
  expanded size, x from the current frame,
  `y = NSMaxY(current) - expanded.height`; compute before clearing the collapsed
  flag if the helper checks it.
- Bottom-right grip with fixed top:
  `height -= dy; origin.y -= newHeight - startHeight`.
- Measure resize deltas with `[NSEvent mouseLocation]` (screen):
  `locationInWindow` moves with the origin you change (jitter). Title-bar drags
  using `locationInWindow` deltas are fine; they rely on exactly that.

## Chrome hit-testing

- In a flipped content view the title bar is `0..TITLE_BAR_HEIGHT` and the grip
  corner is `maxX, maxY`: triangle `(maxX,minY) (maxX,maxY) (minX,maxY)` of the
  handle square.
- A scroll or text view over the content eats the grip's clicks: override
  `-hitTest:` in the content view to return self for points in the handle
  (converted from the superview), else `[super hitTest:]`.
- Hide and disable the grip while rolled up.

## Saved frames

Save the expanded frame (below the current title bar) even when rolled up. On
load cap width and height to a share of the usable area (e.g. 80 percent, keeping
the top edge), clamp into it, then collapse. Old or larger-monitor frames
otherwise reopen unreachable. Clear saved state between buggy builds, or their
frames look like new bugs.

## Verify

In a slot: xdotool drags on the title bar, double-click to roll, drag the grip;
`xwininfo -id` absolute Y must equal the work area top from
`xprop -root _NET_WORKAREA`. Restore test: quit, edit the saved frame to lie
above the screen or be taller than it (plist via Python `plistlib`), relaunch.
Multi-output: print-only probe on real hardware logging `[NSScreen mainScreen]`
frame and visibleFrame next to `xprop -root _NET_WORKAREA` and `xrandr`.
Layout inside the window: see gershwin-ui-design.
