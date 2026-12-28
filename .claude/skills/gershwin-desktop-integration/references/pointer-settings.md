# Pointer settings (libMouseBackend, xinput/libinput)

## Pitfalls

- Look properties up by exact name `"libinput " + name`. A substring match on "Accel Speed" also hits the read-only "libinput Accel Speed Default" twin and reports the default, not the current value.
- Multi-value properties need all values in one `xinput set-prop` (`-setProperty:onDevice:values:`).
- Settings are per device class (mouse, touchpad, trackpoint); mouse speed must not drive the touchpad, which ignores speed under the custom profile anyway.
- "Accel Profile Enabled" is three flags [adaptive, flat, custom]: System `1 0 0`, Flat `0 1 0`, Custom `0 0 1`.
- Tap button mapping is "libinput Tapping Button Mapping Enabled"; reader and writer must use the same name.

## Acceleration curve

- Profile System / Flat / Custom, stored as `curveProfile` (`system`, `flat`, `custom`) plus `curve*` parameter keys (precision, start, end, fast; in mm/s, edited with sliders and a draggable `CurveView`) per device class; re-applied at login. Trackpoints get no curve: libinput scales their motion before any profile.
- Custom: write "libinput Accel Custom Motion Points" and "libinput Accel Custom Motion Step" first, then enable the custom flag, so it never runs on stale points.
- libinput takes the curve in raw device units. For touchpads X does not expose the resolution: take the evdev path from the "Device Node" property (value arrives double-quoted, trim before `open()`), then `ioctl(fd, EVIOCGABS(ABS_X), &abs)`; `abs.resolution` is units per mm. `<linux/input.h>` on Linux, `<dev/evdev/input.h>` on FreeBSD; 0 elsewhere or on failure, and Custom is then refused. Read it off the main thread. Mice use a constant.
