# Debugging a GNUstep app crash on Windows

Setup assumed: a Windows test machine reachable as `ssh <user>@<host>` (cmd.exe
shell) with a self-contained tree on the Desktop (`Applications\Workspace.app`,
`Library\Tools` with the DLLs, `Library\Bundles`, launcher `Workspace.cmd`) and
MSYS2 in `C:\msys64`.

## 1. Get the fault

```
powershell -NoProfile -Command "Get-WinEvent -FilterHashtable @{LogName='Application';ProviderName='Application Error'} -MaxEvents 1 | % Message"
```

gives module and fault offset (e.g. libobjc.dll, code 0xc0000005). For a bare
offset copy the DLL over and disassemble around it (ImageBase 0x180000000):
`objdump -d --start-address=0x180000000+<offset> <dll>`; compare with the source
(libobjc2 in `Library/Sources/libobjc2`).

## 2. Backtrace with gdb

- `C:\msys64\clang64\bin\gdb.exe`; install with `C:\msys64\usr\bin\pacman.exe -S
  mingw-w64-clang-x86_64-gdb`. App symbols are present, so `bt` shows file:line.
- Run it in the logged-in desktop session, not over ssh: ssh is session 0 (no
  desktop; the app behaves differently, e.g. hangs waiting for GDNCServer). Use a
  batch file plus a one-shot scheduled task (ask first, delete the task after):
  - batch: `set PATH=<Desktop>\Library\Tools;C:\msys64\clang64\bin;%PATH%`, then
    `gdb -batch -x g.cmds Applications\Workspace.app\Workspace.exe > gdbout.txt 2>&1`
  - `g.cmds`: `run`, `bt 15`, `info registers`, `info sharedlibrary`
  - `schtasks /create /f /tn dbgws /sc once /st 23:59 /it /ru <user> /tr <bat>`,
    `schtasks /run /tn dbgws`, afterwards `schtasks /delete /f /tn dbgws`
  - write the .bat locally and `scp` it: echoing `%PATH%` through ssh quoting
    mangles it.
- Wait for `received signal` in the output (not "exited": thread exit lines
  match). Ask someone to click if the crash needs interaction.
- Hang: `gdb -batch -p <pid> -ex "thread apply all bt 14"` works over ssh. An
  idle main thread in `NtUserMsgWaitForMultipleObjectsEx` is not hung.

## 3. Deploy a CI build

- Run the gershwin-developer workflow `Build Gershwin System (Windows)`
  (`gh workflow run build-windows.yml -R gershwin-desktop/gershwin-developer --ref
  dev`), then `gh run download <id> -n gershwin-windows-x86_64`. The
  `windows-system` release zips do not contain Workspace.
- Back up `Applications` and `Library` (`robocopy`), `scp` the zip, kill
  `Workspace gdnc gpbs fswatcher gdb` (running helpers lock DLLs: "Can't unlink
  ... Permission denied"), then `cd Desktop && tar -xf new.zip`.
- Prove the build has the fix: `strings -a` the DLL/EXE for the new symbol, run
  past the old crash point, check for no newer Application Error event.

## Known crash causes

- The same class name in an app and a bundle: libobjc prints "Loading two
  versions of X" and the second class gets a NULL metaclass dtable, crashing in
  `objc_send_initialize`. Check for stale builds first.
- No mDNS backend on Windows: `[NSNetServiceBrowser alloc]` returns nil and
  `objc_alloc_init` dereferences nil. Guard by checking `allocWithZone:NULL` for
  nil.
