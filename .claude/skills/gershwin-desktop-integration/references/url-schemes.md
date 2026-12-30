# URL schemes between foreign apps, browsers and Filer

Answer two separate questions and never mix them: which path did the URL take (browser, portal, GIO, xdg-open, Filer), and what does each path consult.

## Diagnose a third-party app's URL flow (read-only)

```sh
export DISPLAY=<display>
xwininfo -root -tree | grep -iE 'open|ffnen|choose|<app title>'   # dialogs (titles may be localized)
xprop -id <win> _NET_WM_PID WM_CLASS                              # who owns the dialog
ps -eo pid,ppid,etime,args | grep -E 'xdg-open|gio|portal|firefox|chrom|brave|<app>'
import -window <win> "$HOME/dialog.png"
drive_ui --pid <GNUstep pid> ui find_widgets --window '<panel title>'
gio mime x-scheme-handler/<scheme>                 # GIO/portal view: default and registered
xdg-mime query default x-scheme-handler/<scheme>   # xdg-utils view
desktop-file-validate <id>.desktop
grep -E '^(Exec|MimeType|TryExec|Terminal|Hidden)=' <id>.desktop
ls -l --time-style=full-iso /usr/share/applications/mimeinfo.cache \
      ~/.local/share/applications/mimeinfo.cache <id>.desktop
```

Parent pids show the path: an app may run `xdg-open https://...` (works), then the browser hands `<scheme>://` to the portal or GIO, not to Filer.

**"No applications available" although a default is set = stale mimeinfo.cache.** GIO and the portal list registered apps only from it; a cache older than the desktop entry omits the app even though mimeapps.list names it. Check timestamps before anything else.

```sh
update-desktop-database ~/.local/share/applications
sudo update-desktop-database /usr/share/applications     # BSDs: /usr/local/share/applications
gio mime x-scheme-handler/<scheme>
```

## Portals and XDG_CURRENT_DESKTOP=Gershwin

- xdg-utils does not know `Gershwin` and falls back to generic handling; xdg-open is often absent on the BSDs.
- xdg-desktop-portal may find no `gershwin-portals.conf` (verify in `/usr/share/xdg-desktop-portal/`); adding one, with `dbus-update-activation-environment` and a session-start `update-desktop-database`, is a project decision to ask about.
- Prefer native handling without GIO, GLib or portals: Filer's registry plus an xdg-open shim routing to Filer. Do not add GLib dependencies.
- Prove the path first: a `.webloc` through Filer can work while the browser path fails.

## Filer's registry

`+[GWLauncher openURL:]` -> the Foundation-only functions of `Platform/GWURLOpener.m` in gershwin-filer; an alert (`GWNoURLHandlerTitle()`) only when nothing is registered.

Lookup order for `x-scheme-handler/<scheme>`:

1. A GNUstep app declaring the scheme (GSSchemes, NSURLTypes, CFBundleURLTypes) beats any freedesktop association. Gap: a scheme declared only under GSSchemes is invisible, since make_services indexes only CFBundleURLTypes.
2. mime-apps spec order (`GWURLSchemeCandidates()`): `<desktop>-mimeapps.list` then `mimeapps.list`, in XDG_CONFIG_HOME, each XDG_CONFIG_DIRS, XDG_DATA_HOME/applications, XDG_DATA_DIRS/applications (desktop name from XDG_CURRENT_DESKTOP, lowercased).
3. Within a file `[Default Applications]` beats `[Added Associations]`; `[Removed Associations]` suppresses only lower-precedence files.
4. Each directory's `mimeinfo.cache` last.
5. A candidate whose `TryExec` is missing or with `Hidden=true` is skipped; `Terminal=true` is rejected (no terminal launching). Gap: desktop IDs in vendor subdirectories (`vendor/foo.desktop` = `vendor-foo.desktop`) are not looked up.

Exec expansion (`-[GWDesktopEntry argumentsForURL:]`), per the desktop entry spec, like GLib:

- Unescape value escapes `\s \n \t \r \\` (unknown ones stay literal), then tokenize quoting.
- Field codes `%u %U %f %F %i %c %k %%`; deprecated codes dropped; URL appended when Exec has no URL code; program resolved via PATH.
- Refused, never a guessed command: unterminated quote, invalid escape inside quotes, trailing backslash or lone `%`, unknown `%x`, more than one of `%f %F %u %U`, no Exec, duplicate key, bad group header, non-UTF-8 file.

Launch: `GWDesktopLaunchCommand()` gives the argv, which is run directly, without a shell. The URL arrives as one argv element byte for byte (`test://cb?code=a1&state=b=c&sp=%20y`).

## Testing

- Headless: `Tests/Platform/t_URLOpener.m` in gershwin-filer hands `GWURLSchemeCandidates()` an environment dictionary (HOME, PATH, XDG_CONFIG_HOME, XDG_CONFIG_DIRS, XDG_DATA_HOME, XDG_DATA_DIRS, XDG_CURRENT_DESKTOP) that points at fixture folders. Break checks: dropping the Terminal rejection or skipping `[Default Applications]` must turn tests red.
- Live, in an isolated session: register `scripts/url-handler-probe.sh` (writes argv one per line) with a temporary `~/.config/mimeapps.list` and `~/.local/share/applications/<x>.desktop`; `scripts/probe.desktop` and `scripts/mimeinfo.cache` are a minimal pair. Open a `.webloc` (`{ URL = "test://..."; }`) with `wopen` against the build-tree Filer. A registered scheme must not show the alert; an unregistered one must. Never register in a real user's directories.
- The FileManager1 D-Bus interface has no URL hook (only ShowFolders, ShowItems, ShowItemProperties).
- Open ideas: an "Open URL" NSService would route all GNUstep apps' unhandled URLs through the registry (a design decision).
