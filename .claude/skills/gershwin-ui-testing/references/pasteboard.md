# Pasteboard interop

## Never test on the general pasteboard

gpbs serves ONE general pasteboard per user, not per display: a test on an
isolated Xvfb as yourself overwrites the real clipboard. Use private named
pasteboards, and let code under test take the pasteboard as a parameter
(default `generalPasteboard`):

```objc
NSPasteboard *pb = [NSPasteboard pasteboardWithName: @"test-paste"];
[pb declareTypes: types owner: nil];
[pb setData: data forType: type];
/* ... */
[pb releaseGlobally];
```

Tests that must exercise Edit/Copy run as a test user.

## Write

- Text: RTF and plain text (`NSStringPboardType`); every consumer reads plain.
- Vector objects: one `image/svg+xml` document for the whole selection, the
  app's private type for lossless in-app paste, plain text if any text exists.
- Private type names are reverse DNS: `io.github.gershwin-desktop.*`.

## Read

Own private type, then rich (RTF, SVG), then plain. Decide the kind from the
offered type list in one pure function, testable without a pasteboard.

Renaissance `Shared/Pasteboard` shows this: `RENPasteboardTypes`
(`RENPasteboardKindOfTypes()` returns Artwork/RichText/PlainText/Nothing),
`RENRTFWriter`. Its Page app reads RTF with its importer and places SVG via its
vector importer from a content-named file in the user's cache directory, as one
undo step "Paste".
