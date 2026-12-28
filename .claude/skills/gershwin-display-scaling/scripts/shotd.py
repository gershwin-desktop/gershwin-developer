# Copyright (c) 2026 Simon Peter
# SPDX-License-Identifier: BSD-2-Clause
#
# Host side of the VM test: when the guest creates ev/req-NAME, dump what
# each virtio-gpu head scans out (the picture the panel would show, after
# the RandR transform) to ev/out/NAME-headN.ppm and answer with ev/ack-NAME.
import os, socket, sys, time

ev, mon, pidfile = sys.argv[1], sys.argv[2], sys.argv[3]

def hmp(cmd):
    s = socket.socket(socket.AF_UNIX)
    s.connect(mon)
    s.settimeout(5)
    time.sleep(0.2)
    s.recv(65536)
    s.sendall((cmd + "\n").encode())
    time.sleep(1.0)
    try:
        out = s.recv(65536).decode(errors="replace")
    except socket.timeout:
        out = ""
    s.close()
    return out

def alive():
    try:
        pid = int(open(pidfile).read())
        os.kill(pid, 0)
        return True
    except Exception:
        return False

for _ in range(100):
    if alive():
        break
    time.sleep(0.1)
while alive():
    for f in sorted(os.listdir(ev)):
        if f.startswith("req-"):
            name = f[4:]
            os.unlink(os.path.join(ev, f))
            for head in (0, 1):
                out = hmp("screendump %s/out/%s-head%d.ppm gpu0 %d" % (ev, name, head, head))
                print(name, head, out.strip().splitlines()[-1:] if out else "", flush=True)
            open(os.path.join(ev, "ack-" + name), "w").close()
    time.sleep(0.2)
