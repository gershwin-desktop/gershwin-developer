---
name: composer
description: Use when working on Composer, the GNUstep DAW with VST3 instruments, chord track, harmony panel and step sequencer - architecture, build and install, UI rules, control surfaces, GUI and network MIDI testing, crash and hang hunting, parallel agents, and the check sequence before install and commit.
---

# Composer

Own repository, checked out at `Library/Sources/Composer`. Read its `AGENTS.md`,
`AUDIENCE.md` and `STYLE.md` first; `SPEC.md`, `ROADMAP.md`, `UNDO.md` before
larger changes.

## Core rules

- Build: `gmake VST3_SDK=<path to vst3sdk>` (the build stops without the SDK;
  libsndfile required). Zero warnings; Linux, FreeBSD and OpenBSD must keep
  working.
- Install to SYSTEM only:
  `sudo gmake install GNUSTEP_INSTALLATION_DOMAIN=SYSTEM VST3_SDK=...`, then
  `sudo chown -R $(id -u):$(id -g) .` (install leaves root-owned build products).
  Installing overwrites the app in place and a running copy can crash later: tell
  the user to reopen it.
- New sources must be listed in `GNUmakefile`; engine sources in
  `Engine/engine.mk` (shared with `Tests/engine-smoke`).
- Never test on the user's display, never open the real sound card in tests,
  never send to real MIDI devices without permission.
- Commit only when asked; check `AGENTS.md` for the branch rule.

## Audience and UI rules (put them into every UI subagent brief)

- Users are interested in music but may not know the theory and want to learn it;
  experts use it too. Teach, do not hide: the proper term is the label, the plain
  explanation sits next to it or in the tooltip (Home (tonic), Leaving
  (subdominant), Tension (dominant)). Never a stand-in name ("Echo" for Delay,
  "Room" for Reverb); migrate old saved names on load.
- Every feature: one-line "what and why" in dialogs, hover tooltips, audition or
  preview before commit, visuals over numbers, safe defaults, undo. The Harmony
  panel is the reference for tone and style.
- The theme draws all controls (NSButton with CPIcons image, NSPopUpButton,
  NSSlider): no pinstripes, textures or custom buttons/dropdowns. Custom drawing
  only for content views (timeline, piano roll, lanes, circle of fifths,
  readouts), the LCD display, round transport and record buttons.
- A button shows an icon OR text, never both; an icon only when obvious (play,
  stop, record, rewind). Tooltips on all. Menu items are text only.
- No red text: errors in normal text color, bold, clear wording; red only for
  indicators (record, arm, meter clip).

| Task | Reference |
|------|-----------|
| Layers, contracts, engine pitfalls | [references/architecture.md](references/architecture.md) |
| Arturia KeyLab/MiniLab, command layer, labsupport submodule | [references/control-surface.md](references/control-surface.md) |
| Unit and GUI tests, private Xvfb, network MIDI rig | [references/testing.md](references/testing.md) |
| Crash, hang, "exited with status 11" | [references/crash-hunting.md](references/crash-hunting.md) |
| Parallel subagents; test, install, commit sequence | [references/release.md](references/release.md) |
