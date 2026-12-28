# Verifying a layout with DriveUI

Never eyeball a screenshot. DriveUI gives exact, assertable geometry.

### Inspect the tree

```bash
PID=$(pgrep -x MyApp)   # -x: exact comm name
drive_ui --pid $PID get_full_tree | grep "MyApp Window Title"
```

Each row: `depth class text tag frame screen_frame hidden object_id window stability`.

- `frame` is the widget-local rect; `screen_frame` is absolute screen coords.
- To read a specific row's screen Y: `grep 'Label:' | grep -o 'y = [0-9]*'`.

### Verify top-anchoring (the key test)

1. Note a row's screen Y at the current window size.
2. Resize the window TALLER: `xdotool windowsize $WID <w> <h+150>`.
3. Re-read the same row's screen Y. It must be **unchanged** (top-anchored).
   If it moved down/up by the delta, the row is bottom-anchored - add
   `NSViewMinYMargin`.

### Verify horizontal layout

1. At a narrow window, note field right edge and Browse button left edge.
2. Widen the window; re-read. The field must stretch and the button must hug
   the right edge (their gap stays constant). If the button stays put and the
   field overlaps it, the button needs `NSViewMinXMargin`.

### Verify tab content fits

Read the lowest row's `frame` Y; its bottom edge must be `>= 20` and within
the tab view's visible content area. If it's negative or below the area, the
tab view content height was computed from the wrong placeholder - fix the
`tabInTabView:` sizing, not the row count.

### Fill/read fields to test live behavior

Click first, then type (a bare `type` without a prior click can miss):

```bash
BRID=$(drive_ui --pid $PID get_full_tree | grep 'BootROM:' ... )
drive_ui --pid $PID click "$BRID"
drive_ui --pid $PID type "$BRID" "/path/to/file"
drive_ui --pid $PID get "$BRID"      # assert round-trip
```

---

## Pre-review checklist

Before building, trace the layout by hand:

- [ ] Every row uses top-down Y math from the **real** container height
      (tab content rect, not a placeholder).
- [ ] Every row's controls are `NSViewMinYMargin` (top-anchored).
- [ ] Wide fields/popups are `NSViewWidthSizable | NSViewMinYMargin`.
- [ ] Trailing Browse/... buttons are `NSViewMinXMargin | NSViewMinYMargin`.
- [ ] Footer/status strips are `NSViewMaxYMargin`; the bottom bar is
      `NSViewWidthSizable` only.
- [ ] Window-level strips do not overlap the tab view's y-range.
- [ ] Lowest control bottom edge `>= METRICS_CONTENT_BOTTOM_MARGIN (20)`.

For pref panes additionally:

- [ ] Left/right margins symmetric: either lay out against the window content
      width, or use the MainView subclass + `relayoutWithWidth:` pattern
      (prefpane-layout.md) - never rely on the raw view bounds (the +5px quirk).
- [ ] Group boxes only around 2+ related items; single controls sit directly
      on the view.
- [ ] Status line does not overlap the lowest box/control.
- [ ] Box heights + gaps + status fit the MEASURED pane height (440); no
      box or row has a negative y.
- [ ] One flexible box takes the remaining height; tab contents are sized
      from `contentRect`, not a constant.
- [ ] An editor locked by a mode still shows what that mode does
      (read-only values, gray handles), never a blank or stale grayed state.

After building, re-run the DriveUI checks above at two window sizes.

---

## Testing pitfalls that look like layout bugs

### `pkill -f "SomeApp.app"` kills the shell, not the app

`pkill -f PATTERN` matches the FULL command line of every process - including
the very shell running the `pkill` command (the pattern string appears in its
own argv). The shell dies mid-command and the tool times out. Also, GNU/Linux
comm names are truncated to 15 chars: `SystemPreferences` is `SystemPreferenc`.

Use the exact comm name (truncated), not `-f`:
```bash
pkill -9 SystemPreferenc     # NOT pkill -f "SystemPreferences.app/..."
```

### Lingering single-instance processes consume new launches

If the app registers a DO service (single-instance), a stale instance that
survived a bad `pkill` will absorb every subsequent launch: the new process
connects over DO, forwards the request, and exits with no UI - so DriveUI
"sees nothing". Before measuring, verify no instance is left:
```bash
ps aux | grep "[S]ystemPreference"   # bracket avoids matching the grep itself
```
and kill by exact comm if one lingers.

### Adding a temporary NSLog to confirm geometry

DriveUI's tree dump can be flaky/truncated. A quick, reliable alternative:
log the frames once from `relayoutWithWidth:` / `viewDidMoveToWindow:`
(`NSStringFromRect(...)`) and read the app log. Remove the log before
committing.

---
