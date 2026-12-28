# Splash to desktop handover

Goal: from the first gray splash to the desktop picture with no black frame,
color jump or still spinner.

## Who paints what, in order

| Phase | Painter | Source |
|---|---|---|
| no signal for some seconds on reboot | SoC reset, firmware | - |
| splash: gray, cube, spinner | kernel iokit video_console | nextbsd-kernel `src-overlay/sys/dev/iokit/video_console.c`, `iokit_platform.c`; colors in `src-overlay/sys/sys/pexpert.h` (`PE_STYLE_GREY_BG`); loader splash in nextbsd-freebsd-compat patches (`gfx_boot_splash_style()`) |
| X takes the console | Xorg with `-background none` | KD_GRAPHICS -> kPEReleaseScreen: the kernel stops the spinner and paints its square with the background; the cube stays |
| greeter gray and cursor | LoginWindow paints the X root (NextBSD only, `LWIsNextBSD()`) | gershwin-components `LoginWindow/LoginWindow.m` |
| desktop background | WindowManager compositor fills the root | gershwin-windowmanager `WindowManager/URSCompositingManager.m` `loadDesktopBackground` |
| desktop picture and icons | Workspace desktop window | gershwin-workspace `Workspace/Desktop/GWDesktopView.m` |

The gray is #BEBEBE (190/190/190) in loader, kernel splash and LoginWindow;
they must stay identical. #5F6770 is Workspace's default backcolor
(gershwin-system `Library/Preferences/GlobalDefaults/org.gnustep.Workspace.plist`):
seeing it means an old splash color or a compositor without a desktop picture.

## Causes of visible jumps

- **Black at Xorg start (scfb).** X keeps the root unpainted for
  `-background none` only if the driver sets `pScreen->canDoBGNoneRoot`
  (dix/window.c InitRootWindow); scfb did not, so the root was filled black.
  Not vt(4), the kernel or ShadowFB. Fix: one line in `ScfbScreenInit`
  (nextbsd-xlibre `patches/xf86-video-scfb/`, PR #44; check it is merged).
- **Still spinner.** The first paint must not draw a spinner step before the
  callout runs (fixed in nextbsd-kernel).
- **Gray-blue for seconds before the picture.** The compositor paints the root
  before Workspace's window shows (it holds a newly mapped window until first
  damage). It must read `desktopinfo` from the `org.gnustep.Workspace`
  persistent domain, else the merged defaults (libs-base merges every
  `GlobalDefaults/*.plist`), not from the user's plist file, which a fresh
  user lacks. WindowManager.log "no desktopinfo in preferences, using default
  color" identifies it. Pre-rendering in Workspace does not help. Remaining
  greeter-gray time is the compositor decoding the picture in a helper process
  (`URSRenderBackgroundInHelper`).
- **Gray then old color before the desktop.** A kernel or WindowManager older
  than the matching fix; check both versions.
- LoginWindow must pass `vt1 -background none` to whichever Xorg binary the
  image runs (`/usr/X11/bin/Xorg` or the package one in `/usr/local`).

## Prove where a black frame comes from

[../scripts/fb-sampler.c](../scripts/fb-sampler.c): build on the target with
`clang -O2 -o /var/tmp/fbs fb-sampler.c`, start as root before X from a launchd
job or boot hook (`fbs 1280 720`). It polls an mmap of /dev/fb0 every 5 ms; a
whole-screen fill shows as all five pixels changing in one sample. Combine with
`ktrace -i` around Xorg (temporarily wrap the binary launchd starts) to see
console ioctls (VT_SETMODE, KDSETMODE) and times. Restore the wrapper: Xorg is
setuid. amd64 i915 has no /dev/fb0; use printf debugging there.

## Testing scfb on a Pi Zero 2 W

- Xorg: `Xorg :0 -auth /var/run/xauth vt1 -background none -nolisten tcp`, log
  `/var/log/Xorg.0.log`, config `/usr/X11/share/X11/xorg.conf.d`, driver
  `/usr/X11/lib/xorg/modules/xlibre-25/drivers/scfb_drv.so` (buildable natively
  with clang against `/usr/X11/include/xorg`).
- LoginWindow builds on the Pi only with sibling directories from
  gershwin-components: `Assistants/AssistantFramework`, `Display`, `Keyboard`.
- Kernel splash changes need a kernel with the same major.minor as the
  installed kexts (**nextbsd-kext-development**).
