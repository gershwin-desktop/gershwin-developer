#!/bin/sh
# Run a command in the guest.   VM_USER=... VM_PASS=... ./vmssh.sh <command>
: "${VM_USER:?}" "${VM_PASS:?}"
export SSHPASS="$VM_PASS"
exec sshpass -e ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
  -o LogLevel=ERROR -p "${SSH_PORT:-2222}" "$VM_USER"@127.0.0.1 "$@" </dev/null
