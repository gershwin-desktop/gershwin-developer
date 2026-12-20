# xrandr-crtc-clip-to-root.patch

Why: -screenList made each RandR CRTC a monitor as the server reports it,
even when the CRTC is larger than the root window. Xvfb on Arch lights its
only output with a 1280x1024 mode whatever -screen size it was started
with, so on an 800x600 root NSScreen was 1280x1024 and placed windows,
the menu bar and the Dock partly off screen. Nothing outside the root can
be drawn, so the monitor is now the part of the CRTC on the root, and a
CRTC wholly off the root is no monitor.

Gershwin's Menu and Workspace clip their own RandR queries the same way
(PrimaryMonitorClipToRoot).

Upstream: not sent yet.
