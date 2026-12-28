# Which GSTheme hooks draw what

Read `/System/Library/Headers/GNUstepGUI/GSTheme.h` for the full list and
`/Developer/Library/Sources/libs-gui/Source/GSThemeDrawing.m` for what each
default does - the default is what your override has to replace, and several
of them call each other.


| Control | Hook |
|---|---|
| NSButtonCell bezel | `drawButton:in:view:style:state:`, sized by `buttonMarginsForCell:style:state:` |
| Any bordered/bezeled NSCell (text fields!) | `drawBorderType:frame:view:` + `sizeForBorderType:` |
| NSScroller | `cellForScrollerArrow:horizontal:`, `cellForScrollerKnob:`, `cellForScrollerKnobSlot:`, `defaultScrollerWidth`, `scrollerArrowsSameEndForScroller:` |
| NSSliderCell | `drawSliderBorderAndBackground:frame:inCell:isHorizontal:`, `drawBarInside:inCell:flipped:`, `drawKnobInCell:` |
| NSStepper | `drawStepperCell:withFrame:inView:highlightUp:highlightDown:` |
| NSMenuView / NSMenuItemCell | `drawMenuRect:inView:isHorizontal:itemCells:`, `drawBackgroundForMenuView:...`, `drawBorderAndBackgroundForMenuItemCell:...`, `drawSeparatorItemForMenuItemCell:...`, `drawsBorderForMenuItemCell:state:isHorizontal:`, plus the `menu*Color` family |
| NSBox | `drawBoxInClipRect:boxType:borderType:inView:` |
| NSTabView | `drawTabViewRect:inView:withItems:selectedItem:`, `tabHeightForType:`, `tabViewBackgroundRectForBounds:tabViewType:` |
| NSProgressIndicator | `drawProgressIndicator:withBounds:withClip:atCount:forValue:` |
| NSTableView | `drawTableHeaderCell:withFrame:inView:state:`, `drawTableCornerView:withClip:`, `tableHeaderTextColorForState:` |
| NSColorWell | `drawColorWellBorder:withBounds:withClip:` |
| NSSegmentedControl | `drawSegmentedControlSegment:withFrame:inView:style:state:roundedLeft:roundedRight:` |
| First responder | `drawFocusFrame:view:` |
| Window background | `drawWindowBackground:view:` |

`GSThemeControlState` is not a bitmask. Pressed means any of
`GSThemeHighlightedState`, `GSThemeHighlightedFirstResponderState`,
`GSThemeSelectedState`, `GSThemeSelectedFirstResponderState`; disabled is
`GSThemeDisabledState`. Write one helper and use it everywhere.

### Catch the rest with the mid-level primitives

Anything without a hook of its own funnels through `GSTheme (MidLevelDrawing)`:
`drawButton:withClip:`, `drawDarkButton:`, `drawGrayBezel:`, `drawWhiteBezel:`,
`drawDarkBezel:`, `drawLightBezel:`, `drawGroove:`, `drawFramePhoto:`. The
default `drawBorderType:` itself routes `NSGrooveBorder` to `drawGroove:` and
`NSBezelBorder` to `drawWhiteBezel:`. Override those eight and a control you
never thought about still comes out in your look. They draw into
`[NSView focusView]` - ask it for `isFlipped`, there is no view argument.

Each returns the **content rect** (the frame minus your border), and callers
fill it. Return the right inset or content lands under your bevel.

### Two hooks that are not where you would look

- `drawResizeBarRect:` exists in `GSThemeDrawing.m` but is **not** declared in
  `GSTheme.h`. Declare it in a local category to override it. It draws with
  the bar's own origin at `0,0`, not in view coordinates.
- `setKeyEquivalent:forButtonCell:` is what puts the `common_ret` return glyph
  inside a default button. If your theme marks the default button itself
  (a ring, a doubled outline), override it to do nothing, or you get both.
  Find the default button with `[[view window] defaultButtonCell] == cell`.

### Menu tracking is not the theme's

A theme only chooses where a submenu opens (Eau swizzles
`-[NSMenuView locationForSubmenu:]` in `NSMenuView+Eau.m` to open it on
the left when the right has no room). Which open menu gets the mouse is decided
in libs-gui `-[NSMenuView _trackWithEvent:startingMenuView:]`, a private
300-line loop with no theme hook. A "submenu cannot be reached" or "wrong
menu highlights" bug is therefore a libs-gui patch
(`/Developer/Library/Patches/libs-gui/`), not a theme swizzle: replacing that loop
in a theme would duplicate it wholesale.

## NSPathControl (breadcrumbs)

- Drawing hook: `drawPathComponentCellWithFrame:inView:withCell:isLastComponent:`.
  There is NO layout hook: swizzle NSPathCell `rectOfPathComponentCell:...` and
  `pathComponentCellAtPoint:...` (Eau: `NSPathCell+Eau.m`, `Eau+Path.m`).
- libs-gui bugs to expect: `mouseDown:` uses window coordinates with the
  control's frame (wrong component or NSRangeException); an empty path raises on
  click; `setPathItems:` drops titles and the last-component flag (compare with
  `[[control pathComponentCells] lastObject]`); `setURL:` breaks on spaces, so
  give the control its own cells with `fileURLWithPath:`.
- String drawing ignores `NSLineBreakByTruncatingMiddle` (it clips): shorten the
  string yourself. System colors ignore `colorWithAlphaComponent:` until they
  are converted to RGB (`EauSafeCalibratedRGB`).
