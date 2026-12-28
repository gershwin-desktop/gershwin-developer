#!/bin/sh
# Copyright (c) 2026 Simon Peter
# SPDX-License-Identifier: BSD-2-Clause
#
# Measure what loading a set of shared libraries costs before main() runs:
# links an empty main() against them and times exec-to-exit. This includes
# mapping, relocation, symbol lookup, initializers (ObjC class/selector
# registration) and teardown - everything LD_DEBUG=statistics leaves out.
#
# usage: load-cost.sh OUTDIR lib1 [lib2 ...]   (paths or -lfoo / -l:libfoo.so.N)
# prints: libs=<transitive count> <microseconds per run>
# Needs GNU date (%N). GNUSTEP_LIBS overrides the library directory.
set -e
out=$1; shift
mkdir -p "$out"
printf 'int main(void){return 0;}\n' > "$out/nop.c"
G=${GNUSTEP_LIBS:-$(gnustep-config --variable=GNUSTEP_SYSTEM_LIBRARIES)}
cc -O2 -o "$out/nop" "$out/nop.c" -L"$G" -Wl,-rpath,"$G" -Wl,--no-as-needed "$@"
unset LD_PRELOAD
"$out/nop"
n=40
s=$(date +%s%N)
i=0; while [ $i -lt $n ]; do "$out/nop"; i=$((i+1)); done
e=$(date +%s%N)
echo "libs=$(ldd "$out/nop" | wc -l) $(( (e-s)/(n*1000) )) us"
