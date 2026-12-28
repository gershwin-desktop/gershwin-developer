# Code-built content in an NSDrawer

## Under Eau

The Eau theme sizes and places drawers itself (`EauDrawer.m`): the drawer is as
thick as the content size the app asked for plus `METRICS_DRAWER_MARGIN` on both
sides, the content box is inset by that margin, and the WindowManager attaches
and slides the drawer. A drawer with no room on screen shows its content in a
utility panel beside the window. Set the size with `initWithContentSize:`,
`-setContentSize:` or the content view's frame. The behavior below is that of
stock libs-gui (other themes); verify which one you are on before applying its
workaround. Worked example: gershwin-components/Processes
(`ProcessesController.m`, `ProcessesDrawerView`).

## Stock libs-gui behavior

Example: a 640x433 parent window and a drawer created at
`initWithContentSize: NSMakeSize(320, 480)`:

```
GSDrawerWindow        326x401+640+66     <- follows the PARENT window height
  NSView (content)    326x401            <- the visible area
    NSBox             640x411 at y=-5    <- sized after the PARENT WINDOW (!)
      MyContentView   634x405            <- box content rect: far too wide
```

Consequences:

- The content view is given the **parent window's** width, not the drawer's.
  Anything laid out against `[self bounds]` (a second button column, a
  right-hand value label) lands outside the drawer and is invisible.
- The content view is built at the size passed to
  `initWithContentSize:`, but the drawer window's height is recomputed from
  the parent window when it opens, and **nothing informs the content view**.
  A view built 480 tall inside a 401-tall drawer has its top clipped -
  i.e. the title and the first controls are simply gone.

## Do NOT clamp the content view's frame

The obvious fix - overriding `setFrameSize:` to shrink the view to the
drawer window's content width - makes it worse: `NSDrawer`/`GSDrawerWindow`
derives the drawer window's size from the content view, so every relayout
feeds back and the drawer grows on each pass:

```
drawer window 326 -> clamp view to 318 -> drawer window 638 -> ... -> 948
```

Never resize the content view of a drawer.

## The fix: lay out inside the rect the drawer really shows

Leave the (oversized) content view frame alone and place every subview
inside the intersection of the view's bounds with the drawer window's
content view, converted into view coordinates. The surrounding surplus of
the view just stays empty.

```objc
- (NSRect)visibleDrawerRect
{
    NSRect bounds = [_drawerContentView bounds];
    NSWindow *window = [_drawerContentView window];
    NSView *windowContent = [window contentView];
    if (window == nil || windowContent == nil || windowContent == _drawerContentView) {
        return bounds;
    }
    NSRect visible = [_drawerContentView convertRect: [windowContent bounds]
                                           fromView: windowContent];
    visible = NSIntersectionRect(visible, bounds);
    if (NSWidth(visible) < 80.0 || NSHeight(visible) < 80.0) {
        return bounds;   /* not laid out yet - use the whole view */
    }
    return visible;
}

- (void)layoutDrawerContent      /* top-down from NSMaxY(area), y-up system */
{
    NSRect area = NSInsetRect([self visibleDrawerRect], 12.0, 12.0);
    CGFloat y = NSMaxY(area) - titleH;
    [title setFrame: NSMakeRect(NSMinX(area), y, NSWidth(area), titleH)];
    ...
    /* buttons anchored at NSMinY(area), the flexible element takes the rest */
}
```

## Which setters the content view receives

The container box sets the content view's frame with `setFrame:`, which in
GNUstep does **not** go through `setFrameSize:`. A content view subclass must
therefore trigger its relayout from all three:

```objc
- (void)setFrame:(NSRect)f      { [super setFrame: f];      [_layoutOwner layoutDrawerContent]; }
- (void)setFrameSize:(NSSize)s  { [super setFrameSize: s];  [_layoutOwner layoutDrawerContent]; }
- (void)viewDidMoveToWindow     { [super viewDidMoveToWindow]; [_layoutOwner layoutDrawerContent]; }
```

Hold the controller as `__unsafe_unretained` under ARC (the controller owns
the drawer and outlives it; a strong reference is a cycle).

Even so, the drawer window is resized when it OPENS without touching the
content view, so call the relayout once more from wherever the drawer's
content is filled (`-drawerDidOpen:` or the method that populates it) -
cheap, and it makes the first open correct:

```objc
- (void)updateInfoDrawer
{
    [self layoutDrawerContent];
    ... set the labels, curves, text ...
}
```

## Verifying it

`drive_ui` sees the drawer as its own window row (`window` column `Window`,
class `GSDrawerWindow`), so the check is exact:

```bash
drive_ui --pid $P get_full_tree | awk -F'\t' '$2=="GSDrawerWindow" || $10=="Window"'
```

Every subview's `frame` must lie inside the `GSDrawerWindow` size (e.g. all
x within 0..326, y within 0..401). A subview whose `screen_frame` x exceeds
the screen width is off-screen: `drive_ui click` on it **reports success and
does nothing** - drive the same action from the menu instead (`menu_invoke`),
or the test proves nothing.

A drawer plus its parent window may be wider than a small
headless Xvfb display, so half the drawer can be off-screen even when the
layout is right. Judge the layout from the widget frames, not the
screenshot, and crop the screenshot only to confirm the drawing.

## When to avoid NSDrawer altogether

Drawers are limited to the parent window's height and cannot be made
narrower than the container-box quirk allows. If the inspector content needs
its own size (a big graph, several columns), a separate utility `NSPanel`
avoids all of the above. Use a drawer when one is asked for or an existing
UI already has it.
