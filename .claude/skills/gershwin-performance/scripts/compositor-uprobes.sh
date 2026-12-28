#!/bin/sh
# Probes are placed by address because local ObjC method symbols have no plain
# name; this gives paint gaps, flushes and round trips per paint without a
# rebuild.
# Usage: sudo sh compositor-uprobes.sh <WindowManager binary actually running>
# Cleanup (leftover uprobes slow every process):
#   sudo perf probe -q -d 'probe_WindowManager:*'; sudo perf probe -q -d 'probe_libxcb:*'
WM=$1
[ -x "$WM" ] || { echo "usage: $0 <WindowManager binary>" >&2; exit 1; }
XCB=$(ldd "$WM" | awk '/libxcb\.so/{print $3}')
perf probe -q -d 'probe_WindowManager:*' 2>/dev/null
perf probe -q -d 'probe_libxcb:*' 2>/dev/null
for f in paintAll_ performRepair handleDamageNotify_area_ repairWindow_ addDamage_ \
         paintShadowForWindow_inRect_scaled_clipRegion_ \
         paintWindow_atX_atY_withClipRegion_presentedRect_; do
  a=$(nm "$WM" | grep " _i_URSCompositingManager__$f\$" | cut -d' ' -f1)
  perf probe -q -x "$WM" -a "d_$(echo $f | cut -d_ -f1)=0x$a" || echo "fail $f"
done
perf probe -q -x "$XCB" -a xcb_flush -a xcb_wait_for_reply
perf probe -l
