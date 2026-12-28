# Running and testing a theme

`GSTheme +loadThemeNamed:` accepts an **absolute path**, so a theme runs out of
the build tree:

```sh
Xvfb <display> -screen 0 1280x900x24 -nolisten tcp -ac &   # never the live desktop
DISPLAY=<display> FONTCONFIG_FILE=/System/Library/Preferences/fonts.conf \
  ./Test/gallery.app/gallery -GSTheme /path/to/My.theme
DISPLAY=<display> xwd -root -silent | convert xwd:- shot.png
```

A relative path does not work: a non-absolute name is reduced to its last
component and looked up in the standard `Themes` directories.

**Fonts.** The `fonts.conf` in `/System/Library/Preferences` scans `/System/Library/Fonts`
and `~/Library/Fonts`. For a bundled font, drop the `.ttf` in
`~/Library/Fonts/<Name>/`, `fc-cache -f` it, confirm with
`fc-match "<Family>"`, and remember to remove it again when you are done.

**Build a gallery.** One window holding every control the theme draws, plus a
view that calls the WM selectors above to preview an active, an inactive and a
floating (`NSUtilityWindowMask`) title bar with the frame border underneath.
That makes decorations inspectable with no window manager at all, and it is the
fastest way to see a whole theme at once. Give the table a data source, or the
scrollers stay disabled and you cannot see the knob or arrows. Add a main menu
too: menus are drawn by hooks nothing else exercises.

**Headless ObjectTesting** (see gnustep-testing for the framework):

- Set `GSScaleFactor` in the defaults **before** anything reads it. The usual
  scale-factor helper falls back to `[[NSScreen mainScreen] backingScaleFactor]`,
  and there is no screen in a headless test.
- `[[MyTheme alloc] initWithBundle: nil]` works for geometry and color tests;
  `-initWithBundle:` tolerates nil.
- Link the theme's `.m` files into the test tool via
  `t_X_OBJC_FILES += ../Theme.m ...`, and leave out any file whose `+load`
  swizzles something unrelated to what you are proving (a font category, say).
- `-whiteComponent` is only defined for a white color space. A gray that has
  been through `colorUsingColorSpaceName: NSCalibratedRGBColorSpace` must be
  read off `redComponent`.
- Good things to pin: widget slots per style mask **and** per scale factor,
  empty rects for absent widgets, border colors at depth 0 / 1 / last / past
  the end, the unit rounding, and the accent scheme table.

- Private test runs: set `GNUSTEP_HOME`, not only HOME, or the real user's
  defaults (GSScaleFactor) leak in. Apps are single-instance per user across
  displays: a second copy exits 0, so run live checks one after the other.
