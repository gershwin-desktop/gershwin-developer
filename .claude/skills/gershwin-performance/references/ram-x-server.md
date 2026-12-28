# Memory the X server holds, and a slot that matches the desktop

Client pixmaps and properties live in Xorg. All tools here only read, so they
are fine on the live display. Build once:

```sh
cc -O2 -o xres scripts/xres.c -lxcb -l:libxcb-res.so.0
cc -O2 -o xpix scripts/xpix.c -lxcb -l:libxcb-res.so.0
```

(The sources declare the few XRes calls themselves, so no xcb-res headers are
needed. `-L` paths differ on the BSDs. xres reads names from /proc, Linux only;
elsewhere it prints "?".)

```sh
DISPLAY=:0 ./xres | sort -rn | head           # MB of pixmaps per client, base XID, pid
DISPLAY=:0 ./xpix <base XID> | sort -rn       # each pixmap: bytes, id, WxH, depth
cp scripts/icons.sh . && DISPLAY=:0 ./icons.sh   # _NET_WM_ICON bytes per client (needs gawk, ./xres)
```

What usually holds memory:
- WindowManager: back buffer and Present flip pixmaps (screen size each),
  desktop background, per-window composite pixmaps and shadows.
- Workspace: desktop backing and wallpaper cache windows, large Dock icon
  caches.
- `_NET_WM_ICON`: XRes does not count properties. An unpatched libs-back puts
  the full application icon on every window, panels included (tens of MB). The
  cap is /Developer/Library/Patches/libs-back/net-wm-icon-size-cap.patch.
- A window id identifies its creator: `id & ~0x1fffff` is the client base XID,
  even without `_NET_WM_PID`.

Xvfb's own PSS is a poor measure of a fix (its heap keeps the high-water mark);
compare the bytes it is asked to hold.

## A slot that reproduces the desktop's numbers

A default slot (small screen, no wallpaper, default preferences) reads far lower
than the real desktop. Start the server yourself before uitest-session.sh (it
reuses a display whose `/tmp/uitest-session.<N>.owner` names your user; check
the script) and copy the user's settings:

```sh
sudo sh -c "Xvfb :$N -screen 0 1920x1080x24 -nolisten tcp -ac >/tmp/uitest${N}_xvfb.log 2>&1 &"
echo $U | sudo tee /tmp/uitest-session.$N.owner
sudo cp ~/Library/Preferences/{org.gnustep.Workspace,WindowManager,io.github.gershwin-desktop.Menu}.plist /home/$U/Library/Preferences/
sudo sh -c "chown $U:$U /home/$U/Library/Preferences/*.plist"   # glob inside sudo: the home is private
```

Also copy GSScaleFactor and theme keys from `defaults read NSGlobalDomain`. The
wallpaper path must be readable by the test user; Dock folders come along and
may be what triggers a walk. (`/home/<user>` is Linux; adjust on the BSDs.)

A/B: kill the apps, start both builds in turn, wait 60 s, read PSS, alternate
old/new three times. A build using new framework symbols needs
`LD_PRELOAD=<tree>/.../libFSNode.so.1` or similar. A backend under test goes
into `~/Library/Bundles/libgnustep-<name>-<ver>.bundle` of the test user (keep
the executable name, `NSExecutable` in Info-gnustep.plist), selected with
`-GSBackend <name>`; prove it by printing
`[[NSBundle bundleForClass: NSClassFromString(@"XGServer")] bundlePath]`.
