# .DS_Store on-disk format

Writer: `DSStore/DSStore.m` (`save`); allocator: `DSStore/DSBuddyAllocator.m`; field notes: `DSStore/fields.md`.

## Ground truth

The Mac-generated fixture `Tests/FileViewer/ds_icon.DS_Store` (root at 0x1000, DSDB at 0x40, one 256-byte b-tree node). Ship variants to a Mac and read positions back to see honored versus rejected. The al45tair `ds_store` library is a useful reader reference, but Finder rejects its writer's output: never treat files it writes as working.

## Buddy container (`Bud1`)

- 36-byte header at offset 0: BE32 `1`, `"Bud1"`, BE32 root offset, BE32 root size, root offset again, 16-byte trailer. Buddy-root content starts at `root_offset + 4` (fixed 4-byte gap).
- Buddy root must be block 0 at offset 0x1000 (2048 bytes, width 11, offset-table entry `0x100b`); header `root_offset = 0x1000`. Finder rejects it elsewhere.
- DSDB superblock must be block 1 at 0x40 (32 bytes, width 5, entry `0x45`). Its `page_size` field is 4096 although real nodes are smaller: metadata, not the node block size.
- Allocate b-tree nodes at actual content size rounded to the smallest buddy block (minimum about 256 bytes); Finder rejects nodes padded to 8 KiB. Node addresses are otherwise free.
- Finder does not check free-list contents; keep the allocator consistent, no more.

## B-tree

- Internal node with K pivots has K+1 children: the first K as 4-byte block numbers before each pivot record, the rightmost in `next_node`. `next_node = 0` marks a leaf.
- `levels` = depth - 1 (leaf-only tree stores 0). Off by one is rejected.
- Record length = 4 (name length) + 2*namelen + 4 (code) + 4 (type) + 4 (value length, for blob-like types) + value; it must match the encoded bytes exactly or nodes over/underflow.
- Value type `shor` occupies 4 bytes (value in the low 16 bits). Reading 2 misparses all following records, and load plus save drops them.

## Iloc (icon position)

Code `Iloc`, type `blob`, 16 bytes: BE32 x, BE32 y, then `ff ff ff ff ff ff 00 00` (BE32 0xFFFFFFFF, BE32 0xFFFF0000). Write the two uint32 separately: appending a `uint64_t` on little-endian produces `00 00 ff ff ff ff ff ff`, which Finder reads but differs from the Mac.

## Implementation pitfalls

- Block width: use `bit_length(bytes - 1)`; `bit_length(bytes)` doubles exact powers of two (256 -> 512).
- Multi-level trees: allocate block numbers leaf-first and consume them FIFO when writing. LIFO puts leaf data in too-small blocks and clobbers the root (shows as `NSMallocException` with many entries).

## Probing a rejected file

Parse the buddy root at file offset 0x1004: count, the offset table padded to 256 entries (each address|width), table of contents, 32 free lists. `addr & ~0x1F` is the block offset (file offset adds 4), `addr & 0x1F` the width (size `2^width`). Compare byte ranges against the honored fixture to locate the divergence.
