#!/bin/bash
# Host side of the demo video (GitHub runner, Ubuntu): boots a Debian 13 cloud image in QEMU/KVM
# with a virtio GPU (no 3D: Mesa llvmpipe renders), shows its screen in an SDL window on Xvfb,
# and records that with ffmpeg between the guest's DEMO-START and DEMO-END markers.
# Usage: run-vm.sh <dir with .debs> <output dir>
set -euo pipefail
debs=$(realpath "$1"); out=$(realpath -m "$2")
here=$(cd "$(dirname "$0")" && pwd); repo=$(cd "$here/../.." && pwd)
W=${DEMO_WIDTH:-1440}; H=${DEMO_HEIGHT:-900}
work=$(mktemp -d)
mkdir -p "$out/guest"

img=$work/disk.qcow2
curl -fsSL -o "$work/base.qcow2" https://cloud.debian.org/images/cloud/trixie/latest/debian-13-generic-amd64.qcow2
qemu-img create -q -f qcow2 -F qcow2 -b "$work/base.qcow2" "$img" 20G

# NoCloud seed: cloud-init config plus the packages and scripts
seed=$work/seed; mkdir -p "$seed/debs"
cp "$debs"/*.deb "$seed/debs/"
cp "$here/guest-setup.sh" "$here/demo.sh" "$seed/"
cp "$repo/live-build/config/archives/debsecos-backports.pref.chroot" "$seed/debsecos-backports.pref"
echo "instance-id: debsecos-demo" > "$seed/meta-data"
cat > "$seed/user-data" <<'YAML'
#cloud-config
hostname: debsecos
users:
  - name: demo
    uid: 1000
    groups: [video, render, input, dialout, audio]
    shell: /bin/bash
    lock_passwd: true
runcmd:
  - [sh, -c, "mkdir -p /mnt/seed && mount -o ro /dev/disk/by-label/cidata /mnt/seed && setsid bash /mnt/seed/guest-setup.sh > /dev/ttyS1 2>&1 < /dev/null"]
YAML
genisoimage -quiet -o "$work/seed.iso" -V cidata -J -r "$seed"

Xvfb :99 -screen 0 2560x1600x24 -nolisten tcp &
xvfb=$!
export DISPLAY=:99
sleep 2

# ttyS0 = kernel console and login prompt (console.log), ttyS1 = our setup log and markers
serial=$out/serial.log
: > "$serial"
qemu-system-x86_64 -enable-kvm -cpu host -smp "$(nproc)" -m 8G \
    -drive file="$img",if=virtio -drive file="$work/seed.iso",media=cdrom \
    -vga none -device virtio-vga,xres="$W",yres="$H" -display sdl,show-cursor=off \
    -device virtio-keyboard-pci -device virtio-tablet-pci \
    -nic user,model=virtio-net-pci \
    -virtfs local,path="$out/guest",mount_tag=out,security_model=mapped-xattr \
    -qmp unix:"$work/qmp.sock",server=on,wait=off \
    -serial file:"$out/console.log" -serial file:"$serial" &
qemu=$!

# Mouse input comes from the host, through QEMU's virtual tablet (QMP input-send-event):
# for the guest that is a real pointer device, so hover and clicks behave as on hardware.
qmp() { printf '{"execute":"qmp_capabilities"}\n%s\n' "$1" | socat -t 0.1 - UNIX-CONNECT:"$work/qmp.sock" > /dev/null 2>&1 || true; }
move() {
    qmp "{\"execute\":\"input-send-event\",\"arguments\":{\"events\":[{\"type\":\"abs\",\"data\":{\"axis\":\"x\",\"value\":$(( $1 * 32767 / (W - 1) ))}},{\"type\":\"abs\",\"data\":{\"axis\":\"y\",\"value\":$(( $2 * 32767 / (H - 1) ))}}]}}"
}
button() {
    qmp "{\"execute\":\"input-send-event\",\"arguments\":{\"events\":[{\"type\":\"btn\",\"data\":{\"down\":$2,\"button\":\"$1\"}}]}}"
}

# Watch the serial log: start/stop recording and time-stamp every step for the captions.
steps=$out/steps.tsv; : > "$steps"
rec=""; t0=0
deadline=$((SECONDS + 45 * 60))
exec 3< <(tail -n +1 -F "$serial" 2>/dev/null)
while kill -0 $qemu 2>/dev/null && [ $SECONDS -lt $deadline ]; do
    IFS= read -r -t 5 line <&3 || continue
    line=${line//$'\r'/}
    case "$line" in
        *DEMO-START*)
            # record exactly the QEMU window (its size follows the guest's mode)
            geo=$(xwininfo -root -tree | grep -i qemu | grep -oE '[0-9]+x[0-9]+\+[0-9]+\+[0-9]+' | head -n 1)
            echo ">> QEMU window: ${geo:-not found}"
            size=${geo%%+*}; off=${geo#*+}; off=${off/+/,}
            [ -n "$geo" ] || { size=${W}x${H}; off=0,0; }
            ffmpeg -loglevel error -y -f x11grab -framerate 25 -video_size "$size" -i ":99.0+$off" \
                -c:v libx264 -preset veryfast -crf 20 -pix_fmt yuv420p "$out/raw.mp4" &
            rec=$!; t0=$(date +%s.%N); echo ">> recording" ;;
        *DEMO-MOVE*) read -r mx my <<< "${line##*DEMO-MOVE }"; move "$mx" "$my" ;;
        *DEMO-CLICK*) b=${line##* }; button "$b" true; sleep 0.05; button "$b" false ;;
        *DEMO-STEP*)
            t=$(echo "$(date +%s.%N) - $t0" | bc)
            printf '%s\t%s\n' "$t" "${line#*DEMO-STEP }" >> "$steps"; echo ">> $t ${line#*DEMO-STEP }" ;;
        *DEMO-END*)
            [ -n "$rec" ] && kill -INT $rec && wait $rec || true; rec=""
            printf '%s\tEND\n' "$(echo "$(date +%s.%N) - $t0" | bc)" >> "$steps"; echo ">> stopped" ;;
        *DEMO-FAIL*|*DEMO-CHECK*|*DEMO-SESSION*|*DEMO-POWEROFF*) echo ">> $line" ;;
    esac
done
[ -n "$rec" ] && { kill -INT $rec; wait $rec || true; }
for _ in $(seq 60); do kill -0 $qemu 2>/dev/null || break; sleep 1; done
kill $qemu 2>/dev/null || true
kill $xvfb 2>/dev/null || true
[ -s "$out/raw.mp4" ] || { echo "no recording (see serial.log and guest/)"; exit 1; }
"$here/captions.sh" "$out/raw.mp4" "$steps" "$out/debsecos-demo.mp4"
# The demo also checks behaviour (DEMO-CHECK lines); a failed check fails the run after the video
# is saved, so the video still shows what went wrong.
if grep -a "DEMO-CHECK.*FAIL" "$serial"; then echo "demo checks failed" >&2; exit 1; fi
