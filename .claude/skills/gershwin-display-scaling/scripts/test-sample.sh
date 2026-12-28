# Example test.sh: set WT to the worktree under test.
# Inside the VM (root, private Xorg :5 on virtio-gpu, modesetting driver).
WT=${WT:-/path/to/worktree}   # build under test, visible in the guest through the host root
PANEPROBE=${PANEPROBE:-$WT/paneprobe}   # a tool hosting the prefPane bundle
DL="$WT/Display/Tests/Live/obj/display-live"
DC="$WT/DisplayConfig/obj/displayconfig"
. /System/Library/Makefiles/GNUstep.sh
export HOME=/root
shot() { touch /mnt/ev/req-$1; for i in $(seq 1 100); do [ -e /mnt/ev/ack-$1 ] && break; sleep 0.1; done; rm -f /mnt/ev/ack-$1; xwd -root -silent > $L/$1-root.xwd; }
step() { echo; echo "=== $*"; }
geom() { xrandr | grep " connected" ; xrandr | head -1; xrandr --verbose | grep -A2 "Transform" | grep -v filter | head -6; }

step baseline; geom
# A grid the size of the whole screen as the root background, so the head
# dumps show which part of the screen each panel scans out and how scaled.
mkgrid() { convert -size ${1}x${2} xc:white -fill none -stroke black -strokewidth 4 \
  -draw "$(awk -v w=$1 -v h=$2 'BEGIN{for(x=0;x<=w;x+=256)printf "line %d,0 %d,%d ",x,x,h; for(y=0;y<=h;y+=256)printf "line 0,%d %d,%d ",y,w,y}')" \
  -fill red -stroke none -pointsize 96 -draw "text 40,140 '${1}x${2}'" /tmp/grid.png; display -window root /tmp/grid.png; }

step "dump"; $DL dump
step "looks-like list Virtual-1 at GSScaleFactor 2"; $DL looks-like Virtual-1 -GSScaleFactor 2
step "looks-like list Virtual-2 at GSScaleFactor 2"; $DL looks-like Virtual-2 -GSScaleFactor 2
mkgrid 5760 2160; shot default

step "Virtual-1 looks like 2560x1440"; $DL looks-like Virtual-1 2560x1440 -GSScaleFactor 2; echo rc=$?
geom; $DL looks-like Virtual-1 -GSScaleFactor 2
mkgrid 7040 2880; shot v1-2560

step "pointer at the edges"
for p in "5119 500" "5125 500" "7039 1079" "6500 2500" "7100 100"; do xdotool mousemove $p; echo "asked $p -> $(xdotool getmouselocation)"; done

step "displayconfig save, lose the transform, displayconfig apply"
$DC save; echo save rc=$?
xrandr --output Virtual-1 --transform none --output Virtual-2 --pos 3840x0 --fb 5760x2160; geom
$DC apply; echo apply rc=$?; geom
$DC apply; echo "second apply rc=$? (must change nothing)"

step "Virtual-1 looks like 2194x1234 (odd step)"; $DL looks-like Virtual-1 2194x1234 -GSScaleFactor 2; echo rc=$?; geom

step "Virtual-2 looks like 1920x1080 (transform 2) while Virtual-1 is 2194x1234"
$DL looks-like Virtual-2 1920x1080 -GSScaleFactor 2; echo rc=$?; geom
mkgrid $(xrandr | head -1 | sed 's/.*current \([0-9]*\) x \([0-9]*\).*/\1 \2/'); shot both-scaled

step "back to default"; $DL looks-like Virtual-1 1920x1080 -GSScaleFactor 2; $DL looks-like Virtual-2 960x540 -GSScaleFactor 2; geom

step "pane"
$DL looks-like Virtual-1 2560x1440 -GSScaleFactor 2 >/dev/null
xsetroot -solid gray
export PANEPROBE_BUNDLE=$WT/Display/Display.prefPane
$PANEPROBE -GSScaleFactor 2 -GSTheme GNUstep > $L/paneprobe.log 2>&1 &
PP=$!
sleep 6; shot pane
step "click 1536x864 in the list"
xdotool getwindowfocus getwindowname; xdotool mousemove 1000 630; sleep 0.5; xdotool getmouselocation
xdotool click 1; sleep 3; geom
step "second click"; xdotool click 1; sleep 4; geom; shot pane-clicked
step "click the mirror checkbox (does input arrive at all?)"; xdotool mousemove 108 556 click 1; sleep 4; geom
step "no answer: the confirmation reverts after 15 s"
sleep 16; geom; shot pane-reverted
kill $PP
step "saved layouts"; defaults read io.github.gershwin-desktop.DisplayLayouts 2>&1 | head -40
