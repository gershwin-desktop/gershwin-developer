# GTK 3 preload shims

Reference implementation: `gershwin-components/GtkNoCSD/nocsd.c` (libgershwin-gtk-nocsd.so).

## How it is loaded

The session exports no toolkit environment. Workspace adds it to each native program it launches, from `Workspace/Resources/ToolkitEnvironment.plist` (groups with `Requires` paths, `Lists` prepended to colon-separated variables such as LD_PRELOAD, `Variables` set only if unset; logic in `Workspace/GWLaunchEnvironment.m`, test `Tests/Workspace/t_GWLaunchEnvironment.m`). Programs of another OS (a Linux program on a BSD) get no `Lists` and lose LD_PRELOAD and LD_LIBRARY_PATH. Add a new preload as a group there, not in `Gershwin.sh`. The menu modules of `Menu/ToolkitModules` use the same table.

## What can be hooked

- libgtk-3 is linked with `-Bsymbolic`: GTK's calls to its own functions (e.g. `gtk_window_set_titlebar` from GtkBuilder and dialogs) bind internally and cannot be interposed. Hooking `gtk_*` catches only calls made by the application.
- Calls from GTK into GDK cross a library boundary and can be interposed. GTK calls `gdk_window_set_decorations(win, 0)` when realizing a client-decorated toplevel; passing `GDK_DECOR_ALL` makes the window manager decorate it (`_MOTIF_WM_HINTS` decorations 0 -> 1).
- `GTK_CSD=0` does nothing for header-bar windows. GTK 4 has no equivalent hook point.

## Rules

- No GTK headers, no link-time GTK dependency: resolve with `dlsym(RTLD_NEXT / RTLD_DEFAULT)`, as in `Menu/ToolkitModules` (works on Linux, FreeBSD, OpenBSD).
- No constructor; act only inside the hooked call and only when `gtk_get_major_version() == 3`, so GTK 2/4, Qt, GNUstep and CLI processes never run the code. Setuid binaries ignore LD_PRELOAD.
- The table entry keeps existing LD_PRELOAD entries and applies only when the installed file exists (`Requires`).
- gtk3-nocsd and GTK-NoCSD are LGPL: read their READMEs for ideas; never copy or paraphrase their code.

## Verify

- A plain GTK app on a private bare Xvfb is safe to run (only Gershwin session apps are single-instance per user). Compare `xprop -id <win> _MOTIF_WM_HINTS _GTK_FRAME_EXTENTS` with and without the preload; header-bar window buttons vanish.
- A black header bar on a bare Xvfb also appears without the library (no theme, no compositor); not a regression.
- The look under the Gershwin WindowManager needs an isolated full session.
