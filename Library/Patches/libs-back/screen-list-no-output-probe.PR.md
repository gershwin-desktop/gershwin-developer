Title: Do not make the X server probe all outputs when listing screens

`-screenList` calls `XRRGetScreenResources`, which makes the X server poll every output for connected displays before it answers. It runs at every application start and after every screen change, and only outputs that already drive a CRTC become screens, so the probe never changes the result.

```
# [GSCurrentServer() screenList], mean of 10 calls, one 1920x1080 monitor
                     XRRGetScreenResources   XRRGetScreenResourcesCurrent
x86-64 PC, Xorg      8.0 ms                  0.12 ms
Raspberry Pi 5       75.8 ms                 0.19 ms
```

This uses `XRRGetScreenResourcesCurrent`, which returns the configuration the server already has (GTK and Qt query screens the same way). NSScreen frames are unchanged. On the Raspberry Pi 5, TextEdit's first window now appears after 334 ms instead of 491 ms.

cc @pkgdemon

Upstream: https://github.com/gnustep/libs-back/pull/273 (branch probonopd:fix-screen-list-no-probe)
