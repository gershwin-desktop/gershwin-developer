# Testing against a Mac

Needs a Mac reachable over ssh (details and per-OS notes: gershwin-remote-systems). Pass it through `MAC_HOST`, `MAC_USER`, `MAC_PASS`.

## Tools

- `Tools/mac-oracle/mac-oracle` (see its README): run/sh, push/pull with metadata, finder-set/finder-get (view and item options via AppleScript), dump (.DS_Store and xattrs as diffable text), shot (Finder window PNG via CGWindowListCreateImage; `screencapture` writes nothing over ssh), flush, reset/baseline, recipes.
- `Tools/mac-metadata-interop/`:
  - Mac to Gershwin: `generate-fixtures.sh`, then `cd Tests/GWMetadata && gnustep-tests .` (hermetic).
  - Gershwin to Mac: `verify-reverse.sh` writes sidecars with the real GWMetadata sources, ships them, ingests with `dot_clean -m`, compares xattrs.
- Fixtures under `Tests/GWMetadata/interop/fixtures/` are generated and gitignored, except committed Mac-written ones in `fixtures/finder106/`; `._*` files need `git add -f` because of global gitignores.

## Old OpenSSH and transfers

- Old Mac ssh servers need `-o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa`.
- With `sshpass` (`SSHPASS="$MAC_PASS" sshpass -e`), a missing wrapper or option fails quietly ("Permission denied") and leaves a stale file on the Mac: compare `md5` on both ends before trusting any result.
- `scp` keeps neither xattrs nor sidecar semantics, but `._` files travel as files; after unzip move `__MACOSX/._X` next to `X` so GSFileMetadata finds them.
- `for f in *` skips dotfiles: `shopt -s dotglob` before moving files, or sidecars get lost.

## Is a .DS_Store honored?

1. Build a minimal writer (your own `gen_min.m` using the DSStore classes) against the real sources:

```sh
clang $(gnustep-config --objc-flags) -I DSStore -fobjc-runtime=gnustep-2.0 gen_min.m \
  DSStore/DSBuddyAllocator.m DSStore/DSStoreCodecs.m DSStore/DSStoreEntry.m \
  DSStore/DSStore.m DSStore/SimpleColor.m \
  -o gen_min $(gnustep-config --base-libs) $(gnustep-config --gui-libs)
```

2. Copy the result into a test folder on the Mac and verify the hash.
3. `killall Finder; sleep 4`. Finder caches icon positions; without the restart you read stale default-grid positions and wrongly conclude rejection. Every verdict must follow it.
4. Query with an AppleScript that opens the folder in icon view and reads `position of file <name>` (`osascript`). Prefer this text output to screenshots.

Test-code trap: GNUstep `Testing.h` `PASS()` is printf-style (no `%@`) and expands to several statements; always brace `if`/`else` around it.

## 10.6 toolchain

- `/usr/bin/zip` drops all metadata: use `ditto -c -k --sequesterRsrc`; extract with `ditto -x -k`; ingest sidecars with `dot_clean -m DIR`.
- `xattr -w` takes strings only (no `-f`, no stdin): binary values need python with the `xattr` module.
- python 2.6: no `subprocess.check_output`; indexing a `str` gives characters (`ord()`); plistlib writes XML only (`plutil -convert binary1` to write binary, `-convert xml1` to read).
- Spotlight ignores /tmp (build fixtures in `$HOME`) and is slow on new folders: `mdimport <file>` each, poll `mdls -raw -name kMDItemDisplayName`. Multi-name `mdls -raw` separates with NUL.
- A comment set externally never reaches the index; only Finder-set comments appear as kMDItemComment.
- Files with a resource fork are typed `com.apple.alias-file` by mdls.
- Without developer tools there is no SetFile, Rez, DeRez or GetFileInfo.
