# Flip side: a terminal on the back of a window

"Flip Window" in the titlebar menu turns a window over. With
`URSWindowFlipSideTerminal` (default YES) the back is a terminal in the source
directory of the window's application, which runs a coding agent if one is on
PATH. It outlives the app and goes back onto the restarted app's window. User
behavior is described under "Settings" in `WindowManager/README.md`; the
contract with gershwin-terminal is in `AGENTS.md` and `ARCHITECTURE.md`.
`defaults write WindowManager URSWindowFlipSideTerminal NO` gives the plain gray
back. The flip rendering itself is in the gershwin-compositor skill.

## Pieces

- `URSSourceDirectory`: application name (the WM_CLASS class, for a GNUstep app
  its gnustep-make `APP_NAME`) to the directory under `/Developer/Library/Sources`
  whose `GNUmakefile` or `GNUmakefile.in` declares `APP_NAME` (`=`, `:=`, `+=`,
  several names, continuations; monorepo subdirectories up to 5 levels; `.git`,
  `obj`, bundle directories, hidden directories and symlinks skipped). Returns
  nil when not found, and nil plus a log line when declared in more than one
  directory (several checkouts of one project make its windows unflippable). One
  walk builds an index; a miss rescans at most every 5 s. No Info.plist is
  involved. Third-party apps without `APP_NAME` in the tree stay grayed
  (`validateMenuItem:`; not grayed while the back is shown or the helper runs, so
  one can flip back).
- `URSFlipSideController` (an `URSAttachmentController`, role `flipside`):
  launches `Terminal.app/Terminal -NSUseRunningCopy NO -FlipSideDirectory <dir>
  -FlipSideParent <client xid>`, holds the helper's map request until it has set
  `WM_WINDOW_ROLE` and `WM_TRANSIENT_FOR`, attaches it over the parent's client
  rect (mapped, never painted as an ordinary window) and starts the turn on the
  terminal's first damage.
- Pure, tested classes: `URSFlipSidePlan` (what "Flip Window" does),
  `URSFlipSideGeometry` (back-face rects and matrices), `URSFlipSideOrphans`,
  `URSCloseRequestPlan` (`test-flipside`).
- Compositor back face (`paintProjectedWindow:`): gray panel cut to the frame,
  then the frame's titlebar strip, then the terminal's picture through
  `T(-offset) * toFace`; damage on the terminal repaints the resting frame. The
  titlebar stays usable because the real frame still sits underneath.
- Orphans: when the parent goes, the terminal is force-decorated at the same
  place; a new NORMAL window of the same app and source directory takes the
  oldest orphan back. A pending turn (helper started, not yet turned) whose app
  window goes ends the helper (`orphansFlipSideWithTurnPending:`).

## Closing

- The terminal window is `NSBorderlessWindowMask | NSClosableWindowMask`:
  libs-back lists `WM_DELETE_WINDOW` only for closable windows and REWRITES
  `WM_PROTOCOLS` on every order-in, so patching the property from the client is
  lost when the window is raised again. With the WM decorating, libs-gui draws no
  chrome; libs-back assumes frame offsets for this style, so NSWindow frame !=
  X rect while content = X rect.
- libs-back turns the ClientMessage into `-performClose:`;
  `TerminalFlipSideWindow` overrides it (no beep while the sheet comes up,
  ignored while a sheet is up). In flip-side mode `windowShouldClose:` asks
  `FlipSideHasForegroundJob(tcgetpgrp, shell pid)` (-1 or 0 = unknown) and shows
  a Cancel/Close sheet; close the window only after the sheet is gone.
- `-[XCBWindow close]` uses `URSCloseRequestPlan`: sheet shown, wait; request
  pending, force quit; `WM_DELETE_WINDOW` advertised, ask (preferred over a
  `closeHandler`); else the handler (old Terminals get SIGTERM). The 5 s
  force-quit watch runs from the close request (the WM does not ping), is skipped
  when the client shows a sheet or is not focused, and ends when a sheet attaches.
  `-close` returns NO when the frame must not be marked needDestroy.
- With the back in view, a close request for the app client goes to the terminal
  (`XCBConnection.closeRequestRouter`); the app stays and the window turns to the
  front when the terminal goes.
- A sheet of the terminal names the unframed flip side as parent, so the
  attachment controller's host resolves it to the app client
  (`clientShowingWindow:`, only while the back rests): it hangs from the app's
  titlebar, stacked directly above the flip side. FocusIn on the flip side goes
  to such a sheet first, so Return answers it.
- `pkill -f <AppName>` also kills the helper (its command line contains the
  directory): kill apps by pid.

## Traps

- A SIGTERMed flip-side Terminal quits at once (no "running commands" panel).
  The WM logs "takes no WM_DELETE_WINDOW" when it had to SIGTERM an orphan.
- Never ask NSWorkspace for launched applications from inside the WM: a
  distributed-object call during menu tracking crashes it in NSPortCoder. Use
  WM_CLASS.
- A second Terminal hands over to the running one and exits 0 without
  `-NSUseRunningCopy NO`; the helper then never shows a window.
- Terminal's `initialInput:` is the child's stdin as a pipe: the shell reads the
  command, hits EOF and exits. Type the command into the pty with
  `ts_sendCString:length:`, which also keeps the shell alive after the command.
- Terminal's X properties can only be set after order-front, so the WM must hold
  the early map request.

## Testing in a slot

- Set the agent list first, or a flip may start a real coding agent that eats
  typed input: `defaults write Terminal FlipSideCommands "()"` (shell only), or
  `"(nothere, fakeagent)"` with a test script on PATH to check order and skipping.
  Remove the script afterwards.
- Terminal must be installed (the WM launches the SYSTEM one); the app under test
  only needs `APP_NAME` in the source tree. Run the build-tree WM under gdb for
  backtraces: `gdb -batch -ex 'handle SIGPIPE nostop noprint pass' -ex run -ex
  'bt 25' --args .../WindowManager.app/WindowManager`.
- The titlebar menu opens on press-and-HOLD of button 3: `xdotool mousedown 3`,
  wait 0.8 s, move to the item (screenshot while holding), `mouseup 3`. A quick
  right-click shows nothing.
- Check: `pwd; tty` in the back (app directory, separate pty); flip back and
  again (same shell and history); `kill -9` the app (orphan at the same rect);
  restart it (shell returns to its back); close the orphan (helper exits); `exit`
  in the back (turns to front); WM restart with an orphan (framed again); two
  flipped windows and one restarted (one orphan returns); minimize then kill
  (orphan mapped); an app without `APP_NAME` (item grayed).
- `pgrep -af FlipSideParent` counts helpers; `xwininfo -root -tree` shows orphans
  as top-level frames and attached flip sides as children of the app's frame.
  Recording the compositor: see gershwin-compositor.
