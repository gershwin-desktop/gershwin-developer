# A redrawn view paints over its siblings

## Cause

`-setNeedsDisplay:` makes libs-gui redraw that view's rect with the view and its subviews, not the superview. Siblings stacked above it in `subviews` order that overlap it are not repainted, so controls on top vanish or are half drawn until something dirties them. At startup everything looks right because the superview draws all in order.

## Detect

- DriveUI shows `hidden=0` and a sane `screen_frame` but the pixels show the view underneath; prove it from a screenshot, not the tree.
- The control returns after a full redraw (resize, click, order out and in).
- Check `[[superview subviews] indexOfObject:]`: overlapping siblings where the lower changes often.
- An overlay that is a subview of what it covers is unaffected.

## Fixes

1. Dirty the superview's rect so it redraws everything in order (use in every setter changing what the lower view draws, and when showing or hiding it):
```objc
- (void)redraw
{
  if ([self superview] != nil)
    {
      [[self superview] setNeedsDisplayInRect: [self frame]];
    }
}
```
2. Do not overlap: end the lower frame before the control, or make the control its subview.
3. A background behind a whole window (picture, tint) must be the content view itself (opaque, `drawRect:` paints `[[GSTheme theme] drawWindowBackground:dirtyRect view:self]` then the picture, all else as subviews), not a sibling: a semi-transparent sibling composites again on each lone redraw (darker strip), and an opaque one covers the others.
4. Never draw a control's bezel in the parent and lay a borderless control over it (the Eau theme still paints the cell background and wipes the parent's drawing). Use a control the theme draws completely (push button), or draw everything in one view.

Comment WHY the superview is dirtied, or someone "simplifies" it back.

## Verify

Screenshot after a change that dirties only the lower view; the control must still be there, at scale 1.0 and 1.5. A test can assert z-order and `hitTest:`, but only a pixel check proves drawing.
