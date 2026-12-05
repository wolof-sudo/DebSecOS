#!/bin/bash
# Boots a DebSecOS live ISO in QEMU/KVM the way a user would (firmware → boot menu → live system →
# greetd → Hyprland session) and checks that the desktop comes up. Used by .github/workflows/iso.yml.
#   scripts/boot-test.sh <iso> <uefi|uefi-secureboot|bios> <outdir>
# The VM gets the systemd credential debsecos.boottest over SMBIOS; that starts the probe in the
# image (/usr/lib/debsecos/boottest), which reports on the serial port. Software rendering only
# (no GPU on the runner): it proves the session starts, not how fast it is.
set -u
iso=$1 mode=$2 out=$3
mkdir -p "$out"
serial=$out/serial-$mode.log; : > "$serial"
qmp_sock=$out/qmp-$mode.sock

machine=q35
fw=()
case "$mode" in
    bios) ;;
    uefi|uefi-secureboot)
        d=/usr/share/OVMF
        if [ "$mode" = uefi ]; then code=$d/OVMF_CODE_4M.fd; vars=$d/OVMF_VARS_4M.fd
        else code=$d/OVMF_CODE_4M.secboot.fd; vars=$d/OVMF_VARS_4M.ms.fd; machine=q35,smm=on
            fw+=(-global "driver=cfi.pflash01,property=secure,value=on"); fi
        [ -f "$code" ] && [ -f "$vars" ] || { echo "OVMF files missing: $code $vars" >&2; exit 2; }
        cp "$vars" "$out/vars-$mode.fd"
        fw+=(-drive "if=pflash,format=raw,unit=0,readonly=on,file=$code"
             -drive "if=pflash,format=raw,unit=1,file=$out/vars-$mode.fd") ;;
    *) echo "mode: uefi, uefi-secureboot or bios" >&2; exit 2 ;;
esac

qemu-system-x86_64 -enable-kvm -cpu host -smp 2 -m 4096 -machine "$machine" "${fw[@]}" \
    -cdrom "$iso" -boot d \
    -device virtio-vga -display none \
    -device virtio-net-pci,netdev=n -netdev user,id=n \
    -smbios type=11,value=io.systemd.credential:debsecos.boottest=1 \
    -serial "file:$serial" \
    -qmp "unix:$qmp_sock,server=on,wait=off" &
qemu=$!
qmp() { printf '{"execute":"qmp_capabilities"}\n%s\n' "$1" | socat -t 1 - UNIX-CONNECT:"$qmp_sock" > /dev/null 2>&1 || true; }
shot() { qmp "{\"execute\":\"screendump\",\"arguments\":{\"filename\":\"$out/$mode-$1.png\",\"format\":\"png\"}}"; }

# The boot menus wait for a key on some setups: press Enter a few times early on (the first entry
# is the live system). Later presses land on an empty desktop and do nothing.
sleep 10; shot menu
for _ in 1 2 3 4 5 6; do qmp '{"execute":"human-monitor-command","arguments":{"command-line":"sendkey ret"}}'; sleep 5; done

deadline=$((SECONDS + 15 * 60))
until grep -aq "BOOTTEST DONE" "$serial"; do
    kill -0 $qemu 2>/dev/null || { echo "QEMU exited early" >&2; break; }
    [ $SECONDS -lt $deadline ] || { echo "timeout: no BOOTTEST DONE after 15 min" >&2; break; }
    [ $((SECONDS % 60)) -lt 5 ] && shot "t$SECONDS"
    sleep 5
done
shot desktop; sleep 2
kill $qemu 2>/dev/null; wait $qemu 2>/dev/null

echo "== $mode"
grep -a "^BOOTTEST" "$serial" | tr -d '\r' | tee "$out/result-$mode.txt"
grep -aq "BOOTTEST DONE ok" "$serial" || { echo "boot test $mode FAILED (serial log and screenshots in the artifact)" >&2; exit 1; }
