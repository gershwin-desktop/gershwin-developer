# Global shortcuts

## Who does what

- Workspace carries them out: `gershwin-workspace/Workspace/GSGlobalShortcutsManager.m` (non-ARC). `XGrabKey` on the root window over its own X connection, a timer polls events, commands run by fork plus `$SHELL -c`.
- There is no `globalshortcutsd`; do not look for it or bring it back.
- Menu (`X11ShortcutManager.m`, `MediaKeyController.m`) handles menu key equivalents and hardware keys (hardware-keys.md).
- Preference pane: `gershwin-components/GlobalShortcuts` (`/System/Library/Bundles/GlobalShortcuts.prefPane`).

## Sources, later wins

1. `GlobalShortcuts.plist` in `/System/Library/Preferences`, shipped from the same path under `gershwin-system/Library`. Put new default shortcuts there and copy it to /System. Defaults include `cmd+shift+3` `Screenshot -s`, `cmd+shift+4` `Screenshot -a` (Space switches to window picking), `cmd+shift+5` `Screenshot`.
2. `GlobalShortcuts.plist` in `/Library/Preferences`
3. The user's `GlobalShortcuts` defaults domain (`defaults read GlobalShortcuts`).

Merging is by key combo, so a user entry with another combo for the same command stays active alongside the system one. When changing a default, check the user domain for stale copies and test leftovers.

Do not put these in the plist: Cmd-Space (Action Search) and Cmd-Shift-Esc (Force Quit) are grabbed by Menu; Cmd-Tab, Cmd-Shift-W and Cmd-Return by the WindowManager.

## Format

`"mod+mod+key" = "command"`; the command is found in PATH (e.g. `/System/Library/Tools/Screenshot`, a symlink into the app) or is an absolute path.

- Parts are joined with `+` and lowercased; the last is the key, passed to `XStringToKeysym` (`3`, `t`, `space`, `f5`, `Print`).
- `modifierMaskFromParts()` is the single parser: `ctrl`/`control` Control, `shift` Shift, `alt`/`cmd`/`mod1` Mod1, `super`/`mod4` Mod4, `mod2`, `mod3`, `mod5`. Unknown names are silently ignored.
- Cmd is Mod1 (the Alt key). The pane records Command as `cmd` (`-getModifierKeysFromEvent:`). A new modifier name must be added in Workspace's `modifierMaskFromParts()` and the pane's `-isValidKeyCombo:` and its "Supported modifiers" text in `GlobalShortcutsController.m`.
- Matching compares keycode (shift does not change it, so `cmd+shift+3` works) and exact modifier state with NumLock, CapsLock, ScrollLock masked.
- Alt-Space is protected: never ungrabbed, survives reloads (`isAltSpaceCombo`).
- A grabbed event matching no shortcut is forwarded to the focused window with `XSendEvent`.

## Reload

The pane posts the distributed notification `GSGlobalShortcutsConfigurationChanged` (and `GSGlobalShortcutsTemporaryDisable` / `GSGlobalShortcutsReEnable` while recording). Changing the system plist or Workspace code needs a Workspace restart; ask before restarting it on a desktop in use.

## Verify

1. `defaults read GlobalShortcuts; (cd /System/Library/Preferences && cat GlobalShortcuts.plist)`
2. `cd gershwin-workspace/Workspace && gmake && sudo gmake install GNUSTEP_INSTALLATION_DOMAIN=SYSTEM`
3. Restart Workspace and press the combo, preferably in an isolated session: `xdotool key alt+shift+3` (Cmd is `alt` for xdotool).
