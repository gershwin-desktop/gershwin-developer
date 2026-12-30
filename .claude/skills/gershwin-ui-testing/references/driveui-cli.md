# DriveUI: fast inspection and driving

- `DriveUI.bundle`, loaded into GNUstep GUI apps through the
  `GSAppKitUserBundles` default, serves the widget tree read-only on
  `/tmp/driveui.<pid>.sock` (one tab-separated line per item).
- `drive_ui` (`/System/Library/Tools/drive_ui`) reads it and performs all
  input as real X11 events, so it works with localized UIs and modal dialogs.
  No Distributed Objects, pipes into `grep`.
- Source: `DriveUI/` in the gershwin-developer checkout (bundle `DriveUI.m`,
  CLI `drive_ui/main.m`, harness `uitest/`), built and installed to SYSTEM by
  `Library/Scripts/install-system-domain.sh`.

## Internals (for maintainers)

The bundle's socket thread never blocks on the main thread: it posts each
request without waiting, also in `NSModalPanelRunLoopMode` and
`NSEventTrackingRunLoopMode` (so modal dialogs work), times out reads, ignores
SIGPIPE and wraps handlers in `@try`. It never calls actions on the app; all
triggering is X input (calling `performClick:` or `makeFirstResponder:` from
tooling is unreliable or crashes). After changing it, rebuild, install and
restart the target app.

## Setup

- `export DISPLAY` is not enough discipline: prefix every call, because input
  goes to whatever `$DISPLAY` says.
- No socket: check `/System/Library/Bundles/DriveUI.bundle` exists,
  `defaults read NSGlobalDomain GSAppKitUserBundles` lists it, and the app was
  started after the bundle was installed (restart after any bundle change).
- The socket belongs to the app's user: run
  `sudo -u $U env DISPLAY=:$N /System/Library/Tools/drive_ui --pid $P ...`.
- Root has no such default: start the app with
  `-GSAppKitUserBundles "(/System/Library/Bundles/DriveUI.bundle)"` and use
  `sudo drive_ui`. Use the app's pid, not the sudo parent.
- PID: `pgrep -u $U -x <name>` (comm is truncated to 15 chars, e.g.
  `SystemPreferenc`). `pgrep -f` also matches launching shells; `pgrep -a`
  output is not a pid list. Wait for the socket:
  `timeout 20 sh -c 'until P=$(pgrep -u U -x App) && [ -S /tmp/driveui.$P.sock ]; do sleep 0.5; done'`
- With several instances, the one returning many tree lines is live.
- Sockets are named by pid and pids get reused, across users too: a leftover
  owned by another user in sticky `/tmp` cannot be removed by the new app
  ("cannot remove the old socket"; tests report "DriveUI bundle not loaded?").
  Check `ls -l`, remove it, restart.
- `SystemPreferences <PaneName>` opens a pane directly.

## Loop

inspect (`get_full_tree`, `select`) -> diagnose (`diagnose`, `parents`) ->
act (`click`, `type`, `scroll_into_view` then retry) -> verify (`assert`,
`wait_until`, `get`). Prefer structured evidence over screenshots. When a
query is ambiguous, `select` lists candidates; narrow with `--window` or
`--index`. Persist only `high`/`medium` stability selectors.

## Commands

All take `--pid N`. Address widgets by `object_id` (`objc:0x..`, `row:..`,
`menuitem:..`) or `--text <label>`; `--class`, `--tag`, `--window`, `--index`,
`--visible` narrow. Run `drive_ui` without arguments for the current list.

| Command | Purpose |
|---|---|
| `get_full_tree [--json]`, `find_widgets`, `select` | inspect (`select` exits 2 when ambiguous) |
| `click`, `doubleclick`, `rightclick`, `hover`, `focus` | real pointer events (`focus` is a click; never pass a window) |
| `type <id> <text>`, `sendkeys <text>`, `clear <id>` | click and type / type into focus / select all and delete |
| `press [<key>]` | Return, or the named key |
| `chord <mods> <key>` | e.g. `chord control c`, `chord alt shift g` |
| `physical_key <combo>` | real events via xdotool; needed for global grabs |
| `scroll <id> <dir> [n]`, `scroll_into_view <id>` | wheel |
| `drag <id> <dx> <dy>`, `drag_onto <src> <dst> [--hold ms]` | XTest drags |
| `get`, `get_many`, `props`, `font`, `parents`, `app`, `windows`, `modal` | read-only |
| `diagnose` | zero-size, hidden, off-screen, clipped |
| `menu`, `menu_select "Top/Sub"`, `menu_invoke i0 i1 ...` | main menu |
| `select_tab --text <label>` | switch an NSTabView (single-word labels) |
| `activate` | raise the app's front window without clicking |
| `titlebar_buttons "T"` | WM titlebar button rects |
| `assert exists/not-exists/enabled/checked`, `assert contains --text` | exit 0 if it holds |
| `wait_until ... [--timeout N] [--not-exists]` | poll (exit 2 on timeout) |
| `localize <english>` | UI string in the app's language |
| `capture [path]` | root window PNG |

`assert`, `wait_until` and `menu_select` accept English or localized text and
match visible widgets only.

## Snapshot fields (tab-separated)

`depth class text tag frame screen_frame hidden enabled object_id window stability`

- `object_id` is field 9 (`window` 10); field 8 is `enabled` (0/1). Better
  match the pattern than count: `grep -o 'objc:0x[0-9a-f]*'`.
- `text` is the displayed, localized string.
- `screen_frame` is in GNUstep screen coordinates (origin bottom left); for
  xdotool: `x = x + w/2`, `y = screen_height - (y + h/2)`; for a crop the top
  edge is `screen_height - (y + h)`.
- `stability`: `high` non-zero tag or app row, `medium` window row, `low` text
  only.

## What the tree contains

- Hidden views are listed (`hidden=1`, real frames).
- Only the SELECTED tab's view exists; `select_tab` first.
- `GWCompletionEditor` and other NSTextViews show empty text: use `get`.
- Open popup and context menus are not listed.
- NSOutlineView rows can be listed incompletely: confirm with a capture, the
  data file or a gdb read of `numberOfRows`. NSTableView rows are listed and
  clickable as `row:<table>:<index>`.
- Table rows can all show the same text (shared cell): never select by text.
- Every NSWindow in `[NSApp windows]` is listed, including closed ones kept
  alive; for "on screen" use `_NET_CLIENT_LIST` + `_NET_WM_NAME`.
- Re-dump after changes (about a second for panes to update); object ids change
  across restarts and reopened dialogs.
