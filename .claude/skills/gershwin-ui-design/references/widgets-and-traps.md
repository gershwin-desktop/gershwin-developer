# Widgets and AppKit traps in code-built UIs

## Widgets worth using properly

**A field that searches is an `NSSearchField`, not an `NSTextField`.** It
brings the magnifier, the placeholder and the clear button, and it sends its
action on every keystroke once you ask for it:

```objc
[[field cell] setSendsWholeSearchString: NO];
[[field cell] setSendsSearchStringImmediately: YES];
[[field cell] setPlaceholderString: @"Find a function"];
[field setDelegate: self];              /* see below - both paths are needed */
```

Also implement `-controlTextDidChange:` and route it to the same action.
The reason is the theme: Eau handles the clear button itself (it swizzles
`-[NSTextView mouseDown:]`, sees the click in the cancel rect, and clears the
field), and it announces the change with `NSControlTextDidChangeNotification`.
Older theme builds sent the field's *action* before emptying
the cell, so a handler reading `[field stringValue]` got the text that was
just cleared and kept searching for it. Listening to both the action and the
notification survives either ordering; make the handler idempotent so the
duplicate costs nothing:

```objc
NSString *text = [_searchField stringValue];
if ([text isEqualToString: current ? current : @""]) return;
```

**Icons for buttons are drawn, not loaded.** An `NSCustomImageRep` with a
draw selector stays sharp at every `GSScaleFactor`, needs no PNG in the
bundle and no ImageMagick step in the build:

```objc
NSCustomImageRep *rep = [[NSCustomImageRep alloc] initWithDrawSelector: @selector(drawStopIcon:)
                                                              delegate: self];
[rep setSize: square];  NSImage *image = [[NSImage alloc] initWithSize: square];
[image addRepresentation: rep];
```

For a transport pair (record/stop and the like): `setImagePosition:
NSImageOnly` but keep the title, so the tooltip and every test that addresses
widgets by name still work, and `[[button cell] setImageDimsWhenDisabled: YES]`
so an unavailable control looks unavailable. Two such buttons placed flush
against each other read as one segmented control.

**An icon in a menu or a list is kept at the size it is drawn.** What the
workspace hands out is the icon as the application stored it, which can be
1024x1024 and four megabytes decoded, for a picture drawn at the height of a
line of text. Scale it once, keep the small copy, and never call
`-lockFocus` or `graphicsContextWithBitmapImageRep:` to do it - see
gnustep-memory-debugging and gershwin-theming.

**A color-coded chart needs a legend, and it has to be built from what is on
screen.** Where the colors come out of the data (one hue per binary, per
series, per thread), a fixed key would name colors that are not there. Ask
the view for the keys it actually drew, sort them by weight, lay them out in
a couple of flowing rows and drop the tail into "and N more" when the width
runs out.

## Live values from a text field (search/filter fields)

A field that filters a list while the user types cannot read
`[field stringValue]`: GNUstep commits the cell's value only when editing
ENDS, so inside `-controlTextDidChange:` the cell still holds the value from
before the keystroke and the filter lags one character behind. Read the field
editor from the notification instead:

```objc
- (void)controlTextDidChange: (NSNotification *)note
{
  NSText *editor = [[note userInfo] objectForKey: @"NSFieldEditor"];
  NSString *text = (editor != nil) ? [editor string] : [[note object] stringValue];
  ...
}
```

And that notification is not the only way the text changes: an
`NSSearchField`'s cancel button (and Return) calls `setStringValue:` and then
sends the CELL'S ACTION, with no text-did-change notification at all
(libs-gui `NSSearchFieldCell.m`). A field whose target/action is unset
therefore keeps filtering on the old text after the user clicks the little
x. Wire both:

```objc
[field setDelegate: self];                       /* per keystroke */
[field setTarget: self];                          /* cancel button, Return */
[field setAction: @selector(searchFieldAction:)];
```

Verify with DriveUI by typing, then reading the field back and the result
count: `drive_ui type <id> "19697"` then `get <id>` must agree with what the
list shows (a lagging filter looks like "the filter matches too much").

## Two AppKit traps that look like "the button is dead"

- **An unconfigured NSTextView grows without bound and steals clicks.**
  Left at its defaults inside a scroll view it grows to its huge container
  size, paints outside its clip and eats clicks meant for the controls
  under the overflow ("add task" seemed dead). Always configure it:

```objc
[tv setMinSize: NSMakeSize(0.0, 0.0)];
[tv setMaxSize: NSMakeSize(1.0e7, 1.0e7)];
[tv setVerticallyResizable: YES];
[tv setHorizontallyResizable: NO];
[tv setAutoresizingMask: NSViewWidthSizable];
[[tv textContainer] setWidthTracksTextView: YES];
```

- **Drag-to-reorder in a one-column table never starts.** libs-gui's
  NSTableView initializes `_verticalMotionDrag = NO`, so a purely vertical
  drag is taken as a selection drag and never arms the drag, and a
  single-column list only ever moves vertically. Call
  `[table setVerticalMotionCanBeginDrag: YES]` (NSOutlineView too) next to
  `registerForDraggedTypes:`.

## Mouse wheel on value fields (Eau)

The Eau theme (GershwinBehaviors) steps sliders, steppers, pop-ups and
segmented controls under the wheel through their own target/action. A value
field beside a slider ("64", "50 %", a caption "Detune +0") steps the slider
ONLY when field and slider are bound with NSValueBinding to the same object
and key path, no value transformer on the slider. Pattern that keeps an
existing target/action editor unchanged (a small "wheel link" object):
- one link object per slider (associated object), key `position`; getter
  returns `[slider doubleValue]`; setter clamps, returns if equal (a drag of
  the slider itself comes back through its binding with its current value),
  refuses when the slider is not reachable (hit test at its center, in
  superview coordinates, lands on an adornment/cover or elsewhere), else
  sets the slider and `[NSApp sendAction:[s action] to:[s target] from:s]` -
  undo, notch snapping and locks keep working because they hang on that
  action;
- the field gets a formatter that keeps the text the app writes
  (`getObjectValue:` stores the string, `stringForObjectValue:` returns it
  for an NSNumber), so app code that calls `-setStringValue:` stays as is;
  never ask the field for its string inside the formatter (recursion);
- test: bindings share object and key path, `setValue:forKeyPath:` on the
  link reaches the engine and the field, and does nothing while locked;
  live: `drive_ui --pid P scroll <field object_id> up 2`.
