#!/bin/sh
# usage: pss-breakdown.sh <user> [process...]  (Linux smaps)
# PSS split into heap, anonymous, SysV shm and files.
U=${1:?usage: pss-breakdown.sh <user> [process...]}; shift
[ $# -gt 0 ] || set -- WindowManager Menu Workspace
for p in "$@"; do pid=$(pgrep -u "$U" -x "$p" | head -1); [ -z "$pid" ] && continue
sudo awk -v n="$p" -v pid="$pid" '/^[0-9a-f]+-/{p=$6; if(p=="")p="anon"; else if(p!="[heap]" && p!~/SYSV/) p="file"} /^Pss:/{r[p]+=$2; t+=$2} END{printf "%-14s %6d PSS %6.1f | heap %6.1f anon %5.1f sysv %5.1f file %5.1f MB\n", n, pid, t/1024, r["[heap]"]/1024, r["anon"]/1024, r["/SYSV00000000"]/1024, r["file"]/1024}' "/proc/$pid/smaps"
done
