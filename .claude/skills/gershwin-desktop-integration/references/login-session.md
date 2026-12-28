# LoginWindow and gershwin-session

## What must be true after login

- No login screen visible. If LoginWindow reappears over the session, it crashed and was restarted (see the button pulse).
- The root-owned gdnc and gpbs of the login screen are stopped once the session started (they cost memory and start again on demand after logout): `ps -axo user,pid,comm | grep -E 'gdnc|gpbs'` shows only the user's.
- No zombies: `ps -axo pid,ppid,stat,comm | awk '$3 ~ /Z/'`.
- LoginWindow stays small: the wallpaper is painted by a short-lived `LoginWindow --set-background` that exits, so the resident process never decodes the picture.
- Verify twice: login, logout, login again.

## Zombies

LoginWindow's SIGCHLD handler is a no-op on purpose: NSTask's reaper would take the session's exit status from `monitorSession`. So children libs-gui starts (the pasteboard server launcher) linger as zombies. Reap strays by pid with `waitpid(pid, WNOHANG)`, only those found by the process scan, leaving the session and X server alone (`-reapStrayChildren`); no blanket `waitpid(-1)` while the session runs (only the logout cleanup does that). One shared scan helper covers Linux (/proc) and BSD (sysctl kinfo_proc); OpenBSD needs `<sys/proc.h>` for the zombie flag.

## Log In button pulse

The theme starts the default button's pulse timer only for an enabled button already drawn when made default. Set the default button when it becomes enabled, clear it when disabled (otherwise the pulse only advances with the cursor blink; sample frames 100 ms apart, nearly all must differ). Clear the default button before `releaseLoginUI` frees the window, or the timer fires on a freed button, LoginWindow aborts and the login screen appears over the new session.

## gershwin-session

A supervisor that only forks, waits and restarts is a small C program (instant start, little memory). Keep it portable (no Linux-only /proc in the hot path without a BSD branch). It has a CPU runaway watchdog (near a full core for 10 s) and backs off on crash loops; a restart loop is not a runaway unless measured. A Workspace crash loop right after a reboot can be a stale ddbd or fswatcher: kill them and let it respawn. A non-reproducing first-start crash may be a startup-order race; verify.

## Automatic login (Live ISOs)

- ISOs (recipes in gershwin-desktop/gershwin-desktop `targets/`) create the live account with `dscli init` (`/Local/Library/DirectoryServices/Users.plist`, `noPassword`) and set `lastLoggedInUser`, not `autoLoginUser`; some write no LoginWindow.plist at all.
- The rule lives in LoginWindow (`LWAutoLogin.{h,m}`, Foundation only, `Tests/t_AutoLogin.m`): exactly one account, named admin, with noPassword, and no `/Network` entry in `/etc/fstab` (directory client). One code path for every OS; no OS-specific autologin helper.
- A configured `autoLoginUser` wins. A LoginWindow.plist that is not root-owned 0644 disables all autologin; a missing plist must not.
- Once per boot: `/var/run/LoginWindow.autologin` holds the boot id, written before the session starts (write failure: no autologin). Linux `/proc/sys/kernel/random/boot_id`, FreeBSD/NextBSD `kern.boot_id`. Never `kern.boottime` (ntpd steps it, causing relogin). OpenBSD has neither a boot id nor `sysctlbyname` (link error): guard with `__OpenBSD__` and rely on rc emptying /var/run.
- LoginWindow persists across logout (`monitorSession` -> `resetLoginWindow`), so the post-logout window is right; the marker covers crash and keep-alive restarts.
- Flashing window: decide autologin before `createLoginWindow` (`autoLoginPending`) and return early when `sessionPid > 0`; ordering the window front again after autologin started makes it reappear.
- Name prefill: the last user (autologin saves it too), else admin if noPassword.
- Live test: boot -> desktop without panel; logout -> panel with the account filled in; kill LoginWindow -> panel, no relogin.

Do not send synthetic input to a display someone is using without their consent.
