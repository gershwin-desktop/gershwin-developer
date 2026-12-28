# Preference pane settings that survive a restart

App-level defaults rules are in gnustep-app-development.

## Why settings get lost

A pane applies a change live (xinput, setxkbmap, `xset dpms`, sysfs, governor, gamma table) and saves it to defaults. X server and kernel state are gone at the next login unless something re-applies them (LoginWindow itself only loads `/etc/default/keyboard`). A generated script that nothing runs is not persistence.

Survey what panes store:

```sh
for p in <components>/*/; do echo "== $p"; grep -hoE \
  '(setObject|setBool|setInteger|setFloat|setDouble):[^]]*forKey:[^]]*' $p/*.m; done
```

## What is re-applied

The truth is `SettingsApply/SASettingsRegistry.m` (its comment lists what is deliberately left out):

- Re-applied: keyboard layout/variant/options and ISO key swap (domain of KeyboardPreferences); pointer speed, curve, natural scrolling, left-handed, scroll speed per device class, tap and click mapping, disable-while-typing; Energy governor, brightness, screenBlank, hddSleep, wakeNetwork, chargeLimit; color profiles (`ColorActiveProfiles`, in the SystemPreferences domain, not a Color domain).
- Not re-applied: preventSleep (an inhibitor needs a live holder process), powerFail (arms a one-shot RTC alarm a day ahead and would wake the machine daily), Display (xorg.conf and NSGlobalDomain), GlobalShortcuts and Menu (read at start), Sound (~/.asoundrc and the OS mixer state), Network, Bluetooth, Sharing, Printers, BootEnvironments, StartupDisk (system configuration).

Imprecision to remember: a pane that saves its whole domain on any change makes untouched values get re-applied too.

## Backend libraries

Keep apply code out of view controllers so the pane, the login tool and menu items share one path:

- Source stays in the pane's directory (`Mouse/MouseBackend.m`); the controller only delegates. Extract behavior-preserving, one commit per pane.
- `Libraries/<Backend>/GNUmakefile` packages it:

```make
LIBRARY_NAME = libCPUGovernorBackend
libCPUGovernorBackend_OBJC_FILES = ../../Energy/CPUGovernorBackend.m
libCPUGovernorBackend_HEADER_FILES_DIR = ../../Energy
libCPUGovernorBackend_HEADER_FILES = CPUGovernorBackend.h
libCPUGovernorBackend_HEADER_FILES_INSTALL_DIR = CPUGovernorBackend
libCPUGovernorBackend_OBJCFLAGS += -fobjc-arc -fobjc-arc-exceptions
```

- Consumers link `-l<Backend>` with `-I/System/Library/Headers/<Backend>`.
- A new consumer must be added to `LIBRARY_CONSUMERS` in the top-level gershwin-components GNUmakefile: consumers are built only during install, after the libraries are in /System, so a missing entry makes a fresh build fail to link. Libraries first, then consumers. Expect rebase conflicts on that line when several branches add one.
- State ARC explicitly in the library (consumers differ). Before assuming a file is ARC: `grep -nE 'release\]|retain\]|autorelease\]|dealloc' File.m` and check `-fobjc-arc` in the makefile.
- Uninstalled test builds load the libraries from their `obj/` dirs via `LD_LIBRARY_PATH`; check `nm -D <binary> | grep ' U .*Backend'`.

## gershwin-apply-settings

`/System/Library/Tools/gershwin-apply-settings [--dry-run]`: `SASettingsRegistry` (which keys make a setting, which backend method), `SASettingsApplier`, `SASetting`.

Rules:

- Absent key: skipped, never defaulted; the tool imposes nothing the user never chose.
- Wrong type: refused, not coerced.
- A multi-key setting applies only when all required keys are present; a missing optional one (keyboard variant) is left out.
- Order is tested: keyboard layout before key swap; speed before curve.
- Idempotent: runs two and three print the same.
- One failure never aborts the rest: catch per setting; a missing optional tool (hdparm, ethtool) is empty output, not an NSTask exception.
- Dispatch with NSInvocation, not a cast of `methodForSelector:` (arities differ).
- Old pointer domains are migrated first (`+domainsByMigrating:`).
- `--dry-run` prints domain, values and backend method per setting.
- Tests: `SettingsApply/Tests` via `gnustep-tests`. Break check: making the planner accept missing keys must turn tests red.

Login hook: `gershwin-system/Library/Scripts/Gershwin.sh` (not gershwin-session) starts it before `exec gershwin-session`, after SUDO_ASKPASS is set, as `( gershwin-apply-settings & )` in a waited subshell. A plain `&` leaves a permanent zombie, because the script execs into a supervisor that never waits for it; the subshell reparents it to init.

## Prove it in an isolated session

Set values through the panes, kill the session and X server, start again, check the value is lost (`setxkbmap -query` shows the default), run the tool, check it is back, run again (identical output). Driver: [scripts/prefs-slot.sh](../scripts/prefs-slot.sh); slot setup in gershwin-ui-testing.

Xvfb limits (report as environment limits, not regressions): no libinput properties on the synthetic pointer (every pointer setting fails, as on plain evdev pointers); no DPMS (`Xvfb +extension DPMS` if needed); the test user has no sudo and there is no backlight; no ICC output. Only keyboard settings are provable there; the rest needs hardware.
