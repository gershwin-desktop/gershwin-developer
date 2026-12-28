# .uitest scripts and harness

- `/System/Library/Tools/run_uitest <script>.uitest` runs one test.
  `uitest_tests` runs every `*.uitest` under `$UITEST_SEARCH_DIRS`;
  `Library/Scripts/run-uitests.sh` collects them from `Library/Sources/gershwin-*`
  and the DriveUI control tests. CI entry: `make test`
  (`run-uitests-debug.sh` wraps it and samples CPU to `/tmp/spin.log`). It runs
  in an isolated Xvfb with the `uitest` user.
- Language reference: `DriveUI/UITesting.md`, `DriveUI/Executor.md`; examples
  in `DriveUI/uitest/Tests/control/` and the repos' `Tests/*.uitest`.
- In your own slot (from `cd /tmp`, scripts and capture paths world readable;
  an unwritable `capture` path crashes run_uitest; full env as `session_run`
  in `run-uitests.sh`):
  `sudo -u $U sh -c '. /System/Library/Makefiles/GNUstep.sh; exec env DISPLAY=:N HOME=/home/$U GNUSTEP_USER_ROOT=/home/$U/.GNUstep run_uitest <script>'`
- Just-built tools: `DriveUI/uitest/obj/run_uitest --drive-tool
  <path>/drive_ui/obj/drive_ui script.uitest` (otherwise the installed
  `drive_ui` is used and lacks new subcommands). `uitest_tests` hardcodes the
  installed run_uitest.

## Fixture apps

run_uitest only finds apps in the standard locations, and the test user has
another HOME. Install fixtures to
`/System/Library/CoreServices/Applications` (not `/System/Applications`, which
is for user-facing apps): give the fixture an `APP_NAME` GNUmakefile under the
repo's `Test/` and add
`$MAKE_CMD <app>_INSTALL_DIR="/System/Library/CoreServices/Applications" install`
to `build_ui_test_fixtures()` in `install-system-domain.sh` (a command line
variable overrides the makefile). For theme tests use eau-theme's `EauTest` or
`alerttest` instead of depending on other apps.

## Writing tests

- Fixtures with `shell "cmd"` (`/bin/sh -c`, non-zero exit fails), never `run`
  (types into Workspace's Run dialog, cannot report failure). `${home}` is the
  home folder NAME, `${testdir}` the script's folder; use `~` or absolute paths
  inside `shell`. Bring your own fixtures; never rely on system folders such as
  `/Local` existing. One `shell` line per file, no `for` loops inside.
- Self-healing: a failed script leaves its app open and breaks later tests.
  Start with `shell "pkill -9 -u $(id -u) -x <App>; sleep 1; true"` (`-9`:
  SIGTERM can hang) or close leftover windows (`if window "X"`).
- `pgrep -x` may also return a zombie: `pgrep -n -u $(id -u) -x <App>`.
- Reset state by bundle identifier domain:
  `shell "defaults delete <bundle id> <key> >/dev/null 2>&1; true"`.
- Media: generate with `ffmpeg -loglevel error -f lavfi -i sine=duration=3 ...`.
- Use unique marker strings per step so a stale pasteboard cannot pass.
- Assert the file system, not only icons. Operations run on threads: wait for
  the UI to show the result before testing files.
- Answer panels with `click button "OK"`; `invoke default button` goes through
  the bundle in-process and can close an Eau alert without performing it.
- Prove the check fails (wrong button, `wait until textfield "never" timeout 2s`);
  a failure at an earlier line or at the 2 s default means the control is
  broken. Loop new tests three or more times.

## Behavior that surprises

- `press "Cmd+C"` performs the matching menu item in-process. Real keystroke:
  `press key "Cmd+C"` (xdotool; uppercase letters mean Shift).
- `activate application` in older builds clicked the first widget (moving
  focus, or hitting the Dock and launching apps); current drive_ui activates
  without a click. After `launch application` wait with
  `wait until menu bar "<App>"`.
- `select global menu` is asynchronous (DO): following keys can overtake it.
  Sync on a visible effect (for example Delete, then
  `wait until not exists textfield "marker"`).
- Plain `press` after a menu action may go to the menu window; `press key` and
  `type` focus the app first.
- A dialog opened from a menu may lack focus: wait for the field and click it
  before `type`, or the first characters are lost.
- While editing, the field editor also appears as an NSTextView with the same
  text.
- Menu item `checked`/`disabled`/titles are only as fresh as the last
  `-[NSMenu update]`, which revalidates only open submenus: the app must update
  them when state changes.
- Roles match class names by substring: a `PlayerLabel : NSTextField` is not a
  `textfield`. Keep the base name in subclass names.
- Eau creates NSTextField cells unbezeled: a code-built input field needs
  `setBezeled: YES` and `setDrawsBackground: YES` or is invisible.
- Silently dropped menu actions: read the slot's `_menu.log` ("dropping ...")
  and the app's stderr ("item is disabled").
- `launch application` searches `/System` first, so it runs the INSTALLED app.
  For a build under test symlink it into the test user's `~/Applications` and
  use `shell "openapp <App> >/dev/null 2>&1 &"`, `wait 2s`,
  `activate application "<App>"`. `openapp <App> file...` opens files (files
  before any `-Option`).
- Without `in window`, names match anywhere; browsing windows keep their
  opening title except when spring-loaded.
- Sidebar rows and Dock icons cannot be named in the language: test by hand
  with coordinates from `find_widgets`.
- Windows may open at different places run to run: read frames before aiming.
- A double click right after a view rebuild may be lost: click and
  `select menu "File/Open"`, or wait.
- A held button is released by run_uitest if a script stops between `grab` and
  `release pointer`.

## Window decorations

Titlebars belong to the WM, not to any app tree.

```text
drag titlebar "EauTest" by 200 60
drag titlebar "EauTest" to left edge hold 1s       # right|top|bottom
grab titlebar "EauTest"
move pointer to left edge                          # or: move pointer by 400 50
wait until xwindow "Snap Preview" x = 0
release pointer
click titlebar "EauTest" zoom                      # close|minimize|zoom
assert xwindow "EauTest" width = 400               # x|y|width|height|count
setcount W = width xwindow "EauTest"
```

Geometry is the frame including titlebar, root pixels from top left; x/y may
be negative. Buttons come from `_WINDOW_TITLEBAR_BUTTONS` on the titlebar
window (5 CARDINALs per button: 0 close/1 minimize/2 zoom, x, y, w, h); a WM
without it fails with "no titlebar buttons". Snap and maximize need Menu
running (strut).

## Stray app cleanup

After a failed script, `uitest_tests` closes DriveUI apps that appeared during
it only if their DISPLAY equals the test's and that display is served by Xvfb
or Xephyr; otherwise it logs "uitest: not closing applications left open".
"uitest: terminating" / "leaving ... alone" show what it did.

## A second copy exits silently

Launching an app while the same user already runs one (any display) exits 0
right after startup (last log often `Eau: Captured Menu snapshot`): the name is
registered in `/tmp/GNUstepSecure$UID/NSMessagePort/names/` and
`NSUseRunningCopy` is YES. Launch with `-NSUseRunningCopy NO` (registers as
`<App>Copy1`). Diagnose with `--GNU-Debug=NSMessagePortNameServer`, or break
on `exit` and find `registerAsServiceProvider`. Never kill the other copy to
get around it.
