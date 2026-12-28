#!/bin/sh
# Paint gaps come from the probes; the 30 fps capture only shows gross stalls.
# Needs: isolated slot :N with the WM under test, a scrollable window under the
# pointer position, probes from compositor-uprobes.sh. Never use :0.
# Usage: sudo sh scroll-burst-measure.sh <N> <tag> <wm pid> <outdir> [x y]
N=$1; TAG=$2; PID=$3; OUT=$4/$TAG; X=${5:-800}; Y=${6:-600}
[ -n "$4" ] && [ "$N" != 0 ] || { echo "usage: $0 <N> <tag> <pid> <outdir> [x y]" >&2; exit 1; }
mkdir -p "$OUT"
DISPLAY=:$N xdotool mousemove "$X" "$Y" key ctrl+Home
sleep 1.5
# scroll-burst-analyze.py expects a 1400x800 capture.
ffmpeg -loglevel error -y -f x11grab -framerate 30 -video_size 1400x800 -i ":$N+100,180" \
  -t 4 -c:v rawvideo -pix_fmt gray -f rawvideo "$OUT/cap.gray" &
FF=$!
perf record -q -o "$OUT/perf.data" -p "$PID" \
  -e 'probe_WindowManager:*' -e 'probe_libxcb:*' \
  -e syscalls:sys_enter_writev -e syscalls:sys_enter_poll -e syscalls:sys_enter_recvmsg \
  -- sleep 3.5 &
PR=$!
sleep 0.3
DISPLAY=:$N xdotool click --repeat 200 --delay 10 5
wait $PR
wait $FF
perf script -i "$OUT/perf.data" -F time,event,trace > "$OUT/events.txt" 2>/dev/null
chmod -R a+r "$OUT"
echo "analyze: python3 -I scroll-burst-analyze.py $OUT"
