# System log (ASL) and daemon logs

- syslogd is Darwin's; the log is the binary ASL store `/var/log/asl/*.asl`
  (0600 root). As a normal user `syslog` prints only "NOTE: Most system logs
  have moved..." and no messages: run it as root. `/var/log/system.log` is a
  partial text copy (root:www 0640) with 1 s resolution.
- `syslog -F raw` prints `[Key Value]` fields (Time, TimeNanoSec, Level 0-7,
  PID, Sender, Facility, Message; `]`, `[`, `\` escaped with `\`).
- `syslog -w N` prints the last N and follows; `-w 0` only follows. Custom
  format: `syslog -F '$(Sender)|$((Level)(str))|$(Message)'`.
- Time window: `syslog -F '$(Time) $(Sender)[$(PID)]: $(Message)' -k Time ge
  <epoch> -k Time lt <epoch>`; correlate with `last reboot shutdown`.
- Count noisy senders live, not from a stored query (some senders, UID -2,
  show up with `-w` only):

  ```sh
  sudo timeout 20 syslog -F '$(Sender) $(Message)' -w 0 | sed -E 's/[0-9]+/N/g' | sort | uniq -c | sort -rn | head
  ```

- launchd daemons write `/var/log/<name>.stderr` (StandardErrorPath); launchd
  logs to `/var/log/com.apple.launchd/`; per-user launchd messages go to
  `system.log` (`com.apple.launchd.peruser.<uid>`). Gershwin's Console.app
  reads all of these (ASLLogSource).
- Log noise from the base system, not Gershwin (verify it is still so):
  unknown plist keys EnablePressuredExit/PublishesEvents in the aslmanager,
  notifyd and syslogd plists; per-user launchd "disappeared out from under
  us"; sshd pam_launchd_probe timeouts; ipconfigd SCNetworkReachability
  EAGAIN; kernel nd6_dad_timer and brcmfmac vap_transmit.
- A flood of DNSServiceRefSockFD NULL messages is a libs-base NSNetService
  bug: see `Library/Patches/libs-base/` in gershwin-developer.
