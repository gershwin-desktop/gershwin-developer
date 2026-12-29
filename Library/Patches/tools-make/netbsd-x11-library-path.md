# netbsd-x11-library-path.patch

On NetBSD, X11 belongs to the base system and lives in `/usr/X11R7`. Neither
the linker nor the run-time linker looks there, and gnustep-make's NetBSD
target only adds `/usr/pkg/lib`. A library that links `-lX11` (Workspace's
FSNode framework, for one) then ends up without a run path, and every tool
linked against that library fails with undefined X symbols.

The patch adds `-L/usr/X11R7/lib -Wl,-R/usr/X11R7/lib` to `FINAL_LDFLAGS` of
the NetBSD target, which is part of every link gnustep-make does.
