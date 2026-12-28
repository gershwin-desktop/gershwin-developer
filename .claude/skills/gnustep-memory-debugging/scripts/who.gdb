# who.gdb - find every reference to one leaked object (see who.py).
# Set $target to the object's address (from watch-retaincount.gdb's
# "@@ FRAME" line or a census/dprintf), put who.py next to this file, then:
#   sudo timeout 120 gdb -p <pid> -batch -x who.gdb 2>&1 | grep '@@'
# Class of any pointer: info symbol *(void**)0xADDR
# Dump a buffer around a hit: x/48gx 0xADDR
set pagination off
set $target = 0x0
source who.py
detach
