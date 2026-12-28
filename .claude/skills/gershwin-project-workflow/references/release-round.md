# Release round

Scope: all repos of https://github.com/gershwin-desktop/. Default branch is
`main`, except `master` for gershwin-windowmanager.

## Preparation (read-only; report, then WAIT for go-ahead)

1. List every repo:
   `gh api 'search/repositories?q=org:gershwin-desktop&per_page=100' --paginate`;
   for each, branches and default branch.
2. Every repo with `dev`: `gh api repos/O/R/compare/main...dev`
   (`ahead_by`/`behind_by`). main fast-forwards to dev only if `behind_by == 0`;
   otherwise test-merge locally and report conflicts.
3. Every repo with `dev-polish`: ahead/behind vs dev; test-merge into dev
   locally.
4. CI on every dev head: `gh api repos/O/R/commits/<sha>/check-runs`. Fix a red
   or flaky check at its cause before any merging. Never skip, disable or mask a
   test. If the fix is already on dev-polish, cherry-pick it onto dev, push,
   wait for green.
5. Make sure you have push access to every repo involved.
6. Show a table: repo | dev ahead/behind | FF or merge | dev-polish ahead/behind
   | CI state. Ask for the go-ahead. Change nothing before it.

## Steps

1. **dev into main/master.** Fast-forward in every affected repo; dev stays and
   is the new dev. Right before each push recheck that dev has not moved and it
   is still a fast-forward. gershwin-desktop LAST, so its builds start after all
   others are merged.
2. **rc builds.** In gershwin-desktop, first check whether the main push already
   started `rc-*` runs (`gh run list -R gershwin-desktop/gershwin-desktop
   --branch main`); do not start duplicates. Otherwise dispatch `rc-all` on main
   once (it fans out to every `rc-<flavor>` workflow). Proceed only when all are
   green.
3. **dev-polish into dev** in every repo that has it (fast-forward where
   possible, else a real merge). Build and test merges locally before pushing.
   Stop and report any conflict.
4. **CI after the merge:** watch every changed dev branch until green.
5. **dev builds:** read the `dev-all` workflow file to see which ref it expects,
   dispatch it, watch every `dev-*` run.

## Throughout

- Fix failures at their cause. One commit per fix.
- Never push without the go-ahead for that round.
- Report briefly after each step.
- Reading CI logs and platform specifics: gershwin-ci skill.
