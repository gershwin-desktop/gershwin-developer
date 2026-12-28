# Bluetooth and camera

## bluetoothd

- `bluetoothd` (launchd `org.nextbsd.bluetoothd`, Mach service
  `org.nextbsd.bluetooth`, log `/var/log/bluetoothd.stderr`) is the only
  userland; there is no hccontrol/hcsecd. On a Raspberry Pi the onboard chip
  is netgraph node `btuart1` on `uart1`, firmware patched from
  BroadcomFMAC.kext.
- `bluetooth(8)`, no sudo: `status`, `list`, `scan -t N`,
  `pair <addr> --no-prompt` then `confirm`, `connect`, `disconnect`,
  `device <addr>`.
- State in scutil: `State:/Bluetooth/Adapter/<node>`,
  `State:/Bluetooth/Device/<aa-bb-...>[/Audio]`. A connected A2DP device gets
  `/dev/dsp.bt0`, which audiod uses.
- Battery levels exist only for LE devices with the Battery Service (HOGP) and
  hands-free headsets (+IPHONEACCEV), only while connected, shown by `status`
  and `device`. A2DP-only speakers report none.
- `bluetooth device <addr>` knows only paired devices ("no such device" for
  scan results). LE random addresses carry a `/random` suffix. Names may
  contain UTF-8 no-break spaces; columns are padded in bytes.
- Gershwin: `gershwin-components/Bluetooth` (pane,
  `NextBSDBluetoothBackend.m`), `Libraries/BluetoothBackend`,
  `Menu/MenuExtras/BluetoothExtra`.

## camerad

- `camerad` (Mach service `org.nextbsd.camerad`) owns UVC cameras. Clients use
  libCameraClient (`bootstrap_look_up` via liblaunch, frames as memfds over a
  Unix socket). CLI check: `camerad-test grab`.
- GStreamer plugin `libgstcamerad.so` (`camerasrc`, `cameradeviceprovider`)
  comes from nextbsd-webkit-support.
- In the WebKit browser (apps-browser), getUserMedia capture and the device
  provider run in `WPEWebProcess`, not in the GNUstep UI process (which still
  maps libgstreamer).
- `sudo -E gmake install` of apps-browser replaces the whole
  `Resources/WebKit`: a hand-installed plugin is gone afterwards.
- Open a local test page in the running browser: `gopen -a Browser file.html`.
- Pi 500: camera streaming can reset the dwc3 controller or disable the port
  (`snps_dwc3_fdt0: Resetting controller`, `uhub_explore: illegal enable
  change`), independent of the plugin (nextbsd/nextbsd#946). Replug afterwards.
