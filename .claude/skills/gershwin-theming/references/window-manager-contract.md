# The Gershwin WindowManager and the theme

## Selectors the WM asks for

The WM (`WindowManager/URSThemeIntegration.m`) draws title bars and window
borders itself and gets the artwork from the current theme by
`respondsToSelector:`. The names are the contract:

```objc
- (void)drawtitleRect:(NSRect)rect forStyleMask:(unsigned int)mask
                state:(int)state andTitle:(NSString *)title;  /* lowercase t */
- (BOOL)drawsTitlebarButtons;                                  /* YES: it skips its own */
- (NSRect)titlebarButtonRectForButton:(NSInteger)button
                        titlebarWidth:(CGFloat)width styleMask:(NSUInteger)mask;
- (void)drawCloseButtonInRect:(NSRect)r state:(GSThemeControlState)s active:(BOOL)a;
- (void)drawMinimizeButtonInRect: ... ;   /* button index 1 */
- (void)drawMaximizeButtonInRect: ... ;   /* button index 2 */
- (CGFloat)windowFrameBorderWidth;
- (NSColor *)windowFrameBorderColorAtDepth:(NSInteger)depth edge:(NSInteger)edge active:(BOOL)active;
- (CGFloat)titlebarCornerRadius;
```

plus the public `titlebarHeight`, `titlebarButtonSize`, `titlebarPadding*`.

- `drawtitleRect:` is the Eau-style spelling. Without it the WM falls back to
  the base `drawTitleBarRect:forStyleMask:state:andTitle:` (capital T), and
  without either you get a flat light gray bar.
- `state` is an *input state* (`NSGraphicsContext.h`: `GSTitleBarKey` 0,
  `GSTitleBarNormal` 1, `GSTitleBarMain` 2), not a `GSThemeControlState`.
  **Active is `state == 0`.** Treat anything else as inactive and never index
  an array with it without a bound: GSTheme's own
  `drawTitleBarRect:forStyleMask:state:andTitle:` indexes two three-element
  arrays, so passing a
  `GSThemeControlState` such as 6 there indexes out of bounds and crashes.
- Button indices are close 0, minimize 1, maximize 2. Return `NSZeroRect` for a
  widget the style mask does not have; the WM skips empty rects.
- `edge` is 0 left, 1 right, 2 bottom. `depth` counts device pixels inward from
  the outside; clamp it, the WM asks past the end.
- Everything the WM passes is in **device pixels**, so round the scale factor
  to a whole number for pixel art (`MAX(1.0, round(GSWScaleFactor()))`) - a
  fractional factor makes ridge rows and widget faces come out unevenly tall.

**Before blaming the theme for wrong decorations, check the installed WM:**

```sh
strings /System/Library/CoreServices/Applications/WindowManager.app/WindowManager \
  | grep -cE "drawsTitlebarButtons|windowFrameBorderWidth"
```

Zero means that build predates theme-drawn buttons and paints its own
`x - +` edge buttons on top of the theme's. Run a newer build from its build
directory in an isolated session.

**The reverse: check the installed THEME too.** Two sets of titlebar buttons
(the theme's orbs plus the WM's `x - +` along the edges) also appear when the
WM is new enough but the installed theme binary does not answer
`drawsTitlebarButtons`: the WM then assumes the theme draws none and draws its
own. Check before bisecting the WM:

```sh
strings /System/Library/Themes/Eau.theme/Eau \
  | grep -cE "drawsTitlebarButtons|titlebarButtonRectForButton"
```

Zero with a WM that asks means the theme must be rebuilt and installed with
those methods. The contract is
documented in gershwin-windowmanager's `THEMING.md`. To reproduce in a test
session, give the test user the same theme defaults as the desktop showing the bug (e.g.
`defaults write NSGlobalDomain EauTitleBarButtonStyle orb`), and delete them
afterwards.

## Marking windows for the WM from the theme

The window manager needs to know some things about a client window at MAP
time (e.g. that it is a sheet) that libs-gui never tells X. The place to
say it without patching libs-gui is the theme's swizzle of XGServer
`orderwindow:::` (Eau: `GSDisplayServer+Eau.m`): it runs for every window
ordered in, before libs-back maps it, and can read AppKit state
(`[[w parentWindow] attachedSheet] == w`) and set the X property on
`[GSCurrentServer() windowDevice:[w windowNumber]]`.

- Set it BEFORE the map (the WM reads it at map-request time) and remove it
  when the same NSWindow is ordered in again for another purpose (a panel
  reused as an ordinary dialog), or the WM keeps treating it as marked.
- Use only standard properties: `WM_WINDOW_ROLE` (`sheet`) plus the
  `WM_TRANSIENT_FOR` libs-back already sets; let the WM infer geometry.
  Never invent vendor-prefixed properties. The WM side is documented in
  gershwin-windowmanager `SHEETS.md`.
- Document the contract in the theme's README, matching the WM's SHEETS.md.

Drawers use the same mechanism (`WM_WINDOW_ROLE` = `drawer`, outline shape via
`_WM_SHAPE_PATH`); see the Eau theme README, "Drawers and the window manager",
and gershwin-windowmanager `DRAWERS.md`, `POPOVERS.md`, `SHAPES.md`.
