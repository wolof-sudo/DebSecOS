# Security (v1)

Source: the owner's security research (Claude Doc "Sicherheit", section 4), implemented 2026-12-04.
Principle: secure by default, without nagging. Everything here is on after install; nothing asks the user to understand it.

| # | What | How | Where |
| --- | --- | --- | --- |
| 1 | **Full-disk encryption, mandatory** | Calamares: LUKS2 on `/`, Btrfs inside; install stops if `/` is not encrypted. First login: "Protect this disk" step creates a **recovery key** (shown, must be confirmed) and binds unlocking to the **TPM2, PCR 7** (optional PIN). Passphrase + recovery key always stay as fallback. Vaults (gocryptfs/age) remain the second layer. | `live-build/.../calamares`, `debsecos-diskguard` |
| 2 | **Secure Boot stays on** | Signed shim + GRUB. The installer does not block when it is off; the security panel shows it. | package list, `debsecos-security` |
| 3 | **Security updates, silent** | `unattended-upgrades` daily, Debian-Security origin only, never reboots, skips metered connections. A quiet restart icon appears in the bar when needed. | `debsecos-security` (apt.conf.d) |
| 4 | **Snapshots before every update** | Btrfs subvolumes `@`, `@home`, `@snapshots`, `@log`, `@cache`; snapper pre/post snapshot around every dpkg run (number cleanup, 10 kept). | `apt.conf.d/80debsecos-snapshot` |
| 5 | **Desktop apps as Flatpak, permissions visible** | Flathub added system-wide; the browser stays a Debian package (Debian security updates). `debsecos-appperms` flags apps with session/system bus, home/host filesystem or all devices; Settings shows them as toggles. | `debsecos-appperms` |
| 6 | **Files and screen only through portals** | xdg-desktop-portal(-hyprland/-gtk). While the screen is shared, a red indicator sits in the bar. | `SecurityState.qml`, `Bar.qml` |
| 7 | **Parrot tools separated from the base system** | No Parrot repository on the host anymore. Parrot tools run in a rootless Podman/Distrobox container with its own home (`debsecos-toolbox`); the image is preloaded into a read-only image store, so they are still preinstalled and work offline. Everyday tools from Debian main (nmap, exiftool, mat2, clamav, age…) stay on the host. | `debsecos-tools`, live-build hook |
| 8 | **Firewall on** | nftables, input policy drop, no open ports. "Allow on this network" adds only the current subnet, remembered per NetworkManager connection (used by phone mirroring: TCP 47100, mDNS). | `debsecos-firewall` |
| 9 | **Security panel** | Four lights: encrypted, updates, firewall, Secure Boot (`debsecos-security status --json`, once a minute). | `SecurityLights.qml` |
| 10 | **No telemetry, no account; AppArmor on** | Debian enables AppArmor by default; DebSecOS adds profiles for its own tools (mirror receiver, starting in complain mode). | `apparmor.d/` |
| 11 | **Lock screen** | In the shell (Quickshell `WlSessionLock`, ext-session-lock-v1), password checked by PAM (`shell/pam/debsecos-lock`, pam_unix only). Locks on Super+L, after 5 min idle (not on the live system), on `loginctl lock-session` and before sleep (logind delay inhibitor, so nothing shows on wake). Screens go dark 1 min after locking. If the shell dies while locked, Hyprland keeps the screen covered. Boot test: lock, wrong password refused, right one unlocks. | `LockScreen.qml`, `LockSurface.qml`, `AuthView.qml` |
| 11b | **Login screen** | greetd starts `debsecos-greeter` as the unprivileged `_greetd` user: a Hyprland without Xwayland and without key bindings that only shows `shell/greeter.qml`. The password goes to greetd, greetd checks it with PAM and starts the session; the greeter never runs as the user or as root. If the graphical login cannot start, the text login (agreety) takes over. Boot test: log out, wrong password refused, right one starts a session with the shell. | `greeter.qml`, `debsecos-greeter`, `greeter/hyprland.conf` |

Not in v1 (on purpose): signed UKI boot chain, Qubes-style VMs.

## Risks and things to verify before release

- **TPM unlock can fail after firmware or Secure Boot key updates** (PCR 7 changes). Then the passphrase or recovery key is asked. The recovery key flow must be crystal clear; it is a release blocker if a test user cannot recover.
- **initramfs:** DebSecOS uses **dracut**, because `tpm2-device=auto` in crypttab is handled by systemd-cryptsetup there. Whether Debian's initramfs-tools supports TPM2 in Trixie was not verified.
- **Calamares** has no "encryption required" switch: the guard is a shell step. Whether `partitionLayout` keeps `/boot` unencrypted while encrypting `/` must be tested (GRUB cannot open LUKS2 with Argon2).
- **Rollback from the boot menu** needs grub-btrfs, which is **not packaged in Debian** (WNPP #941627; Kali packages it). Until DebSecOS packages it, rollback works via `snapper undochange` only.
- **Network scans from the container:** rootless containers have no raw sockets on the host network, so nmap falls back to unprivileged scans there. Host nmap (Debian) is used for "Devices on this network".
- **Tools image size:** the preloaded Parrot image adds several GB to the ISO. Pin it to a digest before release.
- **Flatpak** runtimes cost 1–2 GB disk; this is the price of sandboxed apps.
- **Lock screen:** fingerprint/smartcard are not wired (pam_unix only); a second PAM question (e.g. expired password) aborts instead of asking. Locking before sleep relies on `gdbus monitor` seeing logind's PrepareForSleep.
- **Screen sharing indicator** matches PipeWire "Video/Source" streams; to verify with xdg-desktop-portal-hyprland.
- The researcher could not read the Debian wiki pages on Secure Boot and AppArmor; the facts used here (shim-signed, AppArmor default since Debian 10) are well known but should be re-checked when building.
