NSAlert gains the accessory view, the suppression checkbox, `-layout` and any number of buttons, following the Cocoa API reference, so that code written against it builds unchanged and behaves the same:

- `-accessoryView` / `-setAccessoryView:` (nil by default). The view keeps its size and is shown between the informative text and the buttons, left-aligned with the text; the alert grows to fit it.
- `-showsSuppressionButton` / `-setShowsSuppressionButton:` (NO by default) and `-suppressionButton`: a real `NSButton` checkbox, made on first use, titled "Do not show this message again" (localized; English, French, German and Spanish strings added) and unchecked. The caller can change its title and state before the alert is shown. It belongs to the alert, so `[[alert suppressionButton] state]` tells what the user chose after `-runModal` returns or the sheet has ended. It is shown at the bottom left, left-aligned with the text and level with the buttons; where that would make the alert wider than it is anyway (many buttons), it goes on a row of its own above them, so it never overlaps a button. Tab goes from the first button to the controls of the accessory view and to the checkbox, then on to the other buttons.
- `-layout` lays the alert out at once instead of just before it is shown. Running the alert afterwards shows that panel as it is, so a frame the caller gives the accessory view after `-layout` is kept.
- `-addButtonWithTitle:` already accepted any number of buttons, but only the first three were shown. All of them are shown now, the first one rightmost, and the fourth and later return `NSAlertThirdButtonReturn + n` as documented. Return is the first button's key equivalent; a button titled "Cancel" gets Escape and one titled "Don't Save" gets Command-D (unless it is the first), now also when the library is localized and the application passes the English title.

The panel shows the alert's own buttons instead of copies of the first three, as Cocoa does: `[[[alert buttons] objectAtIndex: 0] window]` is the alert's window, what the caller changes on a button (enabled state, key equivalent, tag) shows, and clicking any of them ends the alert with its tag, also through `-performClick:`. The buttons keep the alert as their target, which passes the click on to the panel. All this works with `-runModal` and with both `-beginSheetModalForWindow:` variants.

Reference pages matched (the Cocoa API reference for AppKit's NSAlert): `NSAlert` (class overview), `accessoryView`, `layout()`, `showsSuppressionButton`, `suppressionButton`, `addButton(withTitle:)`, `buttons`, `runModal()` and `beginSheetModal(for:completionHandler:)`.

Intentional differences, none of them in the API:
- The header declares accessor methods, like the rest of `NSAlert.h`, rather than `@property`; dot syntax (`alert.accessoryView = view`, `alert.suppressionButton.state`) works the same.
- The checkbox keeps the title "Do not show this message again" also for alerts with several buttons; newer releases of the reference title it "Do not ask again" there.
- `-suppressionButton` always returns the checkbox; the reference declares it nullable but describes it as always there.

The new test `Tests/gui/NSAlert/accessory.m` covers the defaults, the frames of the accessory view and the checkbox inside the panel (no overlap with the text or the buttons, alignment, growth of the panel), the return codes and key equivalents of five buttons, and runs the alerts for real: a timer in the modal run loop clicks the checkbox and a button, through `-runModal`, a sheet with a completion handler and a sheet with a modal delegate. Run under Xvfb with `-GSTheme GNUstep`:

```
$ cd Tests && xvfb-run -a gnustep-tests gui/NSAlert/accessory.m
$ xvfb-run -a gui/NSAlert/obj/accessory -GSTheme GNUstep

master:
Failed set:        accessory.m ... problem in NSAlert accessory view and suppression checkbox.
Failed test:       accessory.m ... an alert has no accessory view by default
Failed test:       accessory.m ... an alert shows no suppression checkbox by default
Failed test:       accessory.m ... the suppression checkbox is a button
...
(the set ends with an exception: -[NSAlert setAccessoryView:] is not implemented)

with the change:
43 Passed, 0 Failed
```

`Tests/gui/NSAlert/contract.m` passes with and without the change. An alert without an accessory view, a checkbox or more than three buttons is laid out exactly as before, and `NSRunAlertPanel()` and its relatives do not use the new code.

cc @pkgdemon
