# Open and save panels (GershwinBehaviors)

Source: gershwin-eau-theme `Behaviors/` (`GBFilePanels.m`,
`GBFileDialogChrome.[hm]`, `GBFileListing.[hm]`, test
`Tests/t_GBFileListing.m`). Behavior lives there, looks in Eau.

## Design

- Keep libs-gui NSSavePanel logic (OK validation, delegate, overwrite alert,
  `_browser` as path model). Subclass NSSavePanel and NSOpenPanel, override
  `_initWithoutGModel`, `_selectTextInColumn:`, `_setupForDirectory:file:`,
  `_reloadBrowser`, `setDirectory:`, `setAccessoryView:`,
  `setNameFieldLabel:`, `performKeyEquivalent:`, forwarding to one chrome
  object.
- Hand classes to libs-gui by swizzling `-[GSTheme openPanelClass]` /
  `savePanelClass` in `+load` (as GSTheme+GBMenu.m).
- A category on NSSavePanel holds host methods (`gbNavigateToDirectory:`):
  only NSSavePanel code may touch `_browser`, `_form`, `_okButton`.
- Pure model first (hidden files, allowed types, packages, sort, filter) with
  ObjectTesting; UI by screenshots.
- Drag and drop and Return/Escape work through the stock panel (window
  registers filenames, drop calls `_setupForDirectory:`). Test drops with a
  fake NSDraggingInfo in a probe app.

## Symptom -> cause -> fix

- Taller name row clipped: stock `_bottomView` stays 64 high. Reset its frame
  AND bounds, and `_topView` bounds origin (shifted by 64).
- White block over text field bezel, top-aligned text: NSFormCell paints
  `textBackgroundColor` after the theme drew. NSForm builds cells from class
  method `+cellClass` (not `-setCellClass:`). Replace `_form` with an NSForm
  subclass whose cell's `drawingRectForBounds:` is the text field cell rect
  inset 5 left / 2 right (bezel drawn 3 pt in), one centered line. Swap with
  `object_setIvar` (panel never retained the form; assignment over-releases).
  `setTitleWidth: 0`, draw the label separately.
- Pop-up face shows item image, flipped, where the arrow goes: give items no
  images; subclass the cell, draw the icon (flip via NSAffineTransform) and
  inset the frame passed to super.
- Random SIGSEGV in objc_release with image in a cell: cells are copied
  bitwise (NSCopyObject), so a retained property is over-released. Use
  `unsafe_unretained`, keep images alive elsewhere.
- Icon-title gap of NSButtonCell (~3 pt) is fixed: use an NSTextFieldCell
  subclass drawing the icon, then super with frame moved right 8 pt.
- `+[NSBundle bundleForClass:]` returns the wrong bundle for classes loaded
  into an app: use `dladdr` on a bundle function (`_GNU_SOURCE` before
  `<dlfcn.h>` on Linux).
- Whole bundle silently fails to load: `NSImageNameGoLeftTemplate` and
  friends are declared but not exported by installed libgnustep-gui. Ship
  glyphs in Resources.
- Wrong size when scaled: `+[NSWindow frameRectForContentRect:styleMask:]`
  ignores scale; use `setContentMinSize:` / the instance method. WM enlarges
  windows under 100x100; aim for 100 so the top edge stays.

## Compact <-> expanded slide

Top and left fixed, bottom/right moves. 60 Hz timer, ease-out `1-(1-t)^2`,
duration from theme hook `sheetAnimationDurationForWindow:`, run loop modes
Default + ModalPanel + EventTracking.
- Growing: `[contentView setFrameSize:]` to final layout first (else one
  full-size frame flashes), then `setFrame:` to start size with top view mask
  `Width|MaxYMargin`.
- Shrinking: slide, then lay out compact and `resizeSubviewsWithOldSize:`.
- Restore min size after the final `setFrame:`.
- Verify per frame: private Xvfb larger than the window (else GNUstep moves it
  near the end), slow duration to 2.4 s in a probe (`class_replaceMethod` on
  Eau), `xwd -root` every 0.2 s,
  `convert x.png -fuzz 2% -format %@ info:`: x,y constant, size only grows.

## Testing without a window manager (skill gershwin-ui-testing)

- xdotool keys never reach the panel (no focus): call
  `performKeyEquivalent:` with a synthesized key event.
- DriveUI: add `/System/Library/Bundles/DriveUI.bundle` and the build-tree
  GershwinBehaviors.bundle to `-GSAppKitUserBundles "(paths)"`; object id is
  column 9 of `get_full_tree`.
- Eau loads the INSTALLED Behaviors if yours is not first; check
  `/proc/<pid>/maps`.
- At `-GSScaleFactor 0.75`/`1.5` window size = points x factor (480x131 ->
  720x196); `Xvfb -screen 0 2560x1600x24`.
- `pkill -f`/`pgrep -f` patterns match your own shell: use `pgrep -x` or
  anchored (`^Xvfb :97`).
