# One-shot read of a running GNUstep app's state: attach, call getters through
# objc_msgSend, print, detach (the app stops for milliseconds only).
# Why: selection and pasteboard state must be read, not guessed from a
# screenshot or an exit code.
# Usage: replace VIEWADDR with the view's object_id address from
# "drive_ui get_full_tree" and the selector with the getter you need, then as
# the slot user, never on the live desktop:
#   timeout 20 sudo -u uitestN env DISPLAY=:N gdb -p PID -batch -x objc-oneshot-read.gdb
set pagination off
set confirm off
set $M1 = (void*(*)(void*,void*))objc_msgSend
set $M2 = (void*(*)(void*,void*,void*))objc_msgSend
set $S = (void*(*)(const char*))sel_registerName
set $C = (void*(*)(const char*))objc_getClass

# 1. A private getter of one view (TerminalView's selection as a string).
set $view = (void*)VIEWADDR
set $str = $M1($view, $S("_selectionAsString"))
if $str == 0
  printf "SELECTION=NIL\n"
else
  printf "SELECTION=[%s]\n", (char*)$M1($str, $S("UTF8String"))
end

# 2. What Copy really put on the general pasteboard.
set $pb = $M1($C("NSPasteboard"), $S("generalPasteboard"))
set $type = $M2($C("NSString"), $S("stringWithUTF8String:"), "NSStringPboardType")
set $s = $M2($pb, $S("stringForType:"), $type)
if $s == 0
  printf "PASTEBOARD=NIL\n"
else
  printf "PASTEBOARD=[%s]\n", (char*)$M1($s, $S("UTF8String"))
end
detach
quit
