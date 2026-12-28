# Network

Wiki: Wireless-Networking, Network-Configuration. Tool source:
nextbsd-userland `src/WLAN`. Gershwin code, in gershwin-components:
`Network/NextBSDNetworkBackend.m`, `NextBSDNetworkText.m` (parsers and
tests), `network-change.c` (helper). The Network pane and the WLAN menu extra
use this backend, not `BSDBackend`.

## Components

- `wland`: 802.11 daemon. Clones the VAP (`ifconfig wlan0 create wlandev
  <dev>`), drives a stock `wpa_supplicant` over its control socket, publishes
  `State:/Network/...` AirPort keys.
- `wlan` (`/usr/sbin/wlan`): `list`, `scan`, `status`, `connect`,
  `disconnect`.
- `ipconfigd` (`com.apple.IPConfiguration.plist`): DHCP/IP. DHCP on WLAN waits
  for wland's AirPort keys so it never runs on an unauthenticated port.
- FreeBSD tools (`ifconfig`, `wpa_cli`, `sysctl`, `netstat`, `route`) exist.

## WLAN, no root needed (admin user)

- `wlan scan [if]`, `wlan status [if]`,
  `wlan connect -w <ssid> <psk> <if>`. `-w` waits up to 60 s for the 4-way
  handshake; exit 2 = wrong passphrase, 3 = not in range.
- Open network: pass `""` as psk to keep the interface in its argument place.
- 802.1X: `--eap peap|ttls|tls --user <name>` (password on stdin).
- `wlan disconnect` also stops autojoin.
- Remembered networks (with PSKs, key `KnownNetworks`) are in root-only
  `/Local/Library/Preferences/SystemConfiguration/org.nextbsd.wland.plist` or
  `preferences.plist` in the same directory (verify which on the target).
  There is no "forget" command. Copy a key between machines by piping, never
  print it.
- `wlan scan` columns are padded in bytes: parse from the right (security,
  channel, rssi, optional `*` bar, BSSID). Concurrent scans fail with
  "Internal error": keep the last list.
- No WLAN power off: wland brings an interface taken down with `ifconfig down`
  up again within seconds. Hide "Turn WLAN Off" in UI.

## State without root (one scutil run)

`printf 'show <key>\n...' | scutil`. Keys:

- `State:/Network/Global/IPv4` (PrimaryInterface, PrimaryService)
- `State:/Network/Service/<id>/IPv4` and `/DNS`
- `State:/Network/Interface/<if>/IPv4` (link-local fallback appears only here)
- `State:/Network/Interface/<if>/AirPort` (Authenticated is TRUE only when
  keyed; SSID, BSSID, RSSI, Security)

`list <pattern>` prints `subKey [n] = ...` or `no keys.`; a missing key prints
`No such key`.

## Configuration

- Read services from
  `/Local/Library/Preferences/SystemConfiguration/preferences.plist`
  (world-readable XML: CurrentSet, ServiceOrder, `__INACTIVE__`). Configd's
  `Setup:` keys omit disabled services.
- Changes need root (`sudo -A`):
  - `scutil --prefs`: `d.init`, `d.add ConfigMethod Manual`,
    `d.add Addresses * <x>`, `set /NetworkServices/<id>/IPv4`, `commit`,
    `apply`, `quit`.
  - `scutil --net`: `select service <id>`, `disable service` /
    `enable service`.
  - Both exit 0 on failure and print `Failed!`: check the output.
- `scutil --renew <if>` needs no root.
- Known bug (nextbsd/nextbsd#949, check status): `ConfigMethod Manual` on a
  WLAN service is ignored and DHCP keeps running. On Ethernet it applies at
  once.

## Live updates

`com.apple.system.config.network_change` fires on address changes, not on link
up/down or AirPort changes: poll the AirPort state too. Read the notification
in a helper process (see [power-and-notify.md](power-and-notify.md)).

## Hotspot and safe testing

- Raspberry Pi onboard WLAN (brcmfmac) is station only (`ifconfig wlan0 list
  caps` shows no HOSTAP); NextBSD has no DHCP server and wland no AP mode: no
  hotspot there.
- Test a join safely: ssh over Ethernet, join over WLAN. A way back in is the
  WLAN link-local address from a host on the same access point.
