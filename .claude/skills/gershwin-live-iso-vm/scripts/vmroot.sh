#!/bin/sh
# Run the shell script given on stdin in the guest as root.
: "${VM_USER:?}" "${VM_PASS:?}"
S=$(cat)
quote() { printf %s "$1" | sed "s/'/'\\\\''/g"; }
export SSHPASS="$VM_PASS"
# The guest password reaches sudo on stdin, so it never shows in a process list.
printf '%s\n' "$VM_PASS" | sshpass -e ssh -o StrictHostKeyChecking=no \
  -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -p "${SSH_PORT:-2222}" \
  "$VM_USER"@127.0.0.1 "export LC_ALL=C; sudo -S -p '' sh -c '$(quote "$S")'"
