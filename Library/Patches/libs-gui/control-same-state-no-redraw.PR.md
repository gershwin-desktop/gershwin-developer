`-[NSControl setEnabled:]`, `-[NSActionCell setEnabled:]` and `-[NSButton setState:]` mark the control for display every time they are called, also when the control already has the state it is given. Validation calls them after every event: `NSToolbar` validates its visible items on each window update and sets each item's enabled state, and applications do the same for their own controls. So every key press and every step of a scroll wheel marks the toolbar's buttons, and because a view keeps one invalid rectangle, the union of two marked items at the ends of a toolbar redraws every control between them.

In a file viewer window with a toolbar of nine controls this was 17 to 59 % of the CPU time of scrolling and 8 to 13 % of the time of an arrow key (perf, call graph `-[GSValidationObject validate]` -> `-[NSToolbar validateVisibleItems]` -> `-[NSControl setEnabled:]` -> `-[NSView setNeedsDisplay:]`, then `-[NSControl drawCell:]` from the window's autodisplay).

With this change the three setters mark the control only when the state changes:

- `-[NSActionCell setEnabled:]` returns when the cell already has the state (it told its control view to update on every call).
- `-[NSControl setEnabled:]` compares the selected cell's state before and after.
- `-[NSButton setState:]` compares the cell's state before and after, so a value that maps to the same state (2 without mixed state) is also the same.

Nothing else changes: a new state marks the control as before, and `-setEnabled: NO` still aborts editing.

`Tests/gui/NSControl/enabledDisplay.m`, under Xvfb:

```
before:   4 Passed, 4 Failed
          Failed test: enabledDisplay.m:33 ... enabling an enabled control asks for no display
          Failed test: enabledDisplay.m:39 ... disabling a disabled control asks for no display
          Failed test: enabledDisplay.m:46 ... the state a button has asks for no display
          Failed test: enabledDisplay.m:52 ... a value that means the same state asks for no display
with fix: 8 Passed, 0 Failed
```
