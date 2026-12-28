# The gnustep-tests runner

Some repos (e.g. gershwin-windowmanager `test-*` directories) use `gnustep-tests <dir>` instead of a hand-written makefile. Suites that were only run by hand have been invisible to it, so wire like this:

- Every `.m` in the directory becomes its own tool; the runner writes `GNUmakefile` (marker `# __GENERATED__ makefile`). Commit the generated `GNUmakefile`, `GNUmakefile.preamble`, an empty `TestInfo`, and the `.m` files; not `obj/`.
- **The empty `TestInfo` is mandatory**, else "No tests found" with a green exit. (A repo may deliberately run tools directly; say so then.)
- **gnustep-tests regenerates `GNUmakefile` on every run.** Extra sources, include dirs and libs written there vanish and the next run fails to link. Put them in the preamble:
```makefile
GNUSTEP_INSTALLATION_DOMAIN = SYSTEM
ADDITIONAL_INCLUDE_DIRS += -I../..
t_Selection_OBJC_FILES += ../../Defaults.m ../../TerminalParser_Linux.m
t_Selection_TOOL_LIBS += -lgnustep-gui -lutil -lX11
```
For a shared source list: `$(foreach t,$(TEST_TOOL_NAME),$(eval $(t)_OBJC_FILES += $(SOURCES)))`. Tell-tale of settings left in the committed makefile: many tools failing at once with "'X.h' file not found".
- A pure unit goes in with `#include "../Dir/Unit.m"` plus `-I` in the preamble. A class with private state is included the same way, with a private Xvfb if it needs NSApplication.
- **Prove the suite with `gnustep-tests <dir>` itself** from the directory the repo's runner uses and paste the Passed/Failed lines: running the binary proves the test, not the wiring.
- Results go to `tests.log`/`tests.sum` in the current directory (gitignored); the previous run is renamed to `oldtests.log`/`oldtests.sum`, which are not ignored (delete them). Read your own results right after your run.
- A suite needing a live `DISPLAY` may rewrite its `GNUmakefile` on run; `git checkout` it afterwards. Objects of `../../` sources land outside `obj/`; do not commit them.
- Two runs in one `Tests/` directory rebuild `obj/` under each other: serialize them and check nobody else is running the suite.
- Run suites in the foreground with an explicit timeout; do not wait for a notification that may never come. Make the runner kill hung tools (`timeout -k 10 120 ./obj/$t`, see gnustep-debugging).
- Compiling a reproducer by hand needs `-I/System/Library/Makefiles/TestFramework` or `'Testing.h' file not found`.

Whole suite check after each step:
```bash
for t in ./obj/t_*; do "$t" 2>&1; done | grep -cE "Failed test"   # must be 0
for t in t_Foo t_Bar; do r=$(./obj/$t 2>&1); echo "$t: $(grep -c 'Passed test' <<<"$r")/$(grep -c 'Failed test' <<<"$r")"; done
```
