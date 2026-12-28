#!/bin/sh
# Classify swizzle targets of a RUNNING GNUstep app as own / inherited / absent.
#
# Usage: swizzle-audit.sh <pid> <list-file> [gdb-script-out]
#
# List file: one site per line, "Class selector isClassMethod(0|1)", e.g.
#   NSButton keyDown: 0
#   NSMenuPanel setFrameOrigin: 0
#   GSStandardWindowDecorationView offsets::::forStyleMask: 1
#
# Output per line: "<Class> <selector> own=<Method> super=<Method>" plus the
# symbol of the installed IMP.  own == super means the method is INHERITED and
# any method_exchangeImplementations/method_setImplementation on it patches the
# superclass for every class in the process.  Both (nil) means the selector does
# not exist, so the swizzle is dead code.
#
# Attach only to an app in an isolated uitest session - gdb inferior calls have
# crashed Workspace on the user's own :0 display.

set -e

PID=$1
LIST=$2
OUT=${3:-/tmp/swizzle-audit.gdb}

if [ -z "$PID" ] || [ -z "$LIST" ] || [ ! -f "$LIST" ]; then
  echo "usage: $0 <pid> <list-file> [gdb-script-out]" >&2
  exit 2
fi
if [ ! -d "/proc/$PID" ]; then
  echo "$0: no process $PID" >&2
  exit 2
fi

GETCLS='((void*(*)(const char*))objc_getClass)'
GETSEL='((void*(*)(const char*))sel_registerName)'
GETMETA='((void*(*)(void*))object_getClass)'
GETSUPER='((void*(*)(void*))class_getSuperclass)'
GETM='((void*(*)(void*,void*))class_getInstanceMethod)'
GETIMP='((void*(*)(void*))method_getImplementation)'

{
  printf '%s\n' "set pagination off"
  printf '%s\n' "set confirm off"
  while read -r cls sel meta; do
    [ -z "$cls" ] && continue
    case "$cls" in \#*) continue ;; esac

    C="$GETCLS(\"$cls\")"
    # A class method lives on the metaclass; class_getInstanceMethod on the
    # metaclass is the same lookup class_getClassMethod does.
    [ "$meta" = "1" ] && C="$GETMETA($C)"
    S="$GETSEL(\"$sel\")"

    # printf, not echo: a POSIX sh echo expands the \n of the gdb format string
    # and leaves gdb with an unterminated string.
    printf '%s\n' "printf \"%s %s own=%p super=%p\\n\", \"$cls\", \"$sel\", $GETM($C,$S), ($GETSUPER($C) ? $GETM($GETSUPER($C),$S) : 0)"
    printf '%s\n' "info symbol (long)$GETIMP($GETM($C,$S))"
  done < "$LIST"
} > "$OUT"

sudo gdb -q -batch -p "$PID" -x "$OUT" 2>&1 | grep -E "own=| in section "
