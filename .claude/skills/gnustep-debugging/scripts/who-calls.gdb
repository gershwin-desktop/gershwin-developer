# who-calls.gdb - print a short backtrace every time a method runs, to find
# who changes state behind your back. Edit the break line for your method.
# Attach only to a test session (never a live desktop without asking):
#   timeout -s INT 20 gdb -p PID -batch -x who-calls.gdb > calls.txt
#   grep -c '@@' calls.txt; grep -A3 '@@' calls.txt | grep '^#1' | sort | uniq -c
# The SIGINT from timeout stops gdb, which detaches; nopass keeps it from
# reaching the app.
set pagination off
set confirm off
set breakpoint pending on
handle SIGINT stop print nopass
break -[<Class> <selector>]
commands
silent
printf "@@ hit\n"
bt 6
continue
end
continue
detach
quit
