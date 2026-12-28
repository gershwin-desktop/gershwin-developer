# read-string-method.gdb - one-shot read of an NSString-returning method of a
# live object, then detach. Find the object address first (DriveUI tree
# column 9, or $rdi in a breakpoint), then replace VIEW_ADDRESS and the
# selector:
#   gdb -p PID -batch -x read-string-method.gdb
set pagination off
set confirm off
set $M = (void*(*)(void*,void*))objc_msgSend
set $S = (void*(*)(const char*))sel_registerName
set $view = (void*)VIEW_ADDRESS
set $str = $M($view, $S("SELECTOR"))
if $str == 0
printf "VALUE=NIL\n"
else
printf "VALUE=[%s]\n", (char*)$M($str, $S("UTF8String"))
end
detach
quit
