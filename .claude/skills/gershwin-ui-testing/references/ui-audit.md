# Auditing an application's windows

Look bugs hide behind the developer's English, scale 1.0, own fonts. Look at
every window as the user sees it, then fix each finding test first.

## 1. Match the conditions

Read passively: `defaults read NSGlobalDomain GSScaleFactor` (may print
`1,1`), `NSLanguages`, and the font environment of one of the session's
processes (`tr '\0' '\n' < /proc/<pid>/environ | grep -i font`). Sessions
export `FONTCONFIG_PATH=/System/Library/Preferences` and `FONTCONFIG_FILE=
.../fonts.conf`; without them a test user measures with substitute fonts.
Pass everything on the command line, nothing to undo:

```sh
. /System/Library/Makefiles/GNUstep.sh
export DISPLAY=:$N FONTCONFIG_PATH=/System/Library/Preferences \
  FONTCONFIG_FILE=/System/Library/Preferences/fonts.conf
exec "$APP" -NSUseRunningCopy NO -GSScaleFactor 1.1 -NSLanguages '(German)'
```

A window of the real session may be captured read-only
(`import -window <client id>`), with no input. In a harness that refuses
compound shell lines, put multi-step helpers in script files the test user can
read, with an output folder it can write.

Use a slot with a large screen (isolated-session.md) and wait two seconds
after a window opens.

## 2. Open every window by script

Walk the menus (`drive_ui menu_invoke i j`), diff the top-level window list to
find the new title, crop the capture to its frame (y =
`screen_height - (y + h)`, plus titlebar margin), inspect at full size and at
200%. Select items so inspectors show each state. Localized panels rename
titles and buttons: match case-insensitively.

## 3. English left in a translated UI

Dump `get_full_tree` of every window and `drive_ui menu`; report texts that are
keys of the German table whose German differs:

```python
de = {k: v for k, v in pairs('German.lproj/Localizable.strings')}
suspects = {k for k, v in de.items() if k != v and len(k) > 2}
```

Ignore internal ones ("Window" image cache windows, "Title" separator boxes).
Grep for literals without `_()`:

```sh
grep -rnE '(initWithTitle|addItemWithTitle|setTitle|setToolTip|setStringValue|setPlaceholderString|labelWithString|pushButtonWithTitle|checkboxWithTitle)\s*[:=]\s*@"[A-Za-z]' --include=*.m .
```

Also `@{ @"title": @"..." }` menu tables. Model-supplied names (templates,
effects) are translated where shown; let the translation test collect them.

## 4. Bug classes and fixes

- Label column too narrow in German: measure ALL labels, including ones added
  later; a source check comparing `addRowWithLabel:` with the measured list.
  For run-time labels widen after building (`[[field cell] cellSize].width`),
  shift following views right and shrink them so the value column stays put.
- Button title cut off: widen to `ceil([[button cell] cellSize].width)` after
  `setTitle:`/`setFont:` and lay out rows from button frames. A shortened
  translation in the strings file is the tell.
- A dialog that never reads the document: check every field starts from it,
  presets keep aspect and frame rate, popup item count matches its enum.
- Gray bands behind labels painting window color inside tab panes: transparent
  labels there.
- White boxes: a plain NSTextField label needs `setDrawsBackground: NO` (test:
  no non-editable, unbordered, unbezeled field draws a background).
- Check mark in a popup title: items added to `[popup menu]` keep on-state
  images; `setOnStateImage: nil` and `setMixedStateImage: nil`.
- Layout creeping on resize: resize wider and back a few times and compare all
  frames (a unit test, no screenshots). `NSSplitView` rounds each pane's share:
  give it `splitView:resizeSubviewsWithOldSize:` that keeps side panes. A view
  laying out another from its own new width before that one got its size:
  lay each container out from its own width on
  `NSViewFrameDidChangeNotification`. Ignore theme-added views (grow box).
- Panes narrower than designed leave lopsided margins: lay out from the visible
  width, let sliders give.
- Wrapped text measured as one line: `boundingRectWithSize:options:
  attributes:` returns one line here; use NSTextStorage + NSLayoutManager +
  NSTextContainer `usedRectForTextContainer:`.
- Menu actions lose the document while a plain NSWindow panel is main
  (`currentDocument` is nil): resolve the document explicitly.
- One X window per drawn picture: `NSImageCacheNever` for one-shot frames.
- Bold smeared text at fractional scale: skill `gershwin-display-scaling`.
- Unlabeled slider columns, chosen list item not shown selected, new entry not
  selected for editing, truncated descriptions (two-line rows,
  `setWraps: YES`), empty default output path (suggest one, create the folder
  on use).
- Theme limitation, report it there: Eau draws disabled text fields and
  sliders like enabled ones.

## 5. Close the loop

A failing unit test per finding (provoke in English: a label longer than the
column). Rebuild, look again under the same conditions, then run the suite,
end-to-end and overdraw tests at the user's scale.
