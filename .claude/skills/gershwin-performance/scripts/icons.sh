#!/bin/sh
# usage: DISPLAY=:N icons.sh   (needs gawk and the built ./xres next to it)
# Sum the _NET_WM_ICON bytes the X server holds (first image of each property),
# per owning client (XRes base id -> process name). XRes itself does not count
# properties.
T=$(mktemp)
"$(dirname "$0")/xres" | awk '{print $3, $6}' > "$T"
for w in $(xwininfo -root -tree | grep -oE "^ +0x[0-9a-f]+"); do
  s=$(xprop -id "$w" -notype 32c _NET_WM_ICON 2>/dev/null | head -c 100 | grep -oE "= [0-9]+, [0-9]+")
  [ -n "$s" ] && echo "$w $s"
done | gawk -v cf="$T" 'BEGIN{while ((getline l < cf) > 0) {split(l,a," "); name[a[1]]=a[2]}}
  {id=strtonum($1); base=sprintf("0x%08x", and(id, compl(0x1fffff))); gsub(",","",$3); b=$3*$4*4; t+=b; n++; c[name[base]]+=b; k[name[base]]++}
  END{for (x in c) printf "%-16s %3d windows %6.1f MB\n", x, k[x], c[x]/1048576; printf "TOTAL %d windows %.1f MB\n", n, t/1048576}'
rm -f "$T"
