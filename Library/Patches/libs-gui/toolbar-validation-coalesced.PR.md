A toolbar validates all its visible items on every `NSWindowDidUpdateNotification`, which the application posts after every event. A turn of the scroll wheel is a hundred events or more, mouse movement and a held key likewise, and each of them asks the target of every item whether it is enabled. Together with the redraws this caused (see the control change that goes with this one) it was the larger part of the CPU time of scrolling a window with a toolbar.

The validation object of a window now looks at the event that led to the update:

- A scroll wheel step, a mouse movement or drag, a periodic event, a cursor update and a repeated key down are answered by one validation 0.1 s after the first of them; further such events before it runs add nothing.
- Every other event (a key, a click, an application defined event, no event at all) validates at once, as before, and cancels a waiting validation.

`-validateVisibleItems` itself is unchanged and still validates at once when it is called.

Two setters of `NSToolbarItem` that validation methods commonly call no longer do work for a value the item already has: `-setLabel:` with an equal string returns before it lays the whole toolbar out again, and `-setImage:` with the image the item and its button already show returns.

Tests, under Xvfb:

```
Tests/gui/NSToolbar/validationCoalesced.m
before:   4 Passed, 4 Failed
          Failed test: validationCoalesced.m:135 ... wheel steps are not validated one by one
          Failed test: validationCoalesced.m:138 ... the run of wheel steps is validated once
          Failed test: validationCoalesced.m:145 ... a key after a wheel step is validated at once
          Failed test: validationCoalesced.m:148 ... and nothing is left to validate later
with fix: 8 Passed, 0 Failed

Tests/gui/NSToolbarItem/validateDisplay.m (needs the control change as well)
before:   7 Passed, 4 Failed
          Failed test: validateDisplay.m:66 ... the same answer again asks for no display
          Failed test: validateDisplay.m:74 ... the same refusal again asks for no display
          Failed test: validateDisplay.m:77 ... the label it has asks for no display
          Failed test: validateDisplay.m:79 ... the image it has asks for no display
with fix: 11 Passed, 0 Failed
```
