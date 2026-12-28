# who.py - gdb python: "who still points at this object?" Scans every
# writable heap/anonymous mapping of the attached process for the 8-byte
# value $target (aligned), and for each hit walks back up to 2 KB looking
# for an isa that resolves to an OBJC_CLASS symbol, i.e. the object whose
# ivar holds the pointer. A hit with no owner is usually a malloc'd buffer
# (a GSMutableArray/GSMutableDictionary storage block): run again with
# $target = the start of that buffer (x/48gx around the hit to find it) to
# get the collection, then again with the collection to get ITS owner.
# Loaded by who.gdb; set $target there. Needs sudo gdb, slot processes only.
import gdb
target = int(gdb.parse_and_eval("$target"))
inf = gdb.selected_inferior()
regions = []
for line in open("/proc/%d/maps" % inf.pid):
    parts = line.split()
    if parts[1].startswith("rw") and (len(parts) < 6 or parts[5] in ("[heap]",) or parts[5] == ""):
        a, b = [int(x, 16) for x in parts[0].split("-")]
        regions.append((a, b))
pat = target.to_bytes(8, "little")
hits = []
for a, b in regions:
    try:
        mem = bytes(inf.read_memory(a, b - a))
    except Exception:
        continue
    i = mem.find(pat)
    while i != -1:
        if i % 8 == 0:
            hits.append(a + i)
        i = mem.find(pat, i + 1)
print("@@ hits", len(hits))
def sym(addr):
    try:
        s = gdb.execute("info symbol 0x%x" % addr, to_string=True)
    except Exception:
        return None
    return None if s.startswith("No symbol") else s.strip()
for h in hits:
    owner = None
    for off in range(0, 2048, 8):
        c = h - off
        try:
            isa = int.from_bytes(bytes(inf.read_memory(c, 8)), "little")
        except Exception:
            break
        s = sym(isa)
        if s and "OBJC_CLASS" in s and "METACLASS" not in s:
            owner = "obj 0x%x +%d %s" % (c, off, s.split()[0])
            break
    print("@@ hit 0x%x -> %s" % (h, owner))
