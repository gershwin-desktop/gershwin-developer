# Replacing a gorm/nib with code

Binary `.gorm` archives are opaque: their layout cannot be meaningfully fixed by
editing them, and code gives exact AppearanceMetrics control plus correct resize
anchoring. This applies to pref panes, window controllers, documents and apps.

## Salvage behavior BEFORE deleting the gorm

You must reproduce what the old UI did. Extract it first:

```bash
# Button titles, popup items, placeholder strings:
strings -n 3 <module>/Resources/English.lproj/Foo.gorm/objects.gorm | sort -u

# Outlet/action wiring (which class owns which control):
# data.classes in the .gorm dir lists classes; grep the .m for IBAction selectors.
```

Also dump the **running old app** with DriveUI (`get_full_tree`) before
replacing anything - the tree is ground truth for frames, titles, hidden
state, and view hierarchy.

## Override the loading entry point (per host type)

Find who calls the nib loader and replace it with a builder:

| Host type                     | Override instead of nib                    |
|-------------------------------|--------------------------------------------|
| `NSPreferencePane` subclass   | `- loadMainView` (+ `- mainNibName` -> nil) |
| `NSWindowController`          | `- windowNibName` -> nil; build window/contentView in init or `- loadWindow` override returning your view |
| `NSDocument`                  | `- windowNibName` -> nil; build in `- makeWindowControllers` |
| Plain app / tool              | Build windows in `- applicationDidFinishLaunching` |

Reference implementations: `gershwin-components/Energy/EnergyPane.m`,
`Display/DisplayPane.m` (if present in the checkout). Pattern:

```objc
- (NSView *)loadMainView
{
    if (_mainView == nil) {
        _mainView = [[self createMainView] retain];
    }
    return _mainView;
}
- (NSString *)mainNibName { return nil; }
```

## The MainView relayout subclass (mandatory)

Never lay out once at a fixed size. Subclass the root view, give it a
layout owner, and re-layout on every size change:

```objc
@interface FooMainView : NSView { Foo *_owner; }
@end
@implementation FooMainView
- (void)setFrameSize:(NSSize)s {
    [super setFrameSize:s];
    [_owner relayoutSubviewsForSize:s];
}
- (void)viewDidMoveToWindow {
    [super viewDidMoveToWindow];
    if ([self window] && [self superview]) {
        /* Hosts may not size the installed view to the content area;
           GNUstep setFrame: bypasses setFrameSize:, so redo both. */
        [self setFrame:[[self superview] bounds]];
        [_owner relayoutSubviewsForSize:[self bounds].size];
    }
}
@end
```

Override `-setFrame:` as well (call super, then relayout): the window
system can resize a content view through `-setFrame:` directly (a screen
too small for the requested size), which bypasses `-setFrameSize:` and
leaves the old layout in place.

Alternative for a view that only lays out its subviews: override
`-resizeSubviewsWithOldSize:` (called from both `-setFrame:` and
`-setFrameSize:` when the size changes) instead of `-setFrameSize:` alone; overriding only `-setFrameSize:`
keeps the old layout when the window manager resizes the window.

Layouts never squeeze rows below their own height when the window is small:
put the rows (or the page) into a scroll view and give the document
`max(visible, need)` height (see gershwin-display-scaling, small screens at large scale). Scrollers a lesson/presentation layer walks must be marked
exempt from tagging checks.

This also neutralizes the **+5px contentView quirk** (GNUstep sizes box
content views ~5px wider than the window): recompute against the real
bounds on install.

Build controls at `NSZeroRect`, then position everything in one
`relayoutSubviewsForSize:` method (y-up, top-down math, side margin 24 /
top 15 / bottom 20, masks per row: fields `WidthSizable|MinYMargin`,
trailing buttons `MinXMargin|MaxYMargin`). See resizing-and-containers.md.

## Builder conventions

- Small helpers return **retained** objects (`alloc/init`, no
  autorelease); assign straight into typed ivars; `TEST_RELEASE` every
  ivar in `dealloc`. Do NOT autorelease what an ivar owns.
- Matrices: `[scroll setDocumentView: matrix]; RELEASE(matrix);` - the
  scroll retains it. Keep using the ivar afterwards.
- Wire `target`/`action` in the builders (that replaces gorm
  connections). Set text-field delegates in builders too; if the class
  doesn't declare the protocol you get warnings like
  `sending 'X *' to parameter of incompatible type 'id<NSTextFieldDelegate>'`
  - fix by declaring conformance in the header:
  `@interface X : Parent <NSTextFieldDelegate>`.
- Containers swapped via `[box setContentView:]` get resized to the box's
  content area - their internal layout relies on autoresizing masks.

## Menu items built from a table of selectors

Under libobjc2, `NSSelectorFromString(@"foo:")` and `@selector(foo:)` are
not pointer-equal even though they name the same method. A
`validateMenuItem:` that compares `[item action] == @selector(foo:)`
against an item built with `setAction: NSSelectorFromString(@"foo:")`
therefore always fails validation - the item stays disabled, the key
equivalent does nothing, and nothing logs why. Compare selectors with
`sel_isEqual([item action], @selector(foo:))` instead.
