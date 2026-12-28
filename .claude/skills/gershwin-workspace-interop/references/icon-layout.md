# Keeping FSNIconsView layout stable

## Invariant

Two layouts without a user change give identical frames. `-tile` runs on every drop (`batchRepositionIcons:`), watcher event (including the .DS_Store write after a drop), defaults change and screen change; if it is not idempotent the Desktop "rearranges itself".

## Prove it

In an isolated session with an overflowing Desktop (about 60 files): screenshot; move one icon slightly and drop it back; screenshot at 0.1 s and at 3 s (after the .DS_Store write and re-tile); diff the icon area excluding menu bar and Dock (e.g. PIL). Only the dropped icon's region may differ. Test at scale 1.0 and at the user's GSScaleFactor. To find why an icon moved, temporarily NSLog in `layoutIcons`: placementMode, labelTextWidth, frame width, position value, and every off-screen-rescue rejection (center, usableRect, bounds).

## Failure causes (`FSNode/FSNIconsView.m`, `-layoutIcons`, `-tile`)

1. Automatic grid disagrees with the off-screen rescue: rows computed to y=0 (under the Dock) or added for overflow are rejected by the next layout against `usableContentRect`. For non-scroll views use only cells wholly inside the usable rect; overflow wraps and stacks deterministically.
2. Rescue measures the wrong center: `origin + cellW/2` while the frame was widened for a long name. Use the placed center.
3. Label widening keyed on "has a recorded position": automatic positions are recorded too, so names widen from the second layout. Widen only `FSNIconPlacementModeManual` (placed by the user or loaded from disk).
4. View height drifts: tile grows a non-scroll view to content, sized from the superview's frame (window pixels at scale != 1); iloc<->view conversion uses the view height, shifting every icon. Non-scroll view size = `[[self superview] bounds]`, never grown.
5. A display setting read from two sources: the extension mode came from NSUserDefaults (sees system GlobalDefaults) and then from polling only the user's `NSGlobalDomain.plist` file, flipping after launch without re-tiling. One reader (`synchronize`, `objectForKey:`) and `[self tile]` on change.

## Related

Manual placement comes from xattr fdLocation or .DS_Store Iloc (GWDesktopView load, FSNIconsView show path, Clean Up, batch reposition). Positions are written only after a drop (GWIconPositionStore, debounced, default run loop mode), never during a drag.
