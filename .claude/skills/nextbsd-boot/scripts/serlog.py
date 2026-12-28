import sys, time, os, termios, select
fd = os.open(sys.argv[1], os.O_RDONLY | os.O_NOCTTY)
a = termios.tcgetattr(fd)
a[0] = 0; a[1] = 0; a[2] = termios.CS8 | termios.CREAD | termios.CLOCAL; a[3] = 0
a[4] = a[5] = termios.B115200
a[6][termios.VMIN] = 1; a[6][termios.VTIME] = 0
termios.tcsetattr(fd, termios.TCSANOW, a)
end = time.time() + float(sys.argv[3])
buf = b""
with open(sys.argv[2], "w") as out:
    while time.time() < end:
        if not select.select([fd], [], [], 0.5)[0]:
            continue
        d = os.read(fd, 4096)
        buf += d
        while b"\n" in buf:
            l, buf = buf.split(b"\n", 1)
            out.write("%.3f %s\n" % (time.time(), l.decode("ascii", "replace").rstrip("\r")))
            out.flush()
