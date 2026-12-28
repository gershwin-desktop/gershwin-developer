# Claude Code cloud sessions

For work that must run without the local computer (claude.ai/code, driven from a
phone or the desktop app).

## Cloud VM facts (verify against current docs)

- Ubuntu 24.04 x86_64, root, about 4 vCPU / 16 GB RAM / 30 GB disk. Build with
  -j4 at most.
- An idle VM pauses (files kept), is later reclaimed, and a resumed session gets
  a fresh VM (conversation kept, filesystem lost). Unpushed work can be lost: ask
  for "push" early and after each batch of commits.
- Environment cache: if the environment setup script finishes in about 5 minutes,
  the filesystem is snapshotted and reused for about 2 days (rebuilt when the
  script or allowed hosts change). Longer scripts are not cached.
- The base image cannot be replaced; Docker is available. Network levels: None,
  Limited (allowlist), Full.
- Cloud sessions receive messages but usually cannot reply; a short note without
  content arrives when a turn ends or stops for a question.
- `git push` works from the session's own repository clone (GitHub proxy). Other
  clones are unverified and may need a token.

## Why a chroot from the dev ISO

Gershwin binaries are built for Debian and do not run reliably on Ubuntu.
`Library/Scripts/cloud-setup.sh` downloads the newest ISO of the `debian-dev`
release of gershwin-desktop/gershwin-desktop, unpacks its
`/live/filesystem.squashfs` (a built /System and /Developer) to `/gershwin`,
installs a `gershwin` command (mounts, CA certificates, proxy variables,
GNUstep.sh; `GERSHWIN_CWD` sets the directory) and switches the sources to `dev`.
Usage: `Library/Documentation/CloudBuild.md`. Binaries may be weeks old: rebuild
what you need. The script must never write to Claude's own configuration
directory: a script changing Claude's instructions gets flagged.

As environment setup script:

```bash
curl -fsSL https://raw.githubusercontent.com/gershwin-desktop/gershwin-developer/dev/Library/Scripts/cloud-setup.sh | bash
```

Without a configured environment, the session runs the same command itself (once
per VM). Network: Full, or Limited plus release-assets.githubusercontent.com,
raw.githubusercontent.com, api.github.com, deb.debian.org, security.debian.org.

## Starting a session from the desktop app

1. Load the `start_session` and `list_start_targets` tools with ToolSearch.
2. `start_session` with `initiation: "user_asked"`, `target: "cloud"`,
   `repository: "gershwin-desktop/<repo>"` (the repo the work commits to, so push
   works), `context: "fresh"`, a `background` and a full `prompt`. Creation can
   take up to about 10 minutes.
3. One session per repository; sessions on different repos may run in parallel.

## What the brief must contain

Local skills and memory are not in the cloud; everything goes into the brief.

- Chroot setup steps, or "environment already set up".
- Bind-mount the session's clone over
  `/gershwin/Developer/Library/Sources/<repo>` so edits, builds and pushes use one
  tree; run git on the VM side, builds via `gershwin ...`.
- The clone starts on the default branch (main): fetch and check out `dev`.
- Branch and permission rules: work on dev, never main, no PRs unless asked, push
  only after an explicit "push". Permission to push a named branch must be given
  in the brief: relayed later by message it counts as second hand and the session
  keeps holding.
- Install rebuilt pieces into the chroot's /System, never LOCAL.
- Screenshots: in the chroot install xvfb, xdotool, imagemagick; run Xvfb,
  WindowManager, Menu and the app (see `/System/Library/Scripts/Gershwin.sh`);
  `import -window root`; send with SendUserFile (status proactive), short captions, before/after for visible
  changes.
- Project rules: build with -j4 at most; plain ASCII hyphens; US English; "WLAN";
  reverse DNS `io.github.gershwin-desktop.*`; braces around every body; comments
  say why; no fallback paths, fail hard; commit message style (title states what
  was achieved, one paragraph per topic).
- Working style: independent; short messages if the reader is on a phone,
  findings first, one question with a recommendation when blocked, keep working.
- GitHub releases needed from other repositories (see below).

## Follow-up instructions

`ListAgents`, then `SendMessage` to the exact session name. "success" does not
mean it was read: check the session's events
(`mcp__claude-code-remote__list_events`, continue with `after_id`) for a
`<cross-session-message>` (the session id is in the start note or the
SendMessage result; the session is also readable at claude.ai/code). A message sent while the sender skips permission
prompts may be held and dropped. For urgent items give the user one line to paste
into the cloud session.

## Pitfalls

- GitHub access is bound to the attached repositories even with unrestricted
  network. Public repos can be cloned, but API and release downloads of others
  return 403. `cloud-setup.sh` fails this way on the ISO: the session calls
  `add_repo` with access "push" for gershwin-desktop/gershwin-desktop and reruns
  it (needs push rights, so not possible for third-party repos).
- Third-party release files: only with the user's OK, mirror them unmodified as a
  prerelease (`--prerelease --latest=false`) on an attached repository after
  verifying checksums, check first that no workflow is triggered by tags, do it
  before starting the session, download with `gh api`, delete after the test.
- `script > log; tail log` in a background command hides the failure (exit status
  comes from tail): use `set -o pipefail` or run the script alone.
- A stop hook may report "unpushed commits" after the branch was moved forward to
  dev; those are already on origin/dev.
- The chroot may lack python3-gi, gir1.2-gtk-3.0 and gir1.2-gtk-4.0, needed by
  `make check` in Menu/ToolkitModules.
- Release assets are replaced in place, so `publishedAt` is old: sort assets by
  `updated_at`.
