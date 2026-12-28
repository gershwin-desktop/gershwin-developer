# Hangs, serial console, WLAN measurement

## Before a test that may hang

- `sync`, and tell whoever can power-cycle the board.
- Stream the log over Ethernet: one ssh running
  `sudo syslog -w 0 -F '$(Time) $(Sender) $(Message)'`, one polling
  `dmesg | tail` plus driver counters every 0.25 s, both with
  `-o ServerAliveInterval=2`. It catches everything until the network dies.
- No netdump (cgem0 lacks debugnet) and no watchdog device, so a lockup never
  becomes a panic.
- NextBSD boots with `-M` in cmdline.txt (RB_MUTEMSGS, `kern.consmute=1`): NO
  kernel output reaches any console. Run `sudo sysctl kern.consmute=0` first or
  drop `-M`.

## Serial console (Pi 5)

- The console (uart0, PL011 at 0x7d001000, 115200 8N1) is the 3-pin JST debug
  connector.
- GPIO14/15 (header pins 8 TXD, 10 RXD, GND 6) is RP1's `serial@30000`; a
  stock kernel may lack a driver. With an RP1 UART driver it appears as a late
  console (`hw.uart.late_console=console`, /dev/cuau2); diagnostics
  `sysctl dev.gpio.2.pinmux`, `dev.uart.2.rp1_regs`.
- Never `dd if=/dev/mem` on RP1 MMIO: it resets the Pi.
- Host side: `stty -F /dev/ttyUSB0 115200 raw -echo -hupcl; cat /dev/ttyUSB0`
  (user needs the dialout group). Or the serlog.py script of **nextbsd-boot**.
- Testing a reader on the Pi over ssh: keep it in the FOREGROUND of the ssh
  that waits for data. A reader backgrounded in an exiting ssh dies with SIGHUP
  and looks like "RX receives nothing".

## Measuring WLAN only

- With Ethernet on the same subnet, the Pi answers everything over Ethernet
  (`route -n get <host>`). Force the reply path:
  `route add -host <client-ip> -interface wlan0`.
- That cuts ssh sessions already open over Ethernet: run it detached
  (`sudo sh -c "(sleep 2; route add ...) >/dev/null 2>&1 &"`), reconnect, and
  delete it the same way at the end. A reboot removes it.
- [../scripts/wlbench.sh](../scripts/wlbench.sh): give the remote `nc -l` about
  4 s to start, else "Connection refused". A base Pi has no python3; ping may
  be unusable on the client without cap_net_raw.
- UDP delivery: send N packets/s of 1000 bytes, count on the Pi with
  `sudo timeout 9 tcpdump -i wlan0 -n -q "udp port 7002" | wc -l` (FreeBSD
  `nc -u -l` fails with "connect: No route to host").
- Firmware console: `sysctl -n dev.brcmfmac.0.fwcon` (AMPDU timeouts = radio
  loss).
