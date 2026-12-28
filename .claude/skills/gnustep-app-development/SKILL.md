---
name: gnustep-app-development
description: Use when building or debugging a GNUstep app feature - preferences, Info.plist and About panel, NSDocument, open/save panels, plug-in bundles, FFmpeg playback, NSOpenGLView, image grids, Secret Service, NSNetService, offline sync, hover cursors, menu/toolbar state, pointer-driven animation, state machines, or VST3 plug-in GUIs.
---

# GNUstep application development

Find the area in the table and read that reference before writing code; most
of these behaviors differ from Cocoa documentation.

## Core rules

- Read libs-gui/libs-base/libs-back sources
  (`/Developer/Library/Sources`) when behavior is surprising; the cause is
  often a framework gate, not app code. Local fixes live in
  `/Developer/Library/Patches`.
- Install to the SYSTEM domain, never LOCAL.
- Fail hard: no silent fallbacks for unreadable data, taken bus names or
  mismatched plug-in versions.
- No GCD: use `NSThread`, `NSOperation`, run-loop watchers, and
  `performSelectorOnMainThread:` including the modal and event-tracking
  modes (skill gnustep-porting).
- Modes and lifecycles are explicit state machines; the UI renders from one
  source of truth.
- Never write back a user-only default.
- Keep the GUI thread unblocked (network, DNS, decoding, sync).
- Braces on every `if`/`for`/`while`.

## Workflow

1. Read the reference for the area.
2. Put logic in a Foundation-only model class and test it first (skill
   gnustep-testing).
3. Verify the UI live in an isolated session with DriveUI, never on the
   logged-in desktop, also at a GSScaleFactor other than 1 (skills
   gershwin-ui-testing, gershwin-display-scaling).
4. Build clean without warnings.

## References

| Task | File |
|---|---|
| User defaults: write-back, live reload, naming, testing | [references/preferences.md](references/preferences.md) |
| Info.plist, About panel keys, gnustep-make merge | [references/info-plist.md](references/info-plist.md) |
| NSDocument apps: open, save, menus, sheets, recovery | [references/documents.md](references/documents.md) |
| Offline sync, 3-way merge, injectable network transport | [references/synced-documents.md](references/synced-documents.md) |
| Open/save panels, cells, panel testing | [references/open-save-panels.md](references/open-save-panels.md) |
| Plug-in bundles: layout, makefiles, discovery, dlopen failures | [references/plugin-bundles-build.md](references/plugin-bundles-build.md) |
| Plug-in contract, state, ARC/GPL imports, sockets, menus | [references/plugin-bundles-design.md](references/plugin-bundles-design.md) |
| FFmpeg + libao playback, fades, video | [references/media-playback.md](references/media-playback.md) |
| NSOpenGLView: scaling, hiding, resize flashes | [references/opengl-views.md](references/opengl-views.md) |
| Image grids: cache, memory, lazy loading | [references/image-grids.md](references/image-grids.md) |
| Keychain.app, Secret Service, libdbus on the run loop | [references/secret-service.md](references/secret-service.md) |
| NSNetService / NSNetServiceBrowser debugging | [references/zeroconf.md](references/zeroconf.md) |
| Wrong cursor on hover | [references/hover-cursors.md](references/hover-cursors.md) |
| Checkmarks, toolbar state, grayed or dead menu items | [references/state-indicators.md](references/state-indicators.md) |
| Animation following the mouse | [references/pointer-animation.md](references/pointer-animation.md) |
| State machines and transition tables | [references/state-machines.md](references/state-machines.md) |
| VST3 plug-ins with a GNUstep GUI | [references/vst3-plugins.md](references/vst3-plugins.md) |
