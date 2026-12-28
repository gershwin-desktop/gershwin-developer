# Object census of a process started with
# LD_PRELOAD=/System/Library/Libraries/libPRCensus.so PR_CENSUS_SOCKET=<stem>
# (socket is <stem>.<pid>). Run as the user owning the process.
#
#   census.py rate <socket> <seconds>     top growers over an interval
#   census.py snap <socket> <out.json>    save live counts per class
#   census.py diff <a.json> <b.json> [Class...]
import json
import socket
import sys
import time


def census(path):
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    s.connect(path)
    s.sendall(b"census\n")
    s.settimeout(8)
    data = b""
    while not data.endswith(b".\n"):
        chunk = s.recv(65536)
        if not chunk:
            sys.exit("census: connection closed before the end marker")
        data += chunk
    s.close()
    out = {}
    for line in data.decode().splitlines():
        if line and line != ".":
            live, peak, total, name = line.split(" ", 3)
            out[name] = int(live)
    return out


def report(a, b, track):
    print("live objects: %d -> %d (%+d)"
          % (sum(a.values()), sum(b.values()), sum(b.values()) - sum(a.values())))
    for d, n in sorted(((b[n] - a.get(n, 0), n) for n in b), reverse=True)[:16]:
        print("%-34s%+8d live=%d" % (n, d, b[n]))
    for n in track:
        print("TRACK %-22s %+d (live %d)" % (n, b.get(n, 0) - a.get(n, 0), b.get(n, 0)))


cmd = sys.argv[1] if len(sys.argv) > 1 else ""
if cmd == "rate":
    first = census(sys.argv[2])
    time.sleep(int(sys.argv[3]))
    report(first, census(sys.argv[2]), [])
elif cmd == "snap":
    with open(sys.argv[3], "w") as f:
        json.dump(census(sys.argv[2]), f)
elif cmd == "diff":
    with open(sys.argv[2]) as f:
        a = json.load(f)
    with open(sys.argv[3]) as f:
        b = json.load(f)
    report(a, b, sys.argv[4:])
else:
    sys.exit("usage: census.py rate|snap|diff ...")
