# macOS metadata formats

Code: `GWMetadata/GSAppleDouble.{h,m}` (parse/emit including the ATTR blob), `GWMetadata/GSFileMetadata.m` (model, sidecar and xattr I/O). macOS xattr names have no `user.` prefix; Gershwin's `GSXATTR_*` layer uses `user.com.apple.*` on Linux and BSD.

## AppleDouble V2

- Magic 0x00051607, version 0x00020000, 16-byte filler ("Mac OS X" plus spaces on real Macs, ignored by parsers), uint16 entry count, 12-byte BE descriptors {id, offset, length}. Macs order FinderInfo (9) first, ResourceFork (2) last.
- Sidecars must always contain entry 9 (32 bytes, zeros if none) before entry 2 (E15/E17): with only entry 2, 10.6 `tar` fails ("copyfile unpack failed") and `dot_clean` fails ("Merging failed"), losing both FinderInfo and fork.
- ATTR blob (any extra xattr): entry 9 = FinderInfo[32] + pad[2] + header[36] + records + data. Header, big-endian: "ATTR" (0x41545452), debug_tag(4, unchecked), total_size(4), data_start(4), data_length(4), reserved[12], flags(2), num_attrs(2). Records, 4-byte aligned: offset(4, absolute, to the value), length(4), flags(2), namelen(1, including NUL), name. Values packed at data_start; data_length = their sum; total_size = data_start + data_length = end of entry 9.
- Two real 10.6 layouts: a FAT copy pads to 4096 (entry 9 length 3760, empty 286-byte resource map in entry 2); `tar`/`ditto` are compact (entry 2 length 0). ATTR xattrs sorted by name, values unaligned, flags 0. A 16-byte entry 9 is ignored; an ATTR named com.apple.FinderInfo is broken on 10.6 and loses to entry 9.
- HFS+ caps one xattr at 3802 bytes; ext4 at about one block: copying a big ResourceFork xattr needs a sidecar fallback on E2BIG/ENOSPC (the one fallback that is part of the format).

## FinderInfo flags and labels

- fdFlags (bytes 8-9) are big-endian, per Finder.h: label color mask 0x000E, extension hidden 0x0010, custom icon 0x0400, stationery 0x0800, name locked 0x1000, invisible 0x4000, alias 0x8000. Check any script against these values.
- The label field holds Finder's color number, not menu order (E24): 1 Gray, 2 Green, 3 Purple, 4 Blue, 5 Yellow, 6 Red, 7 Orange. Gershwin's GSFileLabel and menu order is 1 Red ... 7 Gray. Translate only via `+[GSFileMetadata finderColorForLabel:]` / `+labelForFinderColor:`.
- Locked in Finder is the uchg/immutable flag only; Finder neither sets nor honors kNameLocked (E18).

## Icons, aliases, location files

- Custom icon (E18): the resource fork must be a classic resource map with `icns` id -16455 (PNG-only ic08/ic09 suffices); a bare icns as the fork is not shown by 10.6. Folder icon: folder gets 0x0400; an invisible file `Icon\r` inside holds the fork (`Icon\r` has 0x4000, not 0x0400).
- Aliases (E19): FinderInfo alis/MACS (folder target fdrp/MACS), fdFlags 0x8400; fork `alis` id 0 (AliasRecord v2) plus `icns` -16496 badge; the data fork holds a bookmark 10.6 ignores (it resolves only from `alis`). Tag 18 POSIX path has no leading slash on the boot volume.
- Location files (E19/E27): XML plist data fork plus `drag` 128, `TEXT` 256, `url ` 256; FinderInfo ilht (ftp ilft, mailto ilma)/MACS, fdFlags 0x0010. Names: http `.webloc`, ftp `.ftploc`, mailto `.mailtoloc`; name = URL without scheme and `//`, with `/` stored as `:`.

## Tags, comments, quarantine

- Tags: xattr `com.apple.metadata:_kMDItemUserTags`, plist array of strings, binary plist on real Macs.
- Comment: xattr `com.apple.metadata:kMDItemFinderComment`, UTF-8 bytes.
- Quarantine (E16): `ditto` and archives keep it; `cp`, `cp -p`, Finder copy and `tar -x` drop it when its flags field is non-zero.

## FAT volumes (E35)

The Mac's kernel msdos driver (not Finder) writes and reads `._` files and presents them as xattrs. Always padded: entry 9 at offset 50, length 3760 (FinderInfo, ATTR block with all other xattrs, zeros), entry 2 at 3810 (286-byte empty map without a fork), size a multiple of 4096 (grows in 4096 steps). Every item with metadata gets one, including `._.DS_Store` and `._.Trashes`. Finder copy never carries quarantine, even HFS+ to HFS+. A plain copy writes no .DS_Store. SMB/NFS behavior is unmeasured.

## Saved searches (E36)

`.savedSearch` is an XML plist: CompatibleVersion 1, RawQuery, RawQueryDict, SearchCriteria. Without SearchCriteria, Finder 10.6.8 crashes on open; SearchCriteria with FXScope (`SCev` this Mac, `SCcf` current folder, `SCsf`), FXScopeArrayOfPaths and CurrentFolderPath (no FXCriteriaSlices) opens fine. RawQuery terms: `_kMDItemGroupId = 13` (images), `kMDItemDisplayName = "*x*"cd`, `kMDItemFSLabel = 6` (red), `InRange(kMDItemContentModificationDate,..)`. Default folder `~/Library/Saved Searches` (with an empty `.localized`); FinderInfo flags 0x0010.
