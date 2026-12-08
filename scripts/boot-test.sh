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

# Lock screen test: once the probe reports the lock, type a wrong password, then the live one.
typekeys() { for k in "$@"; do qmp "{\"execute\":\"human-monitor-command\",\"arguments\":{\"command-line\":\"sendkey $k\"}}"; sleep 0.2; done; }
typed=0
deadline=$((SECONDS + 15 * 60))
until grep -aq "BOOTTEST DONE" "$serial"; do
    if [ $typed = 0 ] && grep -aq "BOOTTEST lock_state secure" "$serial"; then
        typed=1; sleep 2; shot locked
        typekeys w r o n g ret; sleep 6; shot lock-wrong
        typekeys l i v e ret; sleep 4; shot unlocked
    fi
    if [ $typed = 1 ] && grep -aq "BOOTTEST controlcenter open" "$serial"; then typed=2; sleep 1; shot controlcenter; fi
    # login screen test: after the probe logs out, the same two passwords at the greeter
    if [ $typed = 2 ] && grep -aq "BOOTTEST greeter shown" "$serial"; then
        typed=3; sleep 3; shot greeter
        typekeys w r o n g ret; sleep 8; shot greeter-wrong
        typekeys l i v e ret; sleep 6; shot greeter-login
    fi
    kill -0 $qemu 2>/dev/null || { echo "QEMU exited early" >&2; break; }
    [ $SECONDS -lt $deadline ] || { echo "timeout: no BOOTTEST DONE after 15 min" >&2; break; }
    [ $((SECONDS % 60)) -lt 5 ] && shot "t$SECONDS"
    sleep 5
done
shot desktop; sleep 2
kill $qemu 2>/dev/null; wait $qemu 2>/dev/null

echo "== $mode"
grep -a "^BOOTTEST" "$serial" | tr -d '\r' | tee "$out/result-$mode.txt"
grep -aq "BOOTTEST DONE ok" "$serial" && exit 0
echo "boot test $mode FAILED (serial log and screenshots in the artifact)" >&2
[ -s "$serial" ] && { echo "== serial (last 60 lines)"; tr -d '\r' < "$serial" | tail -n 60; }

# Diagnosis: the firmware boot gives no text output (no serial console in the boot entry).
# Boot the same kernel and initrd directly with a serial console and the probe switched on by
# kernel parameter, and print what the system says. This skips firmware and boot menu.
diag=$out/diag-$mode.log
mnt=$out/isofiles; mkdir -p "$mnt"
xorriso -osirrox on -indev "$iso" -extract /live "$mnt/live" > /dev/null 2>&1
kernel=$(find "$mnt/live" -name "vmlinuz*" 2>/dev/null | head -n 1); initrd=$(find "$mnt/live" -name "initrd*" 2>/dev/null | head -n 1)
if [ -n "$kernel" ] && [ -n "$initrd" ]; then
    timeout 600 qemu-system-x86_64 -enable-kvm -cpu host -smp 2 -m 4096 -machine q35 \
        -cdrom "$iso" -kernel "$kernel" -initrd "$initrd" \
        -append "$(sed -n 's/.*--bootappend-live "\([^"]*\)".*/\1/p' "$(dirname "$0")/../live-build/auto/config" | sed 's/ quiet splash//') console=ttyS0,115200 systemd.show_status=1 debsecos.boottest=1" \
        -device virtio-vga -display none -serial "file:$diag" -no-reboot &
    d=$!
    for _ in $(seq 120); do grep -aq "BOOTTEST DONE" "$diag" 2>/dev/null && break; kill -0 $d 2>/dev/null || break; sleep 5; done
    kill $d 2>/dev/null; wait $d 2>/dev/null
    echo "== diagnosis boot ($(basename "$kernel"), serial console): BOOTTEST lines"
    grep -a "BOOTTEST" "$diag" | tr -d '\r'
    echo "== diagnosis boot: failures and last 80 lines"
    tr -d '\r' < "$diag" | grep -aiE "fail|error|emergency|panic|not found" | head -n 40
    tr -d '\r' < "$diag" | tail -n 80
else
    echo "no /live/vmlinuz or initrd in the ISO:"; find "$mnt" | head -n 40
fi
exit 1
