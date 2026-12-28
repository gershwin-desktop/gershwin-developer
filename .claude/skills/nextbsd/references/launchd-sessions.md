# launchd sessions (launchd-842)

Reference implementation: `gershwin-components/gershwin-session`
(`SessionLaunchd.c`, `SessionAgent.c`, `LaunchAgents/LaunchAgent.plist.in`).
launchd source: nextbsd-userland `src/launchd` (`core.c`,
`support/launchctl.c`), `src/pam_launchd`. Basics: NextBSD wiki page
"Service-Management-with-launchd".

## What exists

- One per-user launchd per uid (`com.apple.launchd.peruser.<uid>`), started on
  demand. It quits 10 s after its busy count reaches 0, and only jobs it
  started count. An ssh login does not keep it alive (its pid changes between
  ssh calls); a loaded KeepAlive agent does.
- `pam_launchd` is in `/etc/pam.d/login` and `sshd`. Gershwin's LoginWindow
  uses the `login` service, so LoginWindow (root) and its gershwin-session
  child end up in the user's **Background** session. NextBSD's own
  `pam.d/loginwindow` leaves pam_launchd out on purpose.
- `launchctl` has no usable `print`, `kickstart`, `bootout` or `bsexec`. It
  has `managerpid`, `managername`, `asuser`, `list`,
  `load -S <type> [-F] [-D user|local|system|all]`, `remove`, `setenv`,
  `getenv`.
- Headers: `/usr/include/launch.h` (launch_msg, GETJOB, REMOVEJOB,
  JOBKEY_PID). Library: `/usr/lib/system/liblaunch.so`
  (`-L/usr/lib/system -llaunch`; not in GNUstep processes, see
  [power-and-notify.md](power-and-notify.md)). `launch_priv.h` and
  `vproc_priv.h` are not installed: declare `"SetUserEnvironment"` and
  `void *_vprocmgr_switch_to_session(const char *, unsigned int)` yourself.

## Sessions

- A plist with `LimitLoadToSessionType X` imports only if session X exists in
  that launchd, else launchctl prints `<label>: Invalid argument`. A plist
  without the key counts as `Aqua`.
- NextBSD itself creates no `Aqua` session (check nextbsd-userland#372). A
  process already in the per-user bootstrap creates or joins one with
  `_vprocmgr_switch_to_session("Aqua", 0)` (refused from the system
  bootstrap). The session belongs to that process: when it exits, even by
  SIGKILL, launchd removes the session's jobs.
- **Creating the session runs `launchctl bootstrap -S Aqua`**, which at once
  loads every Aqua agent from /System, /Local and the home, in no order you
  control and before you handed over the environment. Agents that need order
  or a filled-in plist must be `Disabled = true`; load them yourself with
  `launchctl load -F -S Aqua <copy>`. `-F` leaves the Disabled key, so launchd
  logs a harmless `os_assumes: (!value) is false at core.c:...` per job.
- One Aqua session per user per launchd: a second switch joins the first.

## Plist and job pitfalls

- No `~` expansion anywhere (StandardErrorPath is opened as written, after
  become_user and chdir to WorkingDirectory; the per-user launchd's cwd is
  `/`). For per-user log paths write a copy with the home filled in
  (XML-escaped), load it, delete it.
- launchd creates no directories: create `$HOME/Library/Logs` first.
- Escape XML: `>&2` in ProgramArguments is `&gt;&amp;2`, else "no plist was
  returned".
- `launchctl load` exits 0 even when launchd refused the job. Confirm with
  `launch_msg(GETJOB label)`: a dictionary means loaded; `PID` is present only
  while running.
- Jobs get the per-user launchd's environment, not yours. Send the whole
  environ once with `launch_msg({"SetUserEnvironment": {...}})` (values with
  spaces work; launchctl's stdin mode splits on spaces). Do it before creating
  the session, because the bootstrap starts agents.
- KeepAlive restarts are throttled (ThrottleInterval, 10 s) when the job ran
  shorter than that.

## Changing which apps the session runs

The app needs a LaunchAgent plist in `/System/Library/LaunchAgents`
(`io.github.gershwin-desktop.<App>.plist`: copy an existing one, change label,
program and log path) as well as the app list the session uses (check
gershwin-session and `/System/Library/Scripts/Gershwin.sh`). Without the plist
gershwin-session silently starts only the apps that have one.

## Testing without touching the live desktop

Over ssh (Background session): build a test binary with the agent directory
pointed at a scratch directory and a dummy agent running
`/bin/sh -c 'echo ... >&2; exec sleep 1000'`. Run it with `DISPLAY` unset,
then check `launchctl list`, the log, `pkill` (restart), SIGTERM and SIGKILL
(teardown). If a GUI already owns an Aqua session your test joins it: make
sure the installed /System agents are Disabled, or the bootstrap starts the
real desktop apps in your session.

## Logging a desktop out and in

- Ask anyone else using the machine first; GUI apps are shared.
- Logout or session restart: `kill -TERM $(pgrep -x gershwin-session)` (what
  Log Out in the menu does).
- LoginWindow runs as root and has no DriveUI socket: drive it with xdotool as
  root (`DISPLAY=:0 XAUTHORITY=/var/run/xauth`), taking coordinates from a
  screen capture. Autologin may log in again by itself.
- Logging out and in does not restart LoginWindow: a newly installed one starts
  only after a reboot.
- Before replacing gershwin-session, keep the old binary and note the command
  that restores it over ssh.
- A directory that `sudo gmake install` built in has root-owned `obj` files,
  and a later `tar x` into it fails silently in a pipeline: use a fresh
  directory and compare checksums of built and installed binary.
- A screen capture right after session start can be black: wait about 30 s.
