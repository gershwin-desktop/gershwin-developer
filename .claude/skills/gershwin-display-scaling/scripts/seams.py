#!/usr/bin/env python3
# seams.py PNG X Y W H - rows/columns inside the rect whose pixels are not all one color (hairlines in a blank area)
import sys
from PIL import Image
p,x,y,w,h=sys.argv[1],*map(int,sys.argv[2:6])
im=Image.open(p).convert('RGB').crop((x,y,x+w,y+h))
px=im.load(); W,H=im.size
base=px[W//2,H//2]
rows=[r for r in range(H) if any(px[c,r]!=base for c in range(0,W,3))]
cols=[c for c in range(W) if sum(1 for r in range(0,H,3) if px[c,r]!=base) > H//6]
print(f"base={base} seam_rows={len(rows)} {rows[:12]} seam_cols={len(cols)} {cols[:6]}")
