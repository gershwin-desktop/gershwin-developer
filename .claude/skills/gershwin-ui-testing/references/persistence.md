# Testing geometry and icon position persistence

1. Open the folder; note window frame and icon positions.
2. Move or resize the window (`xdotool windowmove` updates GNUstep's frame).
3. Close through the app (Command-W). Workspace persists to `.DS_Store`, or to
   the per-volume cache `~/Library/Caches/com.apple.finder/<VOL>.DS_Store` for
   unwritable folders such as `/`.
4. Reopen and compare.

Dump with gershwin-workspace `Tools/dsutil` (`dsutil dump <file>`): geometry
is `fwi0`/`bwsp`, positions `Iloc`.

## Pitfalls

- Volume cache keying follows Finder: directory window settings
  (`bwsp fwi0 icvo vstl`) by FULL PATH, per-file `Iloc` by BARE filename. Never
  write `<dir>/<name>` keys (`GWVolumeCache writeInfo:forDirectoryPath:`). Bare
  entries are volume global; removing a directory record does not clear them.
- `updateDefaults` on close must reload current settings first, or it writes
  stale positions over a drag or Clean Up.
- Geometry strings use `stringWithSavedFrame` format
  (`"450 531 516 300 0 0 1920 1058"`), which `NSRectFromString` cannot parse.
  Values are screen pixels (see skill `gershwin-display-scaling`).
- Overlapping icons on reopen: stale `Iloc` entries for removed or renamed
  files (including localized standard folder names) collide with live ones.
  Skip entries that are not on-disk children
  (`DSStoreInfo loadIconEntriesFromStore:`,
  `GWVolumeCache readInfoForDirectoryPath:`), give a position only to its first
  claimant (`FSNIconsView showContentsOfNode:`), and key by `[node name]`, never `displayName`.
- Raw X11 icon drags are unreliable; to change positions prefer Clean Up.

## Interop check

Read the file with the independent `ds-store` Python module (install it in a
venv):

```sh
python3 -c "from ds_store import DSStore
with DSStore.open('<file>','r') as d:
    [print(repr(e.filename), e.code) for e in d]"
```

Directory records show full paths, `Iloc` bare names.
