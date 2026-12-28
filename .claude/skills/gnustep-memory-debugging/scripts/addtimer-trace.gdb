# addtimer-trace.gdb - who schedules timers (NSTimer growth in the census).
# Breaks on -[NSRunLoop addTimer:forMode:] (delayed performs and
# scheduledTimer... all end there), prints a marker and 6 frames, continues.
#   sudo timeout 60 gdb -p <pid> -batch -x addtimer-trace.gdb > timer.out 2>&1 &
#   (two window open/close cycles, pointer moves, kill -INT the gdb)
#   grep -c '@@ addTimer' timer.out; grep -A6 '@@ addTimer' timer.out | grep '^#[1-5]' | sort | uniq -c | sort -rn
# The same timer added in 3 modes shows as 3 hits per reset.
set pagination off
set breakpoint pending on
break -[NSRunLoop addTimer:forMode:]
commands
silent
printf "@@ addTimer\n"
bt 6
continue
end
continue
