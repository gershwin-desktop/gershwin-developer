# screen-work-area-one-monitor.patch

Why: -screenList uses the window manager's work area (_NET_WORKAREA) only
when there is one monitor, but it asked while monitorsCount still held the
number of RandR outputs. A graphics card has an output for every connector
(a laptop with eDP-1 and five empty connectors has six, the Xorg dummy
driver sixteen), so on a single screen the work area was never used and
-[NSScreen visibleFrame] took the whole screen less the menu bar height in
points. At a GSScaleFactor other than 1 that is too little: windows and the
notification banners went under the menu bar.

The patch gives every monitor its frame inside the loop and applies the
work area after it, once monitorsCount is the number of monitors in use.

Upstream: the same fix is part of gnustep/libs-back#226 (open), which also
flips the work area's origin, as our tree already does. Drop this patch
when the libs-back pin contains #226.
