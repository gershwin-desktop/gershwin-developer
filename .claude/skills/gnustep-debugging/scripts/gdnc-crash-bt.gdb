# gdnc-crash-bt.gdb - attach to a gdnc of an isolated test user, let it run
# until it dies, print the backtrace. SIGPIPE must pass silently or gdb stops
# on every write to a gone client.
#   sudo gdb -p <gdncpid> -batch -x gdnc-crash-bt.gdb > bt.txt 2>&1 &
# then flood it (poster). Count the nesting afterwards:
#   grep -c '^#' bt.txt; grep -c 'sendMessage:beforeDate:' bt.txt
# (an unpatched gdnc shows hundreds of nested sendMessage:beforeDate:)
# Never attach to the logged-in user's gdnc.
set pagination off
set confirm off
handle SIGPIPE nostop noprint pass
continue
bt 12
info frame
bt -8
kill
quit
