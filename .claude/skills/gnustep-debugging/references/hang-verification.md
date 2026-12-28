# Reproducing and proving hang fixes

## Isolated session

Start the isolated desktop with `Library/Scripts/uitest-session.sh --headless` from gershwin-developer (user `uitest`, display `:99`; other slots via `UITEST_ISOLATED_USER`/`UITEST_ISOLATED_DISPLAY`). See gershwin-ui-testing. Core dumps land in the process's cwd if `core_pattern` is plain `core`. A helper to run anything as the test user with the harness environment:

```sh
sudo -u uitest sh -c '
  ulimit -c unlimited; cd /home/<test-user>
  . /System/Library/Makefiles/GNUstep.sh
  exec env DISPLAY=:99 HOME=/home/<test-user> GNUSTEP_USER_ROOT=/home/<test-user>/.GNUstep \
    FONTCONFIG_PATH=/System/Library/Preferences \
    FONTCONFIG_FILE=/System/Library/Preferences/fonts.conf \
    PATH=/System/Library/Tools:/usr/local/bin:/usr/bin:/bin "$@"' _ \
  run_uitest /path/to/Tests/foo.uitest
```

The test user cannot read private directories: copy fixtures and gdb scripts somewhere world readable, `chown` them, and `cd /` before `sudo -u` (drive_ui throws on an unreadable cwd). Clean up: processes of the test user (`sudo pkill -9 -u <test-user>`), copied libs, `/tmp/GNUstepSecure<uid>`, your Xvfb.

## A/B a libs-base fix without installing

1. `cp -a` the libs-base tree (with obj/) to a scratch dir; save the unpatched `Source/obj/libgnustep-base.so*` as control.
2. Edit, `make -j2` in `Source/` (only changed files recompile).
3. Stage both libs where the test user can read them.
4. Run the script N times per variant with `env LD_LIBRARY_PATH=<dir> run_uitest ...`; after each run count leftover instances and kill them. run_uitest launches apps through NSTask, so they inherit the variable; apps launched by Menu or Workspace do only if those were started with it. Set it after sourcing GNUstep.sh and confirm with `/proc/<pid>/maps`.
5. Full suite: start Menu, WindowManager and Workspace with the same path and run `/System/Library/Tools/uitest_tests` with `UITEST_SEARCH_DIRS`. Also run a control on the stock lib: crashes in both are environment problems.

Then add the change as `Library/Patches/<repo>/*.patch` (patch.sh applies `*.patch` with `-p1` from the repo root) and dry-run it against the pinned commit from checkout.sh: `git show <pin>:<file> > pin/<file>; cd pin && patch -p1 -N -t --dry-run -i x.patch`.

Theme A/B without installing: `defaults write NSGlobalDomain GSTheme <abs path>/Eau.theme` as the test user, restart Workspace, confirm in `/proc/<pid>/maps`, then `defaults delete NSGlobalDomain GSTheme` (the system-wide GlobalDefaults already provide Eau).

Trigger Workspace's error alert without clicking: a script app (`FailTest.app/FailTest` writing to stderr and exiting nonzero, plus `Resources/Info-gnustep.plist` with `NSExecutable`) and a tiny client calling `-[NSWorkspace launchApplication:]`, which is forwarded over DO to the running Workspace.

## Global menu clicks that do nothing

- Menu logs "dropping '<item>' ... no connection to menu client org.gnustep.Gershwin.MenuClient.<pid>": the client pid is gone. A pid of a previous app instance means Menu still held that menu under an X window id the relaunched app reuses (Xvfb hands the next client the same id base).
- The app logs "Eau: dropping menu action ..." to stderr, but run_uitest sends launched apps' stderr to /dev/null: start the app yourself with stderr to a file.
- A temporary NSLog of the importer's `clientNamesByWindow` and the widget's current window id/pid at the drop point shows the whole picture (`call NSLog` from gdb on Menu did not work).

## Local machine differs from CI

- Tools or bundles in /Local shadow /System (gdnc, gpbs, back bundle); duplicate bundles print "Loading two versions of ...". Check with `grep back- /proc/<pid>/maps`. A /Local back bundle may be the only one providing an API the installed libs-gui needs (e.g. `workAreaForScreen:`; moving it aside then makes every relaunched app throw at launch), so do not delete or move it blindly; report it.
- `_NET_WM_PID` is set on every window only with `net-wm-pid.patch`; without it only the app leader window has it (others point to it through the WM_HINTS group leader), so pid-based Menu logic behaves differently.
- Compare with CI logs before trusting a local-only failure (see gershwin-ci for log access).

## Reading CI (gershwin-developer build workflow)

- Jobs build the `dev` branches of the Gershwin repos on a dev push or PR into dev (checkout.sh "Detected a dev run"), so push and "Dev" runs of one commit test the same code.
- `<script> failed (exit N)` with an empty step log: N is the signal that killed run_uitest (11 = SIGSEGV in run_uitest itself), not a test result. Scripts near 110-120 s hit the wall-clock deadline (`UITEST_TEST_TIMEOUT`).
- `health watchdog: Workspace exited` then "not running" on every later test is one desktop death cascading.
- Cores: hosted runners pipe cores to apport, invisible to a container. Need `--privileged --ulimit core=-1` plus a file core_pattern; run-uitests.sh does that with `UITEST_COLLECT_CORES=1` and prints `=== UITEST CRASH` backtraces (also in the junit artifact) and `=== UITEST LOG` tails. The harness's captureStack needs gdb, which CI only has with that setting.
- No core but the app log ends with "X connection broken (explicit kill or server shutdown)": it exited through Xlib's I/O error path, not a crash. If Menu keeps logging afterwards, the X server is fine.
- Force quit (xcb_kill_client + SIGKILL) happens only after the WindowManager's alert, which needs a real close-button click or Shift+Alt+W; uitest `close window` closes in-process, so tests never reach it.

Crashes print nothing to the app log: `sudo dmesg -T | grep -E 'traps|segfault'`; enable cores with `ulimit` before starting the app.
