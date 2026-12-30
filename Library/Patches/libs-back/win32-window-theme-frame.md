win32-window-theme-frame.patch: on Windows a window whose frame the theme
draws (`GSBackHandlesWindowDecorations` NO) resizes at its edges and has its
taskbar button.

Windows resizes and lists windows by the frame it draws itself, and without
one neither worked: such a window could not be resized unless the theme has a
resize bar, and every window without a system frame was made a tool window,
which the taskbar leaves out. The edges and corners of a resizable window, and
the corner with the resize indicator, now answer `WM_NCHITTEST` like those of a
framed window, so Windows does the resizing with its own cursors, and only
windows without a title stay out of the taskbar.
