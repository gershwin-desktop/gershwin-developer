# Finder behavior (Mac OS X 10.6; newer systems may differ)

Evidence numbers (E1...) refer to `Documentation/interop/evidence.md`.

## Which file holds a folder's records

- View and window records (icvp, lsvp, bwsp, vstl) of folder F live in the parent's .DS_Store under F's on-disk name. 10.6 ignores "." records in F's own store; newer systems read ".", so write both and read the parent first.
- Exceptions: volume root and home folder use "." in their own store. The Desktop window follows the normal rule ("Desktop" record in ~/.DS_Store).
- F's own store holds only per-item Iloc and cmmt.
- Read-only parent or volume: 10.6 persists nothing.
- vstl is written only when "Always open in <view>" is ticked; AppleScript `current view` writes nothing (global FXPreferredViewStyle).

## Record contents

- icvp is ignored as a whole unless textSize, gridSpacing, labelOnBottom, showItemInfo, showIconPreview, arrangeBy and all three backgroundColor keys are present; viewOptionsVersion must be 0.
- Background picture: backgroundType 2 plus backgroundImageAlias, a classic AliasRecord v2 with HFS path tag 2 (a POSIX-only tag 18 alias is not honored); BKGD/pict are ignored.
- scrollPositionX/Y (icvp, lsvp): reals, offset of the visible top-left from content top-left, points, y down.
- lsvp wins over legacy LSVO/lsvo/lsvt; View Options writes lsvp only; AppleScript column `visible` writes only legacy records with no visible effect: do not trust it.
- bwsp WindowBounds: bottom-left origin, whole window: AppleScript bounds {l,t,r,b} -> {{l, screenH-b}, {r-l, (b-t)+22}}. ShowToolbar and SidebarWidth are honored per folder; ShowPathbar, ShowSidebar, ShowStatusBar are global preferences only snapshotted into bwsp.
- Finder flushes .DS_Store about 0.4 s after an idle change (coalesced up to 5 s). Closing a window does not flush; AppleScript `quit` does; `killall` loses pending changes.
- Finder snaps off-grid Iloc to its icon grid on display only (the file is still correct). Use grid-aligned positions for exact round trips.

## Column view (E30-E34)

- Options are global, never in a .DS_Store: `com.apple.finder` `StandardViewOptions` -> `ColumnViewOptions` (absent until first changed). Key names are swapped: show icons = `ShowPreview`, show preview column = `ColumnShowIcons`; icon preview `ShowIconThumbnails`, text size `FontSize` (int), width `ColumnWidth` (int, default 205), arrange `ArrangeBy` (dnam modd ascd phys kipl labl).
- Write them only with Finder stopped (`killall -STOP`, write, `killall -KILL`) and typed (int/bool, e.g. Foundation from the Mac's python). `defaults write` plist-string syntax stores strings and wedges Finder (`_getValue:forType:`).
- Column width persists only through Option-drag (global ColumnWidth); a plain grip drag is forgotten on close. The grip is the 15x15 square under each column's vertical scroller (`mac-oracle drag --mods alt`).
- Per folder only `vstl clmv` (needs the "Always open in column view" click) and bwsp in the parent store. Selected path and scroll live in the global `BrowserWindowState` restore list, honored at Finder launch.
