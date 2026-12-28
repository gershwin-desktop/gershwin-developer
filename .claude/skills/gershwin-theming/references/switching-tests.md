# Testing a theme switch

## Testing a switch

Use an isolated session, never the live desktop (see gershwin-ui-testing). On
top of that:

**Make switching instant.** Waiting out the 30 second housekeeping per switch
makes a multi-switch run very slow. A ten-line tool that posts the
distributed notification turns each switch into a few seconds:

```objc
[[NSDistributedNotificationCenter defaultCenter]
  postNotificationName: @"GSThemePreferenceDidChangeNotification" object: nil];
```

Write the default as the test user, run the tool as the test user, sleep ~6 s.

**Judge a round trip by pixels, not by eye.** Screenshot the same theme before
and after cycling through others and diff:

```sh
compare -metric AE before.png after.png diff.png
```

Everything except an animation and a clock must match. Expected noise: the menu bar clock, the CPU
percentage and the phase of the pulsing default button. Anything well beyond that is a real regression, and
`diff.png` shows **where** - stale icons or fonts look fine in isolation.

**Reproduce with the installed, unmodified theme first.** It separates a
pre-existing bug from the one you just wrote, in one run.

**Symbolize a theme crash.** The Gershwin crash handler writes bundle-relative
offsets:

```sh
addr2line -f -C -e Eau.theme/Eau <offset> ...
```

**Look at the window list before theorising about repaint.** A stale-looking
menu bar was an entire leftover application menu bar window sitting on top of
Menu.app's:

```sh
DISPLAY=<display> xwininfo -root -tree | grep -E "800x22|Menu\""
```

`xrefresh` not clearing a "ghost" is the tell: the pixels belong to another
window, not to a missed redraw.

**Run the theme's ObjectTesting tools.** Adding the activation guard breaks
every tool that links a category source on its own, and a tool linking the flag
file gets `NO` by default - which is right for tools that drive the panel
directly, and wrong for anything that expects the theme's behavior without
setting the flag.

## A headless test for "does a theme change arrive at all"

A switch looks untestable: it seems to want a second theme bundle, a second
process to post the distributed notification, and it changes the global active
theme and the GSTheme default on disk.  None of that is needed, and the test
below runs in the ordinary suite with no display:

- **A theme bundle with no executable is enough.** `+loadThemeNamed:` gets
  `principalClass == 0` and builds a plain `GSTheme` for it, whose `-name` is
  the bundle's file name. So the test lays one down itself - a directory
  `<user Library>/Themes/<Name>.theme` with a `Resources/Info-gnustep.plist` -
  and removes it again. `-activate` then needs no display: `NSApp` is nil, so
  the menu and window passes are no-ops.
- **Drive the default through the volatile argument domain**, which has the
  highest priority in the search list, and post
  `NSUserDefaultsDidChangeNotification` yourself. Nothing is written to disk,
  and nothing waits for the 30 second housekeeping re-read.
  `-setVolatileDomain:forName:` raises if the domain exists, so
  `removeVolatileDomainForName:` first. Posting the notification by hand is
  not cheating: a real defaults write posts that same notification, and what
  is under test is whether anyone is listening.
- **Pin the precondition before the class is first touched.** `+initialize`
  reads the default the first time the class is used, so a test for what an
  application starts with must set the argument domain *before* its first
  `[GSTheme theme]`. Asserting instead that the process "starts on GNUstep"
  passes or fails according to the configuration of the machine running the
  test: with a real theme as default, `+setTheme:` had already run and registered the observer the
  bug is about.

The same three moves fit any `+initialize`-time or defaults-driven behavior,
not just themes.

## Auditing a theme for switchability

```sh
grep -ln "method_exchangeImplementations\|method_setImplementation\|class_addMethod" *.m
grep -n "setName:" *.m            # image names taken over for good
grep -n "_override.*Method_" *.m  # fine, but see the snapshot section
```

Then check: does every swizzle chain when inactive; is there a `-deactivate` at
all; does it undo the image names, the DO registrations and the menu bar
handover; and does a `GSThemeDidActivateNotification` watcher put back what was
handed to live objects.
