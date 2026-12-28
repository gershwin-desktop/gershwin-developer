# Test WLAN with virtual radios (Linux, NetworkManager)

Never take down the host's own network connection (it may carry your session) and never type someone's real WLAN password; make up test credentials. Ask before changing the host's network.

```sh
sudo modprobe mac80211_hwsim radios=2        # two virtual radios; check names with: iw dev
iw list                                      # "Supported interface modes" must include AP
# ... the code under test creates its hotspot on the first virtual radio ...
sudo nmcli dev w rescan ifname <radio2>	# "w": the wireless subcommand, abbreviated
sudo nmcli dev w connect <ssid> password <pw> ifname <radio2>    # gets 10.42.0.x
sudo nmcli connection delete <ssid>; sudo nmcli connection delete Hotspot
sudo modprobe -r mac80211_hwsim
```

- hwsim radios only hear each other: no real device can join.
- Code choosing a radio must prefer an unconnected AP-capable one, or testing drops the real connection.
- NetworkManager shared mode (hotspot) needs dnsmasq (Debian package dnsmasq-base); without it activation fails with "IP configuration could not be reserved". Gershwin installs it on demand through OnDemand.
- `nmcli connection add` and `hotspot` may need root ("Insufficient privileges"): use sudo.
