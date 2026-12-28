---
name: gnustep-testing
description: Use when adding or fixing tests in a GNUstep/Gershwin project, writing code test-first (red/green), wiring ObjectTesting tools into GNUmakefiles or gnustep-tests, when tests are not found, hang, fail only in CI or on a localized desktop, or when auditing a codebase for bugs and performance problems.
---

# Testing GNUstep and Gershwin code

Tests use the ObjectTesting framework (`Testing.h`, `PASS*` macros in `/System/Library/Makefiles/TestFramework/`), built as test tools.

## The red/green loop

1. **RED:** write the test, build, run, confirm it fails for the intended reason (missing method, wrong behavior, not a typo). `./obj/t_Foo 2>&1 | grep -iE "Failed|Uncaught"`. A compile error for a not-yet-existing method counts, but say so (with the compiler line); it shows wiring, not that the logic is checked.
2. **GREEN:** minimum implementation; new tests pass, old ones still do.
3. **Refactor,** rerun the whole suite.
4. **Finish:** `make clean && make`, zero new compiler warnings, install to the SYSTEM domain (never LOCAL; check with `ldd` that no /Local copy shadows it), ask the user to restart the app before manual verification.

## Core rules

- A test is done only after it has been SEEN to fail for the reason it names. Revert the fix (or break the method body), rebuild, run, restore.
- A test that stays green with the fix reverted must not ship: drop it and explain in the commit body why none discriminates (e.g. an `NSTimer` retaining its target makes `-dealloc` with an armed timer unreachable headless).
- Never write a mirror test (copy of the production computation). Extract the decision into a Foundation-only function or small .h/.m pair (add it to `GNUmakefile.in` where the project has one), compile that into the test; if nothing can be extracted, commit without a test and say so.
- Turn each rule of a behavioral spec into assertions named after the rule.
- Never write under the real `~/Library`; prove path redirection before the first write.
- Check which `DISPLAY` a verification run really uses; never attach a test to a live desktop.
- A headless test of a decision does not prove the effect reached the user: add one test reading the rendered state at the end of the chain (see gershwin-ui-testing).

## Task -> reference

| Task | Reference |
|---|---|
| Directory layout, GNUmakefile, preamble, ARC flags, linking the code under test | [references/build-wiring.md](references/build-wiring.md) |
| gnustep-tests runner, "No tests found", regenerated GNUmakefile | [references/runner.md](references/runner.md) |
| Macros, skeleton, fixtures that prove something | [references/writing-tests.md](references/writing-tests.md) |
| Display, language, ARC, compile and link pitfalls | [references/pitfalls.md](references/pitfalls.md) |
| Use-after-free, over-read, crash, race, kernel events | [references/hard-red.md](references/hard-red.md) |
| Real theme, real events, modal panels, menu tracking | [references/real-theme-and-events.md](references/real-theme-and-events.md) |
| Auditing a codebase for bugs and performance | [references/code-audit.md](references/code-audit.md) |

A hung test tool: gnustep-debugging.
