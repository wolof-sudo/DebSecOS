# Testing DebSecOS in a virtual machine

## 1. Get the ISO

GitHub → **Actions → iso → Run workflow** (or open the latest run), then download the artifact
**debsecos-iso** at the bottom of the run page. It is a zip with `debsecos-<date>-<commit>-amd64.iso`
and `SHA256SUMS`. Check it: `sha256sum -c SHA256SUMS` (macOS: `shasum -a 256 -c SHA256SUMS`).

The test ISO is built without the big preloads (Parrot tools image, Bottles, Steam): they download
on first use. Tick "Preload" when starting the workflow for a full image (several GB larger).

The live system starts straight into the desktop (user `user`, password `live`). Everything is lost
on reboot unless you install.

### Automatic boot test

Every ISO run also boots the new ISO in QEMU/KVM three times (UEFI, BIOS, UEFI with Secure Boot)
and checks that the live user's Hyprland session and the shell come up (`scripts/boot-test.sh`,
probe `/usr/lib/debsecos/boottest`, started only by the CI credential `debsecos.boottest`). The run
summary shows firmware, Secure Boot state, idle RAM, boot time and failed units; the artifact
`boot-test-<mode>` has the serial log and screenshots. It runs with software rendering, so it says
nothing about speed or the glass. Secure Boot is reported, not enforced yet.

## 2. Pick your host

Hyprland needs a working 3D GPU. Without 3D acceleration it falls back to software rendering
(very slow) or does not start. The glass shader needs real GPU rendering.

### Linux host: virt-manager / QEMU (best)

virt-manager: new VM → local install media → the ISO → OS "Debian 13" → 4 GB RAM, 2+ CPUs →
before finishing, tick "Customize configuration":
- **Video**: model `Virtio`, tick **3D acceleration**
- **Display Spice**: listen type `None`, tick **OpenGL** and pick your GPU
- **Overview → Firmware**: `UEFI` (tests the Secure Boot path; `…secboot.fd` for Secure Boot on)

Or plain QEMU:
```sh
qemu-img create -f qcow2 debsecos.qcow2 40G
qemu-system-x86_64 -enable-kvm -m 4096 -smp 4 -cpu host \
  -machine q35 -bios /usr/share/ovmf/OVMF.fd \
  -device virtio-vga-gl -display gtk,gl=on \
  -device virtio-net,netdev=n -netdev user,id=n \
  -drive file=debsecos.qcow2,if=virtio -cdrom debsecos-*.iso
```
(`/usr/share/ovmf/OVMF.fd` is in the `ovmf` package; on Fedora/Arch the path is `/usr/share/edk2/x64/OVMF.fd`.)

### macOS host: UTM

Only **Intel Macs** run the amd64 ISO at full speed. On **Apple Silicon (M1–M4)** UTM has to emulate
x86_64: it boots, but is far too slow for Hyprland. An arm64 ISO does not exist yet.

Intel Mac: UTM → Create → Virtualize → Linux → the ISO → 4 GB RAM → in the VM settings under
Display choose **virtio-gpu-gl-pci** (GPU acceleration) and keep UEFI on.

### Windows host

- **VirtualBox**: works only partly. Its 3D (VMSVGA) is weak for Wayland compositors; expect a black
  screen or software rendering. Settings: EFI on, Graphics `VMSVGA`, 3D on, 128 MB video memory.
- **Hyper-V**: no 3D for Linux guests, not usable.
- **VMware Workstation (free for personal use)**: better 3D than VirtualBox; EFI on, "Accelerate 3D
  graphics" on. Not tested by us either.
- Best on Windows: a spare USB stick and real hardware (write the ISO with Rufus in DD mode). WSL is
  **not** an option (no own compositor).

## 3. What you can test in a VM

Desktop, bar, capsule, dock (autohide, Super+T), launcher (Super+Space), glass over the wallpaper,
window rounding, Windows `.exe` handling (needs internet on first use), the security panel values,
Flatpak, the firewall, Calamares install with mandatory encryption (use the qcow2 disk).

## 4. What you cannot test in a VM (honest list)

- **TPM unlock**: needs a virtual TPM (`swtpm`; virt-manager: Add hardware → TPM → Emulated, v2.0).
  Possible with QEMU/virt-manager, not with VirtualBox/UTM; still not the same as real firmware.
- **Phone mirroring**: the phone must reach the VM on port 47100 and see the mDNS announcement. With
  NAT networking it cannot; use bridged networking. Even then it is a network test, not a real one.
- **Real performance, battery/Eco, suspend, Wi-Fi, Bluetooth, sensors, real Secure Boot keys**.
- **Glass speed**: a virtual GPU says nothing about an iGPU's frame time.

## 5. If it does not boot

- Black screen after the boot menu: 3D is off or not supported → check the video settings above.
- Stuck at a text login: the graphical login or Hyprland could not start (the login screen falls back to the text login). Log in as `user` / `live` and run `debsecos-session`,
  the error is printed there; `journalctl -b` has the rest.
- Send the output and the ISO name (it contains the commit) so the fix lands in the right place.
