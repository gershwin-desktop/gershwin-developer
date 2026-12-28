---
name: gershwin-desktop-integration
description: Use when working on how apps and the system plug into the Gershwin desktop - Menu bar extras, empty dbusmenu menus, global shortcuts, volume or brightness keys, URL schemes, settings lost after login, GTK decorations, root work from a GUI, LoginWindow and session, process monitoring, or test WLAN networks.
---

# Gershwin desktop integration

## Core rules

- Work on Linux and the BSDs. Mark Linux-only mechanisms; never make one the only path.
- Anything loaded into Menu.app shares its main thread: a synchronous exec, sudo or network call stalls every app's menus.
- Prove which component is on the failing path (process list, D-Bus, defaults) before changing the one you happen to know.
- Probe read-only on a desktop in use. Inject input or restart session components only in an isolated session (gershwin-ui-testing) or with the desktop owner's consent.
- Install to the SYSTEM domain only, never LOCAL.
- Fail hard; no guessed fallbacks.

## Workflow

Contributors work on `dev`; check which branch a checkout is on before trusting paths.

1. Find the task below and read its reference.
2. Reproduce and probe with the commands given there; read logs and defaults.
3. Change the code, keeping logic in Foundation-only classes so it is testable headless (gnustep-testing).
4. Verify in an isolated session, then on hardware where Xvfb cannot show it; say what was not exercised.

## References

| Task | File |
|---|---|
| Write or fix a menu extra (Clock, WLAN, Battery...) | [references/menu-extras.md](references/menu-extras.md) |
| Build, install, test a menu extra | [references/menu-extras-testing.md](references/menu-extras-testing.md) |
| Checkout with the StatusItems rewrite | [references/status-items.md](references/status-items.md) |
| An app's global menu is empty or its shortcuts are dead (dbusmenu) | [references/dbusmenu.md](references/dbusmenu.md) |
| A global keyboard shortcut does nothing, or add a default one | [references/global-shortcuts.md](references/global-shortcuts.md) |
| Volume, mic mute, brightness, radio or power keys | [references/hardware-keys.md](references/hardware-keys.md), logger [scripts/keymon.py](scripts/keymon.py) |
| URL schemes, login callbacks, "Open with", portals | [references/url-schemes.md](references/url-schemes.md); [scripts/url-handler-probe.sh](scripts/url-handler-probe.sh), [scripts/probe.desktop](scripts/probe.desktop), [scripts/mimeinfo.cache](scripts/mimeinfo.cache) |
| A preference pane setting is lost after login or reboot | [references/settings-persistence.md](references/settings-persistence.md), driver [scripts/prefs-slot.sh](scripts/prefs-slot.sh) |
| Pointer settings, xinput/libinput, acceleration curve | [references/pointer-settings.md](references/pointer-settings.md) |
| Change foreign GTK 3 apps with LD_PRELOAD | [references/gtk3-shims.md](references/gtk3-shims.md) |
| Root work from a GUI app, polkit, sleep inhibitors | [references/privileged-helper.md](references/privileged-helper.md) |
| LoginWindow, gershwin-session, autologin | [references/login-session.md](references/login-session.md) |
| Read the process table | [references/process-table.md](references/process-table.md) |
| Judge a process (leak, busy, blocked, zombie) | [references/process-health.md](references/process-health.md) |
| Test hotspot or WLAN join code | [references/test-wlan.md](references/test-wlan.md) |
