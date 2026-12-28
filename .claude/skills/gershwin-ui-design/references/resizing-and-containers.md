# Coordinates, anchoring, tabs, tables and window-manager limits

## The AppKit coordinate system is y-up (origin bottom-left)

`NSView` is **not flipped**: `(0,0)` is the bottom-left corner, Y increases
**upward**. This trips everyone up:

- A control placed at `y = 400` appears at the TOP of a 450-tall view.
- "Start at the top and move down" means: start Y high, then **decrement**.
- "The bottom edge must be at least 20px from y=0" means: the lowest control's
  `y` coordinate must be `>= 20`.

### Top-down layout idiom

```objc
CGFloat y = NSHeight(view) - MARGIN_TOP - rowH;   // first row near the top
row1.frame = NSMakeRect(x, y, w, rowH);
y -= SPACE + rowH;                                 // next row lower
row2.frame = NSMakeRect(x, y, w, rowH);
```

---

## Anchoring: the most common resize bug in hand-built forms

A subview with **no autoresizing mask** stays pinned relative to the
**bottom-left origin**. So when the window grows taller, the controls stay
glued to the BOTTOM - which is almost never what you want for a form.

### The rule

> Form content laid out from the top MUST be top-anchored.

In a y-up system:

| Mask | Means | Result |
|------|-------|--------|
| `NSViewMinYMargin` | flexible **bottom** margin | stays at its distance from the **TOP** (ok) use for form rows |
| `NSViewMaxYMargin` | flexible **top** margin | stays at its distance from the **BOTTOM** (ok) use for a status/command-line strip above the bottom bar |
| `NSViewWidthSizable` | stretches horizontally | combine with `MinYMargin` for a wide field/popup |
| `NSViewMinXMargin` | flexible **left** margin | hugs the **right** edge (ok) use for a trailing Browse/... button |
| `NSViewMaxXMargin` | flexible **right** margin | hugs the **left** edge |
| `NSViewNotSizable` (0) | fixed | **bottom-left pinned - usually wrong for forms** |

### Apply to every row

For a `label + field + Browse` row:

- label: `NSViewMinYMargin` (fixed width, left edge)
- field: `NSViewWidthSizable | NSViewMinYMargin` (stretches between label and button)
- Browse button: `NSViewMinXMargin | NSViewMinYMargin` (hugs right edge, top-anchored)

For a popup row: popup gets `NSViewWidthSizable | NSViewMinYMargin`.
For a checkbox/radio row: `NSViewMinYMargin`.
For a footer strip (status text / command line just above the bottom bar):
  `NSViewMaxYMargin` (+ `NSViewWidthSizable`).
For the bottom bar itself: `NSViewWidthSizable` with **no** Y mask.

Consequence: when the window is resized wider AND taller, the label/field/button
stay in order and the rows stay under the title, not above the status bar.

---

## The tab-content sizing trap

`NSTabViewItem` views get resized by the tab view when shown. If you build a
tab's content at a placeholder size (e.g. `100x100`) and compute row Y from
`NSHeight(view)`, the rows are positioned relative to the wrong height and end
up below the visible area.

**Fix**: give the tab item's view the tab view's content rect, origin
included, and lay rows out top-down from that height:

```objc
- (NSTabViewItem *)tabInTabView:(NSTabView *)tabView label:(NSString *)label
{
    NSTabViewItem *item = [[NSTabViewItem alloc] initWithIdentifier:label];
    [item setLabel:label];
    NSView *view = [[NSView alloc] initWithFrame:[tabView contentRect]];
    [view setAutoresizingMask:NSViewWidthSizable | NSViewHeightSizable];
    [item setView:view];
    [tabView addTabViewItem:item];
    return item;
}
```

Then each `buildXxxTab:` uses `w = NSWidth(view.frame)` and
`y = NSHeight(view.frame) - MARGIN_TOP - 16` and decrements per row.

**The origin is not optional.** `NSTabView` is flipped on this AppKit and
`contentRect` starts *below* the tab strip (origin y = strip height + 1, in
the theme's own numbers: Eau's strip is 30 px, its reserve 24). The tab view
only re-places the *selected* item's view, so a layout pass that sets every
item view to `NSMakeRect(0, 0, w, h)` - the obvious "size it from the content
rect" - puts the view in the top-left corner, under the tabs, and the first
row draws across the tab labels. In a relayout, set each item view to
`[tabView contentRect]` as-is, for all items, not just the selected one.

---

## A tab strip's width is a requirement, not an outcome

A tab view that is narrower than its own tab strip does not complain: the
theme draws the strip clipped, or crowds the labels, and the panel looks
merely tight.  So a non-resizable panel whose width was derived from its
widest *field row* fits its tabs only by coincidence, and outgrows them the
day a tab is added or a label is translated.

Take the tab strip into the width the same way a field row is taken:

```objc
contentWidth = MAX(MARGIN * 2 + LABEL_WIDTH + GAP + FIELD_WIDTH,
                    TabStripWidthForTitles(titles));
```

