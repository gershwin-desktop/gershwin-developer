# Display, language, link pitfalls

## When a display is needed

`NSBitmapImageRep` creation, `-bitmapData` and PNG/JPEG/TIFF encoding need no display. A graphics context (`graphicsContextWithBitmapImageRep:`, `-lockFocus`, `NSApplication` start) does: gnustep-back connects lazily on the first such call. Reported behavior: with no `DISPLAY` that call raises `NSWindowServerCommunicationException` at once, and without a prior `[NSApplication sharedApplication]` it can hang instead. Confirm with a throwaway probe before writing the real code.

- A tool needing a display gets its own Xvfb on a fixed display number, refuses to run if the socket exists (check, do not assume), sets `DISPLAY` only for that command, and tears it down. All other tools keep `DISPLAY` unset even if the shell has `:0`.
- Geometry and model code of an NSView subclass is testable headless (layout, grouping); fonts, `sizeWithAttributes:` and focus locking need a backend. Keep drawing in `-drawRect:` and decisions in callable methods. Code drawing via NSBezierPath/NSGraphicsContext should assume a display.
- No screen headless: code reading `[[NSScreen mainScreen] backingScaleFactor]` dies. Set the default read first (`[defs setFloat: 1.0 forKey: @"GSScaleFactor"]`) and invalidate any cache between cases.
- A tool creating menus or windows on a private display with the user's defaults blocks for minutes in `-[Eau _ensureMenuServerConnection]` waiting for Menu. Run with `-GSTheme GNUstep` unless the theme is under test.
- ARC probe windows: `NSWindow *w` in a function is released at its end and never appears; keep it `static`.

## Localized strings

A test checking shown text passes in CI and fails on a non-English desktop. `NSLanguages` in the argument domain does not help (the computed list is copied into the higher GSPrimaryDomain at startup). First thing in `main`:
```objc
[NSUserDefaults setUserLanguages: [NSArray arrayWithObject: @"English"]];
```
(volatile). gershwin-components has `GSTestUseEnglish()` in `Tests/GSTestLanguage.h` (and `GSTestPlainTheme.h`). Verify with the user's locale and `LANG=C`.

## Link errors

`undefined reference to __start___objc_constant_string` (gnustep-2.0 ABI): short literals are tagged objects, so a file with only short ones has no constant string section. Add one literal longer than about 8 characters.

## Singletons writing to disk

A singleton writing under `~/Library` (thumbnail cache, defaults) needs a test-only category redirecting its path after construction; setting `HOME` is not enough (verify: `NSHomeDirectory()` reads the passwd entry). `PASS` on or print the redirected path before the code can write, or the test fills the user's real cache.
