---
name: gershwin-theming
description: Use when writing, porting or debugging a GNUstep GSTheme (.theme bundle, Eau) - finding the hook a control calls, theme drawing that silently does nothing, titlebar and window manager decoration contracts, NSImage offscreen rendering, crashes in themed panels, adding +load swizzles, or look and behavior left behind after switching themes.
---

# Gershwin theming

A theme is a bundle (`BUNDLE_EXTENSION = .theme`, `<Name>_PRINCIPAL_CLASS`)
whose principal class subclasses `GSTheme`. Most of the work is overriding the
right hooks. The reference theme is gershwin-eau-theme.

## Core rules

1. Read `/System/Library/Headers/GNUstepGUI/GSTheme.h` for the hook list and
   `/Developer/Library/Sources/libs-gui/Source/GSThemeDrawing.m` for each
   default: the default is what an override replaces, and several call each
   other.
2. **Nothing a theme does may be one-way.** A theme bundle cannot be
   unloaded, so every `+load` swizzle, image name, font face, DO registration
   or view put into a window must be undone on `-deactivate`.
3. Guard every swizzled method with an "is my theme active" flag and chain to
   the original otherwise.
4. Check that a swizzled method is implemented by the class itself, not
   inherited; exchanging an inherited Method patches the superclass for every
   class in the process.
5. libs-gui is built without ARC: `object_setIvar()` into its ivars does not
   retain.
6. Window hints for the WindowManager use standard properties
   (`WM_WINDOW_ROLE`, `WM_TRANSIENT_FOR`), set before the map; never
   vendor-prefixed ones.
7. Install to the SYSTEM domain only; test on a private display, straight from
   the build tree.

## Workflow

1. Find the hook (drawing-hooks), override it, check the traps if nothing
   appears.
2. Run `-GSTheme /absolute/path/My.theme` on a private display with a gallery
   app (testing-themes). Compare with `-GSTheme GNUstep` to separate theme
   bugs from libs-gui bugs.
3. Check titlebars under the real WindowManager (window-manager-contract).
4. Switch away and back and diff screenshots (switching-tests); audit for
   one-way changes.

## Task -> reference

| Task | File |
|---|---|
| Which hook a control calls, menus, NSPathControl | [references/drawing-hooks.md](references/drawing-hooks.md) |
| Drawing silently missing: colors, images, scrollers, fonts, ivar crash | [references/drawing-traps.md](references/drawing-traps.md) |
| Rendering into NSImage, stale pixels, tinting, resizing icons | [references/offscreen-images.md](references/offscreen-images.md) |
| Titlebars, borders, sheets and drawers with the WindowManager | [references/window-manager-contract.md](references/window-manager-contract.md) |
| Running from the build tree, fonts, gallery, headless tests | [references/testing-themes.md](references/testing-themes.md) |
| GNUmakefile/Info.plist checklist, porting drawing code | [references/bundle-and-porting.md](references/bundle-and-porting.md) |
| Activation flag, `_override` mechanism that cannot undo itself | [references/switching-swizzles.md](references/switching-swizzles.md) |
| Leftover buttons, menus, colors, fonts; change not reaching apps | [references/switching-live-state.md](references/switching-live-state.md) |
| Testing a switch, headless theme-change test, audit greps | [references/switching-tests.md](references/switching-tests.md) |
