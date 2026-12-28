# Root work from a GUI app

For package installs, git in a root-owned tree, `make install`, anything under /System, without setuid binaries or a custom daemon. Worked example: `gershwin-components/SoftwareUpdate` (`main.m` entry and events, `Controllers/SWAppDelegate.m` parent side, `Models/SWRepositoryUpdater.m` privileged work with a `logHandler` emitting `LOG:`). Reuse this shape.

## Shape

1. The GUI (running as the user) re-executes its own binary with a hidden flag, e.g. `MyApp --run-update <args.plist>`: no second build target, no version skew.
2. It launches that through `sudo -A` with `SUDO_ASKPASS` pointing at SudoAskPass and `ASKPASS_REQUESTER` set so the password panel names the app.
3. The child prints one event per line with a stable prefix. It never touches the display or AppKit (it runs as root, often without X access); `NSLog` is fine.
4. The parent reads the pipe with notifications and updates its windows.

## Entry point

Before any NSApplication setup:

```objc
int main(int argc, const char *argv[])
{
  if (argc >= 3 && strcmp(argv[1], "--run-update") == 0)
    {
      return runPrivilegedUpdate([NSString stringWithUTF8String: argv[2]]);
    }
  /* normal GUI startup */
}
```

Pass everything in a plist in a temp file (one argument, no shell quoting): `[args writeToFile:argsPath atomically:YES]`, read back with `dictionaryWithContentsOfFile:`. Keep it to paths and flags, never credentials; delete it in the termination handler, and in the `@catch` if `launch` throws.

## Launch

Use `GWSudoPath()` / `GWSudoArgPrefix()` (`PackageManager/GWSudoHelper.h`): sudo is in `/usr/local/bin` on BSDs, and as root the prefix is empty. `GWSudoCommand` there skips sudo entirely when already root.

```objc
NSMutableArray *sudoArgs = [NSMutableArray arrayWithArray: GWSudoArgPrefix()];  // -A -E, or empty
[sudoArgs addObjectsFromArray: @[executablePath, @"--run-update", argsPath]];
[task setLaunchPath: GWSudoPath()];
[task setArguments: sudoArgs];
[env setObject: @"/System/Library/Tools/SudoAskPass" forKey: @"SUDO_ASKPASS"];
[env setObject: @"My App Name" forKey: @"ASKPASS_REQUESTER"];
[task setEnvironment: env];
```

- `SUDO_ASKPASS` must be set by the caller before sudo runs.
- `ASKPASS_REQUESTER` is a Gershwin convention, read by `SudoAskPass.m` with `getenv()`; `-E` carries it through. If the panel shows no name, check that.

## Event protocol

All child-to-parent communication goes through stdout; `fflush(stdout)` after every line, or the progress UI stalls in bursts. Software Update's set:

| Prefix | Meaning |
|---|---|
| `LOG:<line>` | verbatim log line |
| `PHASE:<id>` / `PHASE_DONE:<id>` | stage boundaries |
| `REPO:<name>:<index>:<total>` | current item |
| `STEP:<verb>` | status line |
| `DONE:<name>:<code>:<extra>` | terminal result of an item |
| `FATAL:<subtype>:<message>` | whole run stops; subtype (`PREREQ`, `REPO`, `SYSPKG`, `RUNBUSY`) selects UI treatment |

Bad arguments must yield one clear `FATAL:` line and a non-zero exit, never a hang. Test the exit code and event stream, not only the happy path.

## Reading the pipe

This GNUstep lacks `-[NSFileHandle setReadabilityHandler:]` and `-[NSTask setTerminationHandler:]` (verify if the toolkit was updated). Use `NSFileHandleReadCompletionNotification` and `NSTaskDidTerminateNotification`, registered before `launch`, then `readInBackgroundAndNotify`.

- Each call delivers one chunk: the handler must call it again or later output is lost.
- A chunk can end mid-line: buffer partial lines across reads.
- Data is in `[[note userInfo] objectForKey: NSFileHandleNotificationDataItem]`.
- On termination remove both observers, delete the args file, use `terminationStatus` plus accumulated `DONE:`/`FATAL:`.

## Stop

`[task terminate]` (SIGTERM) after a confirmation sheet; it may be mid-write to a repository or package database. There is no automatic rollback: make steps atomic or resumable, or handle SIGTERM in the helper.

## polkit instead, and sleep inhibitors

For a single `allow_active` action polkit beats full root. It requires a login session polkit sees as active (PAM `pam_elogind` or logind). Without it every request is refused with no explanation, so diagnose this before the requesting app:

```sh
loginctl list-sessions    # "No sessions": fix PAM or the greeter, not the app
pkcheck --action-id <action-id> --process <pid>
```

Block sleep or the lid switch with `org.freedesktop.login1.Manager.Inhibit` on the system bus, not the `systemd-inhibit` binary: elogind systems (e.g. sysvinit) offer the login1 D-Bus API with no systemd binaries. The returned file descriptor is the lock; `close()` releases it.
