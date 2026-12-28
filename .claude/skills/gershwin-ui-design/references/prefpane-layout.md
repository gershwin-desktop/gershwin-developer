# Preference pane layout: group boxes, lists, height budget, table rows

The Mouse / Energy / Display / Keyboard pref panes in `gershwin-components`
are the reference implementation. Hand-built in `createMainView`, no nibs.

### Only group boxes for MULTIPLE related items

`NSBox` group boxes (`NSBoxPrimary`, `NSBezelBorder` - the Eau theme draws
these with rounded corners - title at `NSAtTop`) group several controls into
one section. **Never wrap a single control in a group box** - a lone text
field, checkbox, or slider sits directly on the pane view.

The rule of thumb:
- 1 item -> no box, control directly on the view.
- 2+ related items -> one `NSBezelBorder` group box.

### Box geometry

Box height is sized to its content:

```
height = boxTitleInset(14) + 16 (top pad) + sum of rows + 16 (bottom pad)
```

- Checkbox row: 18px control, 20px step (`METRICS_RADIO_BUTTON_LINE_SPACING`).
- Popup/slider row: 22px (`METRICS_TEXT_INPUT_FIELD_HEIGHT`).
- Between a checkbox and a popup/slider row use `8 + 22`; between two
  checkboxes use `20`.

Reference heights: 1 row = 68, 2 rows = 96-98, 3 rows = 128,
4 checkboxes = 126.

### Row helpers (shared across panes)

```objc
- (void)addCheckbox:(NSButton *)cb toBox:(NSBox *)box y:(CGFloat)y width:(CGFloat)w
{   // 18px checkbox at x=16, NSViewWidthSizable
}
- (void)addPopUpRowWithLabel:(NSString *)label popup:(NSPopUpButton *)pop
        toBox:(NSBox *)box y:(CGFloat)y width:(CGFloat)w
{   // label 110px right-aligned at x=16, popup fills rest, NSViewWidthSizable
}
- (void)addSliderRowWithLabel:(NSString *)label slider:(NSSlider *)s
        value:(NSTextField *)v toBox:(NSBox *)box y:(CGFloat)y width:(CGFloat)w
{   // label left, slider stretches, value label hugs right (NSViewMinXMargin)
}
```

### Side-by-side columns WITHOUT a group box

Two tables/columns (e.g. keyboard layout + variant) sit directly on the view,
each `(contentW - gap) / 2` wide, 8px gap. Recomputed in `relayoutWithWidth:`
so they never overlap at any width.

### List view + rectangular "+"/"-" buttons (the add/remove pattern)

A table in a scroll view with Add/Delete buttons beneath it (the Global
Shortcuts pane is the reference). The table is a single item - no group box.
Edit is done by double-clicking a row; no Edit button.

Vertical stack (bottom-up, all recomputed in `relayoutWithWidth:`):

```
+------------------------------------+  y = winH - TOP_MARGIN (15)
|  NSTableView (NSScrollView)        |  fills remaining space
+------------------------------------+  y = tableBottom = buttonsTop (NO gap)
|  [+][-]                            |  28px wide, 20px tall, x = 24
+------------------------------------+  y = buttonsTop
|  status label                      |  8px gap above buttons
+------------------------------------+  y = BOTTOM_MARGIN (12)
```

- The table **butts directly** against the button row (no gap between them).
- Each button is `28 x METRICS_BUTTON_HEIGHT(20)`, `NSRegularSquareBezelStyle`
  (rectangular), title `"+"` / `"-"`, left-aligned at x=24.
- **Button outline overlap**: a bezeled button draws a 1px outline around its
  frame. If two outline buttons sit edge-to-edge, their outlines form a 2px
  double line. Place the second button **1px to the left** of the first one's
  right edge (`bx += 28 - 1`) so the two 1px outlines coincide into one line.
- Buttons are bottom-anchored (`NSViewMaxYMargin`); positions are set in
  `relayoutWithWidth:` bottom-up so nothing relies on autoresizing.
- The Delete ("-") button starts disabled; enable it in
  `tableViewSelectionDidChange:` when a row is selected.

```objc
const CGFloat miniButtonW = 28;
CGFloat bx = sideMargin;
addButton = ... frame:(bx, buttonsY, miniButtonW, buttonH);
bx += miniButtonW - 1;                 // -1: one outline width overlap
deleteButton = ... frame:(bx, buttonsY, miniButtonW, buttonH);
```

### The +5px contentView quirk (the #1 cause of "wrong left/right spacing")

GNUstep sizes an NSBox content view ~5px WIDER than the box/window content.
A pref pane view placed with `setContentView:` therefore overflows the window
by ~5px on the right: icons laid out with `margin=24` end up 24px left but
~19px right - visibly asymmetric.

Two robust fixes (both used in the panes):
1. **Layout against the window content width**, not the (inflated) view
   bounds: `availW = [[window contentView] frame].size.width;`.
2. **Make the pane view exactly fill its superview** and re-lay out when
   installed, via a small view subclass (the "MainView" pattern):

```objc
@interface MouseMainView : NSView { MouseController *_layoutOwner; } @end
@implementation MouseMainView
- (void)setFrameSize:(NSSize)s { [super setFrameSize:s];
                                 [_layoutOwner relayoutWithWidth:s.width]; }
- (void)viewDidMoveToWindow {
    [super viewDidMoveToWindow];
    if ([self window] && [self superview]) {
        /* GNUstep's setFrame: bypasses setFrameSize:, so re-lay out explicitly */
        [self setFrame:[[self superview] bounds]];
        [_layoutOwner relayoutWithWidth:[self bounds].size.width];
    }
}
@end
```

The pane's `createMainView` returns this subclass; `relayoutWithWidth:`
sets every box/column's `x = 24` and `width = width - 48`, and every
full-width control (status, try field) likewise, so margins stay symmetric
at any width. Give the pane view `NSViewWidthSizable | NSViewHeightSizable`.

### Bottom status line

`NSViewMaxYMargin | NSViewWidthSizable`, ~18px tall, `x = 24`, bottom margin
`METRICS_SPACE_12`. Size the boxes so the lowest box bottom is `>= status + 8`
- otherwise the status line overlaps the last control.
