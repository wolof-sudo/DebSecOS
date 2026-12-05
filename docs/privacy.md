# Privacy: what DebSecOS stores and what it contacts

Requirements Don'ts 9–10. DebSecOS has **no telemetry and no account**. There is no usage
statistics package (`popularity-contest` is not installed; CI fails if an image package list or a
DebSecOS package pulls it in, see `scripts/privacy-check.sh`).

## What reaches the network, and when

| What | Contacts | When | Off switch |
| --- | --- | --- | --- |
| Security updates (`unattended-upgrades`) | Debian mirrors (`deb.debian.org`, `security.debian.org`) | daily | `apt.conf.d` / Settings (planned) |
| Installing apps (Flatpak) | Flathub (`dl.flathub.org`) | only when you install or update a Flatpak | remove the Flathub remote |
| First Windows program | Flathub (installs Bottles) | first `.exe`/`.msi`, unless the image preloads Bottles | do not open `.exe` files |
| Security tools container | Docker Hub (`docker.io/parrotsec/security`) | first use, unless the image preloads it | — |
| Phone mirroring receiver | local network only: mDNS announcement, TCP 47100 in the current subnet | only while the receiver is open | close the receiver |
| Firefox ESR | Mozilla and its services (Safe Browsing lists, add-on updates, search suggestions per your settings) | while browsing | Firefox settings; telemetry and studies are **off by policy** (`/etc/firefox{,-esr}/policies/policies.json`) |

Not verified yet: whether Debian's NetworkManager build does a connectivity check by default
(DebSecOS does not configure one). To check on a running system before the alpha.

## What is stored where (your home folder)

| Data | Where |
| --- | --- |
| Shell settings (pins, autohide, magnify) | `~/.config/debsecos/shell.json` |
| Eco mode | `~/.config/debsecos/eco` |
| Vaults (encrypted) | `~/.local/share/debsecos/vaults/<name>`, opened at `~/Vaults/<name>` |
| Paired phones and the receiver's certificate | `~/.local/share/debsecos/mirror` |
| Windows programs (state, logs, icons) | `~/.local/share/debsecos/winapps`, bottles in `~/.var/app/com.usebottles.bottles` |
| Security tools home (container) | `~/.local/share/debsecos/toolbox-home` |
| Undo copies (e.g. metadata removal) | `$XDG_RUNTIME_DIR/debsecos/undo` — RAM only, gone at logout |

Settings → Privacy (requirement 9, planned) will list these with a clear button each.
