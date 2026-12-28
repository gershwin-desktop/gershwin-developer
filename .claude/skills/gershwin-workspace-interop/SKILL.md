---
name: gershwin-workspace-interop
description: Use when working on gershwin-workspace interoperability with macOS or on what it persists - .DS_Store files Finder ignores, icon positions, view settings, windows reopening mirrored or growing, icons jumping after a drop, AppleDouble ._ sidecars, FinderInfo, resource forks, tags, comments, aliases, or regenerating fixtures from a Mac.
---

# Workspace interoperability and layout

Code: `gershwin-workspace` - `DSStore/`, `GWMetadata/`, `FSNode/`, `Workspace/FileViewer/`. Read `INTEROP_DSSTORE.md`, `INTEROP_TESTING.md` and `Documentation/interop/evidence.md` first; they hold the current status and findings.

## Core rules

- The Mac is the reference. Fix Gershwin to match what Finder reads; never hide an incompatibility behind a fallback or a best-effort reader.
- The oracle is a file the Mac generated and a verdict the Mac gave, not another library's output or a Gershwin round trip.
- Window geometry in memory is always GNUstep coordinates (bottom-left, content rect); convert once on load and once on save.
- Laying out twice without a user change must give the same frames.
- Credentials and host names come from the environment (`MAC_HOST`, `MAC_USER`, `MAC_PASS`); never commit them.

## Workflow

1. Reproduce with a file or a measurement (`dsutil dump`, `mac-oracle dump`, widget tree), not by eye.
2. Compare bytes or values against a Mac-written fixture.
3. Add a hermetic test (`Tests/DSStore`, `Tests/FileViewer`, `Tests/GWMetadata`; gnustep-testing).
4. Confirm on the Mac when one is available (verify uploads, restart Finder); otherwise say it was not verified there. GUI behavior: isolated session (gershwin-ui-testing).

## References

| Task | File |
|---|---|
| .DS_Store container, b-tree, record byte formats; Finder rejects a file | [references/dsstore-format.md](references/dsstore-format.md) |
| Where Finder keeps view and window settings, column view | [references/finder-behavior.md](references/finder-behavior.md) |
| AppleDouble, FinderInfo, labels, aliases, tags, FAT, saved searches | [references/metadata-formats.md](references/metadata-formats.md) |
| Drive and test against a Mac (old Mac OS X over ssh) | [references/mac-testing.md](references/mac-testing.md) |
| Window reopens mirrored, drifting or growing | [references/window-geometry.md](references/window-geometry.md) |
| Icons jump, rearrange or change label width | [references/icon-layout.md](references/icon-layout.md) |
