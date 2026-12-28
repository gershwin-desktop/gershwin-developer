# Sheets: an effect that clips, outlives unmap and waits for content

The client only marks the window; the WM does placement, following, stacking, no
titlebar, focus and the slide (`SHEETS.md`, `ARCHITECTURE.md`). The marking
contract is in gershwin-windowmanager (attached windows).

## Client side

A sheet has `WM_WINDOW_ROLE` = `sheet` plus `WM_TRANSIENT_FOR`; geometry is
inferred by the WM, never passed. GershwinBehaviors sets the role in the
XGServer order-window path from `[[w parentWindow] attachedSheet] == w` and
removes it when the window is reused. libs-gui's `-beginSheet:` alone only sets
`WM_TRANSIENT_FOR` and centers.

## WM side

- `URSSheetController` handles map and configure requests of sheets before
  XCBConnection, maps them undecorated and focused and follows the parent on
  ConfigureNotify. Foundation-only: `URSSheetRegistry` (parent and sheet),
  `URSSheetLayout` (x centered, y below the parent's titlebar),
  `URSSheetSlideEffect` (0.25 s, cubic ease-out in, ease-in out);
  `test-sheets`.
- Focus: FocusIn on a parent with a sheet forwards to the sheet; the sheet's
  FocusIn draws the PARENT's titlebar active. Select
  `XCB_EVENT_MASK_FOCUS_CHANGE` on sheet windows explicitly. A dismissed sheet
  returns focus to the parent; at unmap X may already have moved it to root, None
  or PointerRoot, treat all as "the sheet had focus". A parent restored from
  minimize while already focused: the sheet maps late, pass focus again.
- Parent unmap (minimize, hide) hides its sheet; remap shows it without a slide.
- WM start: frame all ordinary windows first, then attach marked sheets;
  one pass frames a sheet as a dialog.

## Effect mechanics

- `-clipRectForWindowRect:`: the only screen area picture and shadow may cover
  (the sheet emerges from under the titlebar).
- `-replacesRunningEffect` lets a sheet dismissed mid-slide slide back at once.
- `-setKeepsContentAfterUnmap:forWindow:` names the window pixmap
  (`xcb_composite_name_window_pixmap`, renamed on every picture remake) and
  paints from it, so a slide-out plays after unmap. One pixmap per window: opt in
  per window.
- A map-time effect would slide an empty picture: `paintWindow:` resets
  `animationStart` and paints nothing for a viewable, undamaged window mapped
  less than 3 s ago.

## Keep the parent until the attached window is gone

The parent's unmap and the sheet's are separate events on separate windows, and
`-unmapWindow:` frees a picture at once unless that window has a held effect. A
plain close of a parent with a sheet up otherwise removes the parent before the
slide ends.

- `-holdWindow:acrossUnmapForDuration:` (takes the top-level frame) plays a no-op
  `URSHoldLastFrameEffect` with keeps-content set. Call it from
  `-windowWillUnmap:` where the attached window's dismiss effect starts, with a
  duration a margin longer than that effect. It must run before the parent's own
  unmap. The same applies to anything else whose presence depends on the
  dismissed window.
- Keeping resources is not enough: a window picture is a live
  `IncludeInferiors` view and empties on unmap while the shadow (own pixmap)
  stays, leaving a shadow around nothing. The hold therefore freezes the content
  like `captureCloseSnapshotForWindow:`. Capture only if the hold actually
  started (`cw.animating`); in `finishAnimationForWindow:`, if the window is
  still on screen (sheet dismissed without closing), free the snapshot and set
  `pictureValid` / `needsPictureCreation` so it paints live again.

## Verify

- A raw X client cannot test this (unmapping tears the frame down). Use a small
  AppKit probe: `beginSheet:completionHandler:`, then `endSheet:` and `close`,
  closing the parent a few hundred ms later. Confirm the path with
  `xprop -id <sheet> WM_WINDOW_ROLE WM_TRANSIENT_FOR`.
- Capture around 50 fps with `XGetImage` (`import` in a loop is too slow) and
  count DARK GLYPHS inside the content area: a blank body and a populated one
  both differ from the wallpaper, so pixel-difference counts mislead.
- Count a sheet only when viewable (a hidden one still exists). Restart the WM
  with a sheet up: no framed copies, geometry unchanged.
- `drive_ui press Return` may not reach a focused sheet where a real X key does.
