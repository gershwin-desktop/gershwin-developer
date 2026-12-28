# Copyright (c) 2026 Simon Peter
# SPDX-License-Identifier: BSD-2-Clause
#
# Asks a QEMU VNC server for a desktop size (RFB SetDesktopSize).  QEMU passes
# it to the console as UI info, which is what switches a second virtio-gpu
# head on ("connected") when no graphical client is attached.
import socket, struct, sys, time

host, port, w, h, hold = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), int(sys.argv[4]), float(sys.argv[5])
for _ in range(100):
    try:
        s = socket.create_connection((host, port), timeout=5)
        break
    except OSError:
        time.sleep(0.1)
else:
    sys.exit("no VNC server on %s:%d" % (host, port))

def recv(n):
    b = b""
    while len(b) < n:
        c = s.recv(n - len(b))
        if not c:
            raise SystemExit("connection closed")
        b += c
    return b

recv(12)
s.sendall(b"RFB 003.008\n")
n = recv(1)[0]
types = recv(n)
if 1 not in types:
    sys.exit("VNC server wants authentication: %r" % types)
s.sendall(b"\x01")
if struct.unpack(">I", recv(4))[0] != 0:
    sys.exit("security handshake failed")
s.sendall(b"\x01")                       # ClientInit, shared
sw, sh = struct.unpack(">HH", recv(4))
recv(16)
recv(struct.unpack(">I", recv(4))[0])
print("server desktop %dx%d" % (sw, sh))
# SetEncodings: raw, plus ExtendedDesktopSize (-308) and DesktopSize (-223).
encs = [0, -308, -223]
s.sendall(struct.pack(">BBH", 2, 0, len(encs)) + b"".join(struct.pack(">i", e) for e in encs))
s.sendall(struct.pack(">BBHHBB", 251, 0, w, h, 1, 0) + struct.pack(">IHHHHI", 0, 0, 0, w, h, 0))
print("asked for %dx%d" % (w, h))
time.sleep(hold)
