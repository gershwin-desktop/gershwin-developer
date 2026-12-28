# Classify each captured frame (downscaled 64x36 gray+rgb) into black / bars(no signal) / gray / other.
import subprocess, sys, json
src = sys.argv[1]
w, h = 64, 36
p = subprocess.Popen(["ffprobe","-v","error","-select_streams","v","-show_entries","packet=pts_time","-of","csv=p=0",src],stdout=subprocess.PIPE,text=True)
pts = [float(x) for x in p.stdout.read().split() if x]
f = subprocess.Popen(["ffmpeg","-v","error","-i",src,"-vf","scale=%d:%d"%(w,h),"-f","rawvideo","-pix_fmt","rgb24","-fps_mode","passthrough","-"],stdout=subprocess.PIPE)
n = w*h*3; i = 0; prev = None; runstart = None
out = []
while True:
    b = f.stdout.read(n)
    if len(b) < n: break
    px = [(b[k],b[k+1],b[k+2]) for k in range(0,n,3)]
    lum = [(r*3+g*6+bb)/10 for r,g,bb in px]
    mean = sum(lum)/len(lum); mx = max(lum)
    sat = sum(max(c)-min(c) for c in px)/len(px)
    if mx < 25: c = "black"
    elif sat > 80: c = "bars"
    elif sat < 12 and max(lum)-min(lum) < 20: c = "flat%d" % int(mean)
    else: c = "content"
    t = pts[i] if i < len(pts) else -1
    out.append((t, c, round(mean,1)))
    i += 1
# compress into runs
runs = []
for t, c, m in out:
    key = c if not c.startswith("flat") else "flat"
    if runs and runs[-1][2] == key:
        runs[-1][1] = t; runs[-1][3] += 1
    else:
        runs.append([t, t, key, 1, c, m])
for r in runs:
    print("%.3f %.3f %-7s n=%d %s mean=%s" % tuple(r))
# gaps in frame timestamps
for a, b in zip(pts, pts[1:]):
    if b - a > 0.2: print("GAP %.3f -> %.3f (%.2fs)" % (a, b, b-a))
