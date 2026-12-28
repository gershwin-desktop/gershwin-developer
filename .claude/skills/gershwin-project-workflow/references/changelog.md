# Gershwin changelog wiki pages

Pages live in the wiki of gershwin-desktop/gershwin-desktop. First check whether
a page for the timespan exists. If it does, update it incrementally: only add or
selectively update bullets, never rewrite it, never remove content or images.

## Naming and header

- Page `Changelog YYYY-MM`. The month is the month of the meeting the page leads
  up to (e.g. 2026-07 covers June work).
- Title `# Changelog YYYY-MM`; subtitle
  `Covering the month leading up to the GNUstep Official Meeting on YYYY-MM-DD`
  (meetings are on the 2nd Saturday of each month).
- File names use the Unicode hyphen U+2010 between words and date parts where
  the existing files do, e.g. `$'Changelog-2026\u201009.md'` in the shell (check
  the exact name with `ls` in the wiki clone).

## Structure

- Group by user-facing feature area, not by repository. `##` per area, `###`
  only for very distinct sub-areas. End with `## Under the Hood` (build system,
  CI, ports).
- The Dock is part of Workspace: Dock items go in the Workspace section.
- Bullets start with `*`; `**bold**` for feature or subsystem names. Plain
  hyphens only; "and" instead of "&".

## Tone

- Write what users see, do and benefit from; most impactful change first.
- No function or class names, macro clashes, build flags, API calls, file
  formats, commit counts, hashes, author names, or CI details that do not affect
  users.

| Too technical | Write instead |
|---|---|
| "Fix swap16/32/64 macro clash with <sys/endian.h>" | omit (no user impact) |
| "Replace ObjC calls with C runtime equivalents" | "Fixed a rare crash on startup" |
| "Implement overflowing menu scrolling with a scroll manager" | "Long menus now scroll when they don't fit the screen" |
| "Morph the alert panel class via object_setClass" | "Alert dialogs look better and follow the theme" |

## Granularity and order

- Cluster commits into roughly 3 to 12 bullets per section, each naming a feature
  and its benefit; related fixes may share a bullet. Do not compress a section
  into one or two vague lines.
- Bullets of one topic (Dock, Trash, menu extras, sheets) sit together: headline
  feature first, then fixes. Crash and leak roundups go last.
- When asked to overhaul a page, merge old and new items of one topic into one
  bullet. A full overhaul is fine only if the user asks and the page has no
  images.
- Tag "(dev branch)" only if all of a bullet's content is dev-only; check with
  `git -C <repo> log main --since=<cutoff>` against `dev`.

## Collecting changes and publishing

1. `git clone https://github.com/gershwin-desktop/gershwin-desktop.wiki.git`
   (or pull). Read the most recent page for consistent style; raw markdown is
   also at
   `https://raw.githubusercontent.com/wiki/gershwin-desktop/gershwin-desktop/Changelog-YYYY%E2%80%90MM.md`.
2. Cutoff: the last commit touching this month's page, whoever made it:
   `git log --format="%h %cI %s" -1 -- <file>`. For a new page, the previous
   meeting date.
3. Collect commits since the cutoff across all repos and branches, including
   `dev`:
   `for r in Library/Sources/gershwin-* Library/Sources/libs-*; do git -C "$r" log --all --oneline --since="<cutoff>"; done`
   plus the same in gershwin-developer itself. Without local checkouts use
   `https://api.github.com/orgs/gershwin-desktop/repos?per_page=100` and
   `.../repos/gershwin-desktop/<repo>/commits?since=<date>T00:00:00Z&per_page=50`.
4. Group by user-facing feature, rewrite from the user's view. Skip commits a
   bullet already covers. Reword an existing bullet only if a change made it
   inaccurate.
5. If nothing changed since the last edit, say so and stop.
6. Commit naming the reference commit (`Changelog 2026-09: add git activity
   after <hash>`) and push, after the user's OK.
