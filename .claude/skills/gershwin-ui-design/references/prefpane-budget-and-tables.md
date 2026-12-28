# Pane height budget, tabs in boxes, mode-dependent editors, table rows

### Height budget: the pane area is fixed

System Preferences shows every pane in the same area and never resizes the
window when switching panes (expect about 640x440; the host sizes its window to
the icon grid at launch, so measure it, do not assume). A box that does not
fit is not scrolled or visibly clipped: it is laid out below y=0 and simply
vanishes.

Add up the column before adding a box:

```
  top margin 15
+ each box height (formula above) + 12 between boxes
+ 8 above the status line + status 20 + bottom margin (12 or 20)
<= pane height (440)
```

If it does not fit:
- Merge a one-row box into a related box as an extra row (saves the
  box frame and gap, costs one row).
- Let exactly ONE box, the one with flexible content (tab view, table,
  graph), take the remaining height: compute it as
  `yBelowPreviousBox - (bottomMargin + statusH + 8)` and give it
  `NSViewHeightSizable` (both vertical margins fixed) instead of a
  hard-coded height, so it also follows a host that is taller or shorter.
- Build `createMainView` at the real pane height (440), not a nominal one.

### Tab view inside a group box

- Tab view frame inside the box: `(8, 8, boxW - 16, boxH - 8 - 14)`. The
  tab bar takes 25px, so usable content is about `tabViewHeight - 26`
 .
- Create each `NSTabViewItem`'s view yourself, sized from
  `[tabView contentRect].size` (see resizing-and-containers.md), `Width|HeightSizable`, and lay
  rows out from that height. Never keep a `kTabContentHeight` constant: it
  puts rows below the visible area.
- Tab rows: `NSViewMinYMargin` (top-anchored). The flexible element (graph,
  table): `Width|HeightSizable`. A right-hand control column:
  `NSViewMinXMargin | NSViewMinYMargin`.
- If the tab is too short for "big element above N rows", put the rows in
  a fixed-width column beside the element (label 74 + slider 100 + value
  60, 8px gaps) and let the element take the full height. Do the arithmetic
  first.

### Mode-dependent editors: show what the other modes do

Do not simply gray out an editor because the selected mode does not use it:
a blank, grayed curve under the "System" profile read as "the curve cannot
be edited". Instead show what the selected mode actually does, read-only:
its real curve and parameters (e.g. libinput's adaptive curve at the current
speed setting), with non-editable handles drawn gray and parameters that do
not apply shown as "-" (Flat has no Start/End). Only the editable mode
("Custom") takes input. The view then answers "what am I getting now", and
the pop-up is the obvious way to the editable mode. Keep "editable" and
"what is drawn" separate in the view's API (e.g. `curveEnabled` plus a
sampled `displayedGains` override).

### Measure the real pane in the isolated session

The host opens the pane named by its first non-option argument
(`openPaneFromCommandLineArguments`), so no click is needed:

```bash
sudo -u <test-user> env DISPLAY=<display> HOME=<test-home> \
  GNUSTEP_USER_ROOT=<test-home>/.GNUstep \
  FONTCONFIG_FILE=/System/Library/Preferences/fonts.conf \
  sh -c '. /System/Library/Makefiles/GNUstep.sh; \
         /System/Applications/SystemPreferences.app/SystemPreferences Mouse &'
```

Dump the tree with DriveUI (see gershwin-ui-testing)
and check every box: no negative y, 12px between boxes, lowest box
`>= status top + 8`. Xvfb has no touchpad, TrackPoint or battery, so
device-dependent views are hidden there: hidden views still appear with
their frames (hidden=1), but the content of unselected tabs does not.
Compute those from the same numbers, and test custom views in a probe
window (see gershwin-ui-testing).

### Table rows with an icon and a name

A list of apps/items with an icon column plus a text column (e.g. the Force
Quit panel in Menu):

- Keep the standard row pitch. NSTableView's pitch is `rowHeight` +
  `intercellSpacing.height` (GNUstep default 20 + 2). Taller rows are
  noticeable. To make icons bigger without taller rows, give the spacing to the
  cells: `setIntercellSpacing:NSMakeSize(w, 0)` + `setRowHeight:22` - same
  22px pitch, and the icon can be 22px.
- `setSize:` the icon to the row height (copy the image first; the
  workspace icon is shared). Many app icons have transparent margins in the
  artwork, so a 22px Terminal icon shows only ~16px of picture - this is
  expected, not a scaling bug.
- `NSImageCell` centers vertically by itself (`NSImageAlignCenter`, set it
  explicitly anyway). A plain `NSTextFieldCell` draws the text at the TOP
  of any row taller than the text, so the name sits above the icon's center
  line. Use a cell that centers its title (the same trick as libs-gui's
  `GSVerticallyCenteredTextFieldCell` in GSCharacterPanel.m):

```objc
- (NSRect)titleRectForBounds:(NSRect)bounds
{
    NSRect r = [super titleRectForBounds:bounds];
    CGFloat h = [[self attributedStringValue] size].height;
    r.origin.y = bounds.origin.y + floor((bounds.size.height - h) / 2);
    r.size.height = h;
    return r;
}
```

  Keep it even when the rows look fine at 20px: icon and text must share
  one center line at any row height.
- A plain `NSTextField` label also draws its text at the top of its frame
  (no vertical centering). To center a label optically on a bullet or
  icon, place it by its baseline, not by frame centers: the eye takes the
  middle of mixed-case text at `baseline + (capHeight + xHeight) / 4`.
  For a row middle `m`: `labelY = m - (cap + x)/4 + ascender - height`
  (font metrics from NSFont; Inter Medium 11pt: asc 10.66, cap 8.0, x 6.0).
  Centering frames put the text ~4pt too high at 13pt. See
  `+labelOriginYCenteringFont:height:atY:` in AssistantKit's
  GSAssistantWindow.m; a wrapped two-line label keeps its first line on the
  bullet's middle.
- Verify by cropping a screenshot of one row and scaling it 400-500%;
  compare the icon's and the text's vertical centers with the row's.

---
