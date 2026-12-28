# Overdraw: bold, smeared or doubled UI

"Bold" labels are nearly always the same anti-aliased glyphs painted twice
without the background between. Opaque content (text in white fields,
pictures) stays crisp; that contrast is the clue. Often only at fractional
GSScaleFactor.

## 1. Confirm read-only

- `xwininfo -root -tree` for windows, `import -window <client id>` (not the
  frame) for pixels, `drive_ui --pid <pid> get_full_tree` for geometry.
- Zoom: `convert x.png -crop WxH+X+Y -scale 250% z.png`.
- Fractional frames in the tree mean a scale factor:
  `defaults read NSGlobalDomain GSScaleFactor` (may print with a comma in some
  locales).
- Two identical captures seconds apart: not a timer, it comes from events.

## 2. Reproduce in a slot with the user's conditions

- `-GSScaleFactor 1.1` on the command line; `-GSTheme Eau`;
  `-NSLanguages '(English)'`.
- Copy font environment from `/proc/<pid>/environ` (`FONTCONFIG_PATH`,
  `FONTCONFIG_FILE`); test users lack it and get other fonts.
- A bare Xvfb is usually enough. A recording's first frame under a WM shows the
  open animation, not a layout bug.

## 3. Measure: redisplay without changing layout

Capture after settling, make the app redisplay with no change (a menu action
that rebuilds a panel, e.g. Edit > Deselect All), capture again: every
difference is overdraw. Do not use resize-and-back (layout drifts a pixel) or
unmap/Expose (repaints from the already smeared backing store).

```sh
convert a.png b.png -compose difference -composite -colorspace gray \
  -threshold 2% -morphology Open Rectangle:2x2 d.png
convert d.png -format '%[fx:int(mean*w*h+0.5)]' info:
```

The opening removes 1-pixel seam lines at view edges (a separate, faint
defect). Control run at scale 1.0 must give 0. VideoEdit has this as
`Tests/EndToEnd/overdraw.sh`.

## 4. Narrow down with probes, not the app

- A ~60 line AppKit program doing ONE suspect step on a timer; compare first
  and last frame at 1.1. Capture a second after the window appears before
  starting. Remove the stale "done" marker before the next run (it may be owned
  by the test user).
- A known trigger: a label in the document view of an NSScrollView with
  `[documentView setNeedsDisplay: YES]`.
- Trace with subclasses of NSClipView, document view and label overriding
  `setNeedsDisplayInRect:`, `displayIfNeededInRectIgnoringOpacity:`,
  `displayRectIgnoringOpacity:inContext:` and `drawRect:`; log rects with
  `%.17g` and `[self needsDisplay]` after each call. Did the opaque ancestor
  draw first?
- More display calls at 1.1 than at 1.0 is a symptom, not the cause.

## 5. Known cause (libs-gui)

`-[NSView displayRectIgnoringOpacity:inContext:]` cleared dirty state only on
an exact rect match; through a 1.1 scale 220 returns as 219.999..., so the view
stayed dirty and was drawn again without its opaque ancestor. Fixed with a
tolerance (`GSRectCoversRect`) in
/Developer/Library/Patches/libs-gui/view-redraw-scale-factor.patch. It affected
every see-through view in a scroll view.

Not the cause when investigated: scroll copies, NSClipView/NSSplitView/NSBox
opacity, explicit `display` calls, NSImage lockFocus cache windows.

## 6. Check what is installed

A fix in the repository can be missing from the installed library (built from
another checkout's patch set). Compare the patch directory with the one in the
branch used, and patch mtimes with the library mtime. A/B a built copy with
`LD_PRELOAD=<dir>/libgnustep-gui.so.<version>` (`LD_LIBRARY_PATH` loses against
RUNPATH). Build from a clean export plus the patches, source GNUstep.sh before
`set -u`, install to SYSTEM (gershwin-project-workflow).

## 7. Related app-side layout fix

At fractional scale a clip view can be a fraction of a point smaller than
content sized for it. Keep document views no bigger than the clip view and
compare sizes with a 0.01 tolerance, not 0.5.
