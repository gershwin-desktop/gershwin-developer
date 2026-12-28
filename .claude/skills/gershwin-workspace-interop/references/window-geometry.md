# Window geometry in .DS_Store

Model: `Workspace/FileViewer/DSStoreInfo.m`; cache for unwritable directories: `Workspace/FileViewer/GWVolumeCache.m`.

## Where a window rect can live

- `fwi0` blob: four BE uint16 edges top, left, bottom, right, then a view code (`icnv`, `Nlsv`, `clmv`) and 4 flag bytes.
- `bwsp` blob: XML plist with `WindowBounds` (rect string), `SidebarWidth` and more.
- Folder FinderInfo via `GSFileMetadata windowBoundsForDirectory` (classic spatial case without a .DS_Store).
- The `BrowserWindowState` mirror in `com.apple.finder.plist` stores the full frame including title bar.

For unwritable directories (`/`, read-only volumes) records go to `~/Library/Caches/com.apple.finder/<VOLID>.DS_Store`, where directory records are keyed by full path and per-file `Iloc` by bare filename (volume-global).

## Conventions

On disk y counts from the screen top (Finder); GNUstep from the bottom:

```
gnustep_y = screen_height - ds_top - height
ds_top    = screen_height - gnustep_y - height
```

`bwsp`/`fwi0` hold the content rect. The Finder plist mirror holds the full frame, so that path subtracts the 22 pt title bar on the way in. A full frame passed as content rect makes the window grow on every open/close.

Rule: `DSStoreInfo._windowFrame` is always GNUstep coordinates. Every load converts with `+[DSStoreInfo gnustepRectFromDSStoreRect:]`; the single flip back is `-dsStoreWindowFrameForScreen:` at save time. `GWVolumeCache` must convert too when filling a `DSStoreInfo` from cached entries. Apply the same to new fields.

## The load-modify-save double flip

Symptom: the window reopens mirrored about the screen middle, toggling each time the triggering action repeats: `new = screen_height - old - height`. Cause: a rect in on-disk convention handed to a writer that flips unconditionally. Dangerous paths read and write back:

- `GWVolumeCache writeInfo:forDirectoryPath:` merges the existing record (`mergeMissingFieldsFromInfo:`), so writing only icon positions rewrites the window rect. A Desktop Clean Up can thus move a volume window: Desktop icons include volumes, sharing that cache.
- Anything that loads and saves a `DSStoreInfo` without setting geometry from a live window.

## Reproduce and verify (read the file, not the screen)

```sh
make -C Tools/dsutil
sudo cp <test user home>/Library/Caches/com.apple.finder/<VOLID>.DS_Store ./c.DS_Store; sudo chmod 644 c.DS_Store
Tools/dsutil/obj/dsutil dump c.DS_Store | grep -E "fwi0|bwsp"   # fwi0 as rect(top,left,bottom,right)
drive_ui --pid $P get_full_tree | awk -F'\t' '$1==1 && $2 ~ /GWViewerWindow/'
```

- Test as a loop: record, close, perform the rewriting action, reopen, assert unchanged, repeat. One flip can look plausible; the second run shows the toggle.
- A cache written before a fix stays flipped: assert stability from the first reopen onward.
- `Tests/FileViewer/t_DSStoreInfo.m` documents the in-memory convention; change expectations only deliberately. Run `gnustep-tests Tests/FileViewer` (needs a display).
- If an unrelated test tool there fails to link (missing class in the preamble), confirm on a clean tree before blaming your change.
