# Parallel agents, and test/install/commit

## Parallel subagents on one worktree

- At most 3 agents that build or run apps at once on a 16 GB machine (more can
  freeze it); research and doc agents do not count. Check `free -m` and
  `df -h /`; keep several GB of disk free.
- Write headers (the contract) first; give each agent disjoint files; one owner
  for `GNUmakefile` edits.
- Tell every agent: `gmake -j3` at most; one test app and one Xvfb, killed right
  after the check; no full `Tests/engine-smoke` run (own checks only); unset
  `DBUS_SESSION_BUS_ADDRESS` for test apps; never the user's display; no
  `pkill -f` with a pattern in its own command line; no `rm`, `git clean` or
  overwriting; keep the build green; the audience and UI rules from SKILL.md.
- New code goes into new files; shared files (CPModel, CPArrangeView,
  CPDocument*, ComposerAppDelegate) get only small re-read-then-edit changes.
  Never revert other people's uncommitted edits.
- Briefs are self-contained (task, files, done criteria, rules): a session restart
  kills agents, and a resumed one may have lost its brief. Then start a fresh one.
- Install only from a green tree. With peers still editing, wait or build a clean
  copy: `git worktree add --detach <scratch>/cleaninst HEAD` (then
  `git submodule update --init` there), copy only your files in, build and install
  from it. Half-finished peer work once crashed the app at startup.
- With other people's changes in the index, `git commit -- <paths>`.

## Check, install, commit

Run test copies of the app from a copy of the .app outside the build tree.

1. `gmake -j3 VST3_SDK=<sdk> 2>&1 | grep -E "warning:|error:|\*\*\*"` prints
   nothing.
2. `sh Tests/check-icons.sh` prints `icons OK` (every icon the code asks for
   exists at the requested size).
3. `sh Tests/run-unit-tests.sh` reports 0 failed.
4. Launch smoke test on a private Xvfb (see testing.md): still alive after 12 s,
   no `exception|assert|missing icon|critical` in the log; kill by exact pid.
5. `pgrep -af /System/Applications/Composer.app`: a running copy means the user
   must quit and reopen; never overwrite a loaded app silently.
6. Install to SYSTEM, verify no `/Local/Applications/Composer*`, restore
   ownership of the build tree.
7. Commit when asked (title says what was achieved, no attribution lines); push
   only when told.

## Code pitfalls

- GNUstep `MAX()`/`MIN()` evaluate arguments twice (`MAX([obj take], x)` loses
  values).
- Scroll views copy drawn pixels when scrolling: overlays need
  `copiesOnScroll = NO`.
- Controls that redraw themselves paint above an overlay drawn in `drawRect:`:
  repaint the overlay after them or host it in a real view above the rows.
- Rebuilding a menu eagerly per track row made GNUstep use gigabytes: build menus
  once per font change.
- `ICONS_18` in `GNUmakefile` must include every icon used at 18 px (a missing one
  can crash at startup).
