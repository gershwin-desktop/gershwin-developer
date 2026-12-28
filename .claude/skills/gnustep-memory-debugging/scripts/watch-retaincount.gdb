# watch-retaincount.gdb - hardware watchpoint on the retain count of the
# FIRST object created by a given init, printing every change with a
# backtrace. Feed the output to agg.py to get the net +/- per caller: the
# caller left at +1 after the object should be gone is the holder.
#
# The retain count lives in the word before the object:
#   *(unsigned long *)((char *)obj - 8) = 0x8000000000000000 | (rc - 1)
# Method symbols are local and mangled: find the exact name with
#   nm <binary> | grep -i 'XCBFrame.*initWithClient'
# (the -[Class sel:] form did not hit for this init). Adjust the break line.
#
#   sudo timeout 60 gdb -p <pid> -batch -x watch-retaincount.gdb > watch.out 2>&1 &
#   (open and close ONE window, move the pointer, then kill -INT the gdb)
#   python3 agg.py watch.out
# Never wrap a gdb attached to a live desktop app in timeout; slots only.
set pagination off
set breakpoint pending on
set $armed = 0
break _i_XCBFrame__initWithClientWindow_withConnection_withXcbWindow_withRect_
commands
silent
if $armed == 0
  set $armed = 1
  set $f = (void *)self
  printf "@@ FRAME %p\n", $f
  watch -l *(unsigned long *)((char *)$f - 8)
  commands
  silent
  printf "@@ rc %lu\n", (*(unsigned long *)((char *)$f - 8)) & 0xffffffff
  bt 9
  continue
  end
end
continue
end
continue
