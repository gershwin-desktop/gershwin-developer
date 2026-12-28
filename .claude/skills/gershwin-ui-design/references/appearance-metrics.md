# Appearance metrics and layout rules

The canonical header is `AppearanceMetrics.h` in gershwin-eau-theme. Its
comments are the design rules. Use its constants, never literals, and add new
constants there instead of hardcoding. Gershwin components carry their own copy
of the header next to the sources (`#import "AppearanceMetrics.h"`), so no
build depends on the theme repo: copy the current header into a new project and
keep it in sync.

## Main constants (read the header for the rest)

| Item | Value |
|---|---|
| Content margins | top 15, sides 24, bottom 20 |
| Push button | height 20, small 17, min width 100, at least 16 beside the title, spacing 12 horizontal and vertical |
| Text field / pop-up row | height 22; selection 16; focus ring 2 top, 3 elsewhere |
| Radio button / checkbox | 18, baseline spacing 20; small 14, spacing 18 |
| Tabs | height 30, small 25 |
| Scroll bar / grow box | 11 / 16 |
| Spacing steps | `METRICS_SPACE_8/12/16/20/24` |
| Dialog icon | 64x64 at left 24, top 24; text left edge 104; title-message gap 8 |
| Alert panel | minimum 500x100; max 350 high before the message text scrolls |
| Window minimum | `METRICS_WIN_MIN_WIDTH/HEIGHT` 32x32 (apps set their own larger minima) |
| Titlebar | height 22; corner radius 7; orb buttons 15, left padding 10.5, spacing 4 |
| Fonts | system 13 (text, lists), bold 13 (group titles without box), 11 and bold 11 (informative text, list headers, help tags), label 10 (slider labels, rare) |

`GSWScaleFactor()` and the `*_PX` macros give pixel values for decoration
drawing; layout code stays in points.

## Spacing meanings

- 8: control and its label or icon; control text and its pop-up/radio group.
- 12: horizontally between buttons, pop-ups, fields; tab control to window top.
- 16: group box edge to content, between primary control groups, window top to
  topmost control, between subgroups and control rows.
- 20: window bottom to controls, between groups without boxes, radio/checkbox
  baseline to baseline (about 7 px free).
- 24: window edges to controls, inset tab panes to window edges.

## Layout rules

1. All spacing is a multiple of 2 (2, 4, 6, 8, 12, 16, 20, 24).
2. No horizontal lines in dialogs or alerts; separate with space.
3. Group by spacing rather than group boxes. Nothing within 16 of a box border.
4. Default/OK button lower right, Cancel to its left, then alternates (order:
   alternate, Cancel, default).
5. A row is as tall as its tallest control.
6. Prefer a center-biased layout over a left-biased one.
7. Toolbar bevel buttons 8 apart; do not overlap small palette buttons.
8. No space between window edge and scroll bars in single-view document windows.
9. Top spacing depends on the closest control (e.g. 20 for pop-up menus, 16 for
   tab controls).

## Normal or small controls

Normal: primary controls used often (Apply, Save, OK, main tabs, forms). Small:
accessory or occasional actions (Calibrate..., Revert), palettes, inspectors,
dense data. Do not mix the two in one button row without a clear hierarchy.

## Fitting the content

Every control must be visible without scrolling at the default window size. If
it does not fit, in order of preference: tab view (each tab fits under the tab
bar), split view, disclosure sections for advanced settings, scroll view (last,
it hides controls). A container (tab, scroll, split view) fills the content area
minus margins:

```objc
NSMakeRect(METRICS_CONTENT_SIDE_MARGIN, METRICS_CONTENT_BOTTOM_MARGIN,
           w - 2 * METRICS_CONTENT_SIDE_MARGIN,
           h - METRICS_CONTENT_TOP_MARGIN - METRICS_CONTENT_BOTTOM_MARGIN)
```

and children space themselves against its bounds.

## Finding and fixing layout errors

- Views are y-up. Start at `y = h - METRICS_CONTENT_TOP_MARGIN - rowHeight` and
  subtract per row. Note the expected `y` beside each `y -=` line, or NSLog it.
- The lowest control needs `y >= 20`. If not: taller window, two controls per
  row, drop low-value controls, or less spacing (never below 16 between groups
  or 8 between label and control).
- The rightmost `x + width` must be `<= w - 24`: narrow, wrap into rows, or
  `MIN(desired, available)` for pop-ups and fields.
- Compute positions from the previous control, never fixed offsets:
  `popupRight + METRICS_SPACE_12`, `labelRight + METRICS_SPACE_8`.
- `-sizeToFit` changes width and height (often 22-24 high). Restore both:

```objc
[button sizeToFit];
NSRect f = [button frame];
f.size.width = MAX(f.size.width, METRICS_BUTTON_MIN_WIDTH);
f.size.height = METRICS_BUTTON_HEIGHT;
[button setFrame: f];
```

- Common wrong values: 6 or 10 between pop-up and button (use 12), 6 between
  label and control (8), 5 or 13 between rows (16 or 20), 25 between groups (20
  or 24), 24 or 26 as button height (20).

## Review checklist

- Margins 15 top, 24 sides, at least 20 bottom; everything on screen.
- Buttons 20 high and at least 100 wide; fields and pop-ups 22 high.
- Label gap 8, row gap 16, group gap 20, horizontal control gap 12.
- All spacing even; no horizontal lines.
