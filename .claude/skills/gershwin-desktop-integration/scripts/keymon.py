#!/usr/bin/env python3
# LINUX ONLY (evdev, sysfs backlight, amixer, rfkill).
#
# Logs presses of the hardware keys (volume, mute, mic mute, brightness,
# radio, power) as the kernel and as X report them, plus every change of the
# state they should affect, so each press can be matched to its effect.
# Ordinary typing is never logged.
#
# Usage: DISPLAY=<display> python3 keymon.py [seconds]   (needs group "input")
import os, select, struct, subprocess, sys, time

if not os.environ.get("DISPLAY"):
    sys.exit("keymon: set DISPLAY to the X display to watch")

def key_devices():
    """Input devices that can send one of KEYS, as {event number: name}."""
    devs, name, handlers, keybits = {}, None, None, None
    for line in open("/proc/bus/input/devices").read().splitlines() + [""]:
        if line.startswith("N: Name="):
            name = line.split("=", 1)[1].strip('"')
        elif line.startswith("H: Handlers="):
            handlers = line
        elif line.startswith("B: KEY="):
            words = line.split("=", 1)[1].split()
            keybits = int("".join(w.rjust(16, "0") for w in words), 16)
        elif line == "" and name and handlers:
            ev = [h for h in handlers.split("=", 1)[1].split() if h.startswith("event")]
            if ev and keybits and any(keybits >> k & 1 for k in KEYS):
                devs[int(ev[0][5:])] = name
            name, handlers, keybits = None, None, None
    return devs

KEYS = {113: "MUTE", 114: "VOLDOWN", 115: "VOLUP", 224: "BRIGHTDOWN",
        225: "BRIGHTUP", 247: "RFKILL", 238: "WLAN", 248: "MICMUTE",
        227: "SWITCHVIDEO", 116: "POWER", 190: "F20(micmute)"}
# Only the special keys are logged; ordinary typing must never be recorded.
XKEYS = {"121", "122", "123", "198", "232", "233", "235", "246", "255", "179"}
FMT = "llHHi"
SZ = struct.calcsize(FMT)
DURATION = float(sys.argv[1]) if len(sys.argv) > 1 else 150

def sh(cmd):
    try:
        return subprocess.run(cmd, shell=True, capture_output=True, text=True, timeout=3).stdout.strip()
    except Exception as e:
        return "ERR %s" % e

def state():
    b = sh("cat /sys/class/backlight/*/brightness | head -1")
    master = sh("amixer get Master | tail -1 | grep -oE '[0-9]+%|\\[o[nf]+\\]' | tr '\\n' ' '")
    cap = sh("amixer get Capture | grep -o '\\[o[nf]*\\]' | head -1")
    rf = sh("rfkill list | grep -c 'Soft blocked: yes'")
    return "bright=%s master=%s capture=%s softblocked=%s" % (b, master, cap, rf)

fds = {}
for n, name in key_devices().items():
    fds[os.open("/dev/input/event%d" % n, os.O_RDONLY | os.O_NONBLOCK)] = name

xin = subprocess.Popen(["xinput", "test-xi2", "--root"], stdout=subprocess.PIPE, text=True, bufsize=1)
os.set_blocking(xin.stdout.fileno(), False)

last = state()
print(time.strftime("%H:%M:%S"), "START", last, flush=True)
end = time.time() + DURATION
xbuf = ""
last_raw = None
while time.time() < end:
    r, _, _ = select.select(list(fds) + [xin.stdout.fileno()], [], [], 0.1)
    now = state()
    if now != last:
        print(time.strftime("%H:%M:%S"), "   STATE", now, flush=True)
        last = now
    for fd in r:
        if fd == xin.stdout.fileno():
            chunk = xin.stdout.read() or ""
            xbuf += chunk
            while "\n\n" in xbuf:
                ev, xbuf = xbuf.split("\n\n", 1)
                det = [l for l in ev.splitlines() if "detail:" in l]
                if "(RawKeyPress)" in ev and det and det[0].split()[-1] in XKEYS:
                    print(time.strftime("%H:%M:%S"), "X RawKeyPress", det[0].strip() if det else "", flush=True)
            continue
        data = os.read(fd, SZ * 64)
        for i in range(0, len(data), SZ):
            sec, usec, typ, code, val = struct.unpack(FMT, data[i:i + SZ])
            if typ == 1 and val == 1 and code in KEYS:
                print(time.strftime("%H:%M:%S"), "EVDEV", fds[fd], code, KEYS.get(code, "?"), flush=True)
xin.terminate()
print(time.strftime("%H:%M:%S"), "END", state(), flush=True)
