# Windows CI triage

## How the pieces fit

- gershwin-developer `.github/workflows/build-windows.yml` (dispatch, or a push to
  dev changing what the core is built from) builds the core stack in MSYS2 UCRT64
  with clang and lld and publishes `Gershwin-System-Windows-x86_64-<id>.zip` on
  the `windows-system` release. `<id>` is the hash from
  `Library/Scripts/windows-system-id.sh` (Repositories.csv, windows.txt,
  patches, build scripts).
- gershwin-workspace's `build-windows.yml` clones gershwin-developer `dev`,
  downloads the zip with the same id (builds only if missing), builds Workspace
  and runs it under gdb (MSYS2) and on stock Windows (cut-down PATH).
- A rerun uses today's dev and today's MSYS2, so a failure without an app change
  means the core stack or the runner image changed.

## Triage

1. `gh run list --repo gershwin-desktop/<repo> --branch dev --workflow
   build-windows.yml`; find the last green and first red run, then
   `gh run rerun <id> --failed`. Same failure again = not a flake.
2. Get logs and artifacts (see gh-logs.md).
3. Compare green and red: "Core system id", `Unpacked <URL>`, MSYS2 package lines
   (e.g. `mingw-w64-ucrt-x86_64-clang-<ver>`; a new clang major is a prime
   suspect).
4. Probe: a `continue-on-error` step that starts `Library\Tools\gdnc.exe` alone
   with the same PATH for 10 s and prints the exit code (`0xC0000005` access
   violation, `0xC0000135` missing DLL) and the tools list. In the MSYS2 build
   job run
   `gdb -batch -ex run -ex "bt 30" --args Library/Tools/gdnc.exe` and print the
   log tail in the step.
5. Read the backtrace. A crash in a system tool (e.g. `+[NSBundle mainBundle]`
   calling NSLog with a garbage format pointer) is a miscompiled stack, not an app
   bug. When gdnc crashes, every app fails with "unable to contact GDNC server".

## Pinning a broken LLVM

In the windows branch of `Library/Scripts/bootstrap.sh`, after the requirement
install, `pacman -U` the four packages `clang clang-libs lld llvm-libs` at the
last good version from
`https://repo.msys2.org/mingw/ucrt64/mingw-w64-ucrt-x86_64-<pkg>-<ver>-any.pkg.tar.zst`
(old versions stay on the mirror; check HTTP 200 and the `.sig`), retry 3 times,
add `IgnorePkg` to `/etc/pacman.conf`, print `clang --version`, and comment when
the pin can be lifted. The script is part of the id, so the next dev push
rebuilds and publishes the stack (about 45 min); then rerun the red app run.
Check whether such a pin is currently present before adding one.