**Measure the strip with the theme's own arithmetic, not with the painted
geometry.**  Reading a tab's rectangle back after the strip is laid out
misses everything the theme draws *around* the tabs: in the Eau theme that
is both 7pt end caps, so the measurement came out 14pt short and still
looked plausible.  Sum exactly what the theme's drawing code sums, through
public API:

```objc
NSImage *leftCap  = [theme imageForTabPart: GSTabSelectedLeft type: type];
NSImage *rightCap = [theme imageForTabPart: GSTabSelectedRight type: type];
NSImage *junction = [theme imageForTabPart: GSTabUnSelectedJunction type: type];
/* left cap + sum of -[NSTabViewItem sizeOfLabel:NO] + (n-1) junctions + right cap */
```

Build the `NSTabViewItem`s on a throwaway `NSTabView` with the real font set
on it, so `-sizeOfLabel:` measures the font the panel will actually use, and
match the tab view type the panel keeps (`NSTopTabsBezelBorder` is
`NSTabView`'s default, value 0, when nothing calls `-setTabViewType:`).

Then assert it: have the app report its live panel frame width and its tab
identifiers over whatever introspection channel it has, and compare against
the same function.  No pixel literal in the test, so it survives a theme
change, a translation and any scale factor.

---

## A list that must always have a selection

`-reloadData` on this AppKit answers a table that *disallows* an empty
selection and has no selection by selecting the **last** row. A list built with
`setAllowsEmptySelection:NO` therefore jumps to its last row, scrolled into or
out of sight. The fix is the opposite of the intent: allow the
empty selection and let the view own its selection, re-asserting it after
every reload, once directly and once after the table has drawn (a selection
set before the first draw is dropped on the way):

```objc
[_table reloadData];
[self assertSelection];   /* selectRowIndexes: + scrollRowToVisible: */
[self performSelector:@selector(assertSelection) withObject:nil afterDelay:0];
```

Guard the assert with a `_choosingProgrammatically` flag so the selection
notification it raises is not mistaken for the user choosing a row.

While in there: a window sized from a point layout must use
`-setContentSize:` (points). `-setFrame:display:` and `-setFrameOrigin:` are
in the screen's pixels, `[NSScreen visibleFrame]` is the `_NET_WORKAREA` in
pixels (menu bar and Dock already excluded), and `[window
userSpaceScaleFactor]` converts between the two. Details in
gershwin-display-scaling.

---

## Layering: keep the window's own strips out of the tab area

Don't position a window-level label (e.g. a live command-line preview) inside
the y-range covered by the tab view - it will render on top of the tabs.
Instead reserve vertical slices:

```
+--------------------------+  y = winH
|  NSTabView (fills top)   |  grows/shrinks with window
+--------------------------+  y = bottomH + cmdH
|  command line strip      |  NSViewMaxYMargin (bottom-anchored)
+--------------------------+  y = bottomH
|  bottom bar (buttons)    |  NSViewWidthSizable only
+--------------------------+  y = 0
```

```objc
CGFloat cmdH = 20;
NSTabView *tabView = [[NSTabView alloc] initWithFrame:
    NSMakeRect(0, bottomH + cmdH, winW, winH - bottomH - cmdH)];
[tabView setAutoresizingMask:NSViewWidthSizable | NSViewHeightSizable];
```

---

## Window-manager constraints to design for

The Gershwin WindowManager applies these regardless of what the app asks
for, so design new windows and panels to already fit them rather than
fighting them:

- A new window larger than 90% of the screen in either direction is resized
  to 80% of the workarea, unless the app positioned it itself and it fits the
  workarea including its title bar.
- A panel narrower than its own titlebar buttons is widened after
  mapping, and a titlebar's height is taken from the panel's content -
  keep palettes and small dialogs at least as wide as their titlebar
  controls.
- Client windows below `WM_MIN_CLIENT_WIDTH`/`HEIGHT`
  (gershwin-windowmanager `XCBFrame.h`; utility panels are exempt) are
  enlarged. A panel shown again after being hidden can reappear at a cascade
  origin, and a very small panel can be painted by the compositor at a stale
  position although `xwininfo` reports the right one; both look like app bugs
  but are the WM's.
- A floating panel (`_NET_WM_STATE_ABOVE`) can drop below a document
  window after a click inside that window; treat that as a WM bug
  (verify it still occurs), not as a constraint to design around.

## A resize still looks wrong: check the window manager

If a window does not resize correctly even though the app's autoresizing
masks are right, the frame manager may be at fault. Symptoms: the outer frame
grows but the content inside stays at the old size, or a programmatic
`xdotool windowsize` only changes the decoration.

- Gershwin's reparenting WM (`gershwin-windowmanager`, `XCBConnection.m`,
  `handleConfigureWindowRequest:`) must resize the frame, the client, and the
  titlebar together when a ConfigureRequest targets the **frame** window
  (`xdotool` resizes the top-level frame, which is in the WM's windows map but
  is not itself "decorated", so it must not fall into the generic pass-through,
  where only the frame moves).
- After fixing the WM, rebuild warning-free, install to the SYSTEM domain and
  restart the WindowManager (it may belong to another user; then the desktop
  session has to be restarted).
- Verify by resizing a live window and confirming the client geometry changed
  in step with the frame.
