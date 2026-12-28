#!/bin/sh
# gdncq.sh <user> - show gdnc's non-empty Unix socket queues and which
# non-GNUstep processes (sleep, sh, avahi-..., any shortcut command) hold the
# peer end of a gdnc socket. A non-zero Send-Q towards a peer that never
# reads is the stall; the holder is usually a child that inherited the fd.
# Run with sudo (ss -p needs it to see other users' sockets).
U=${1:?usage: sudo sh gdncq.sh <user>}
G=$(pgrep -u "$U" -x gdnc)
echo "gdnc=$G nonzero queues (Recv-Q Send-Q local inode peer inode users):"
ss -xp | grep "pid=$G," | awk '$3>0 || $4>0 {print $3, $4, $5, $6, $7, $8}'
echo "peer holders of gdnc sockets that are not GNUstep apps:"
ss -xp | grep "pid=$G," | awk '{print $8}' | while read ino; do
  ss -xp | grep -w "$ino" | grep -v "pid=$G," | grep -o 'users:.*' | cut -c1-100
done | grep -vE '"(Workspace|Menu|WindowManager|gpbs|ddbd|Dock|DockWM|fswatcher)"' | sort | uniq -c
