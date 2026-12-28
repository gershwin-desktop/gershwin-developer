#!/bin/sh
# usage: wlbench.sh <label> <ssh-target over Ethernet> <target WLAN address>
# Measures TCP connect time and 10 s of upload and download over the WLAN.
# Needs python3 and ssh here, nc on the target (which may lack python3).
if [ $# -ne 3 ]; then
	echo "usage: wlbench.sh <label> <ssh-target> <wlan-address>" >&2
	exit 2
fi
P=$3
export P
S="ssh -o LogLevel=ERROR $2"
echo "== $1 $(date +%T)"
python3 - <<'PY'
import os,socket,time,statistics
r=[]
for i in range(20):
    t=time.time()
    try:
        s=socket.create_connection((os.environ["P"],22),timeout=5); s.close(); r.append(round((time.time()-t)*1000))
    except Exception:
        r.append(-1)
    time.sleep(0.2)
print("connect ms:",r,"median",statistics.median(r))
PY
# upload to the target; nc needs a few seconds to start listening
$S 'nc -l 7000 > /dev/null' </dev/null & sleep 4
python3 - <<'PY'
import os,socket,time
s=socket.create_connection((os.environ["P"],7000),timeout=10)
buf=b"x"*65536; n=0; t=time.time()
try:
    while time.time()-t<10:
        s.sendall(buf); n+=len(buf)
except Exception as e:
    print("up err",e)
s.close(); dt=time.time()-t
print("upload: %d KB in %.1fs = %.1f KB/s"%(n/1024,dt,n/1024/dt))
PY
wait
# download from the target
$S 'dd if=/dev/zero bs=64k count=800 2>/dev/null | nc -l 7001' </dev/null & sleep 4
python3 - <<'PY'
import os,socket,time
s=socket.create_connection((os.environ["P"],7001),timeout=10); n=0; t=time.time()
s.settimeout(5)
try:
    while time.time()-t<10:
        d=s.recv(65536)
        if not d:
            break
        n+=len(d)
except Exception as e:
    print("down err",e)
dt=time.time()-t; s.close()
print("download: %d KB in %.1fs = %.1f KB/s"%(n/1024,dt,n/1024/dt))
PY
$S 'pkill -x nc' </dev/null; wait
