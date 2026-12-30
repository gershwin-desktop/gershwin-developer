win32-window-surface-alpha.patch: on Windows a window that is not opaque
shows the alpha of its surface.

Every window is a layered window with one alpha for all of it
(`SetLayeredWindowAttributes`), so whatever a window leaves clear, such as the
space beside Filer's Dock, came out black. A buffered window that is not
opaque, and that Windows draws no title bar for, now hands its surface to the
desktop compositor with `UpdateLayeredWindowIndirect`; cairo's surface is
already the premultiplied 32-bit bitmap this wants. Clicks on clear parts go
to the window below.

The two ways exclude each other, and a window changes from one to the other
only by being made layered anew, so the change is made when `-isOpaque` has
changed. `-setAlphaValue:` goes on top as the constant alpha.

To check, under Windows or Wine: a borderless window with
`setOpaque: NO` and a clear background whose view fills half of itself. The
other half showed black and now shows what is below. (Wine draws half clear
pixels as opaque ones; Windows blends them.)
