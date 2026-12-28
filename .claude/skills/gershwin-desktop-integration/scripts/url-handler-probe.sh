#!/bin/sh
#
# Copyright (c) 2026 Simon Peter
#
# SPDX-License-Identifier: BSD-2-Clause
#
# url-handler-probe.sh - fake URL scheme handler: records its argv, one
# element per line, so a test can prove the URL arrived byte-for-byte as ONE
# argument (quotes, &, =, %20 intact) and that no shell re-split it.
#
# Usage in a test user's desktop entry:
#   Exec=/path/to/url-handler-probe.sh $HOME/received.txt %u
# Then open e.g. test://cb?code=a1&state=b=c&sp=%20y through the path under
# test (wopen <file>.webloc, xdg-open, ...) and compare $HOME/received.txt.
OUT=${1:?usage: url-handler-probe.sh <outfile> <args...>}
shift
: > "$OUT"
for a in "$@"; do
  printf 'argv: [%s]\n' "$a" >> "$OUT"
done
printf 'argc: %s\n' "$#" >> "$OUT"
