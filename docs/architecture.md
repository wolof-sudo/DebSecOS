# Architecture

```
┌────────────────────────────────────────────────────────────┐
│ Apps (GTK/Qt/terminal) – themed by debsecos-theme           │
├────────────────────────────────────────────────────────────┤
│ debsecos-shell (Quickshell/QML)                             │
│  Bar · Activity Capsule · Launcher · Control Center ·       │
│  Vaults · Phone · Notifications · Lock screen               │
├────────────────────────────────────────────────────────────┤
│ Hyprland (trixie-backports) · PipeWire · NetworkManager ·   │
│ greetd + tuigreet · xdg-desktop-portal-hyprland             │
├────────────────────────────────────────────────────────────┤
│ debsecos-base: APT pinning, zram, journald limits,          │
│ hardened sysctl, services off by default                    │
├────────────────────────────────────────────────────────────┤
│ Debian 13 "Trixie" (main, contrib, non-free-firmware)       │
│ + trixie-backports + Parrot "echo" (pin 100, tools only)    │
└────────────────────────────────────────────────────────────┘
```

## Package map

| Package | Kind | Content |
| --- | --- | --- |
| `debsecos-base` | real | APT sources and pinning, zram, journald, sysctl, disabled services |
| `debsecos-session` | real | Hyprland config, `debsecos-eco` switch, session entry |
| `debsecos-theme` | real | Generated GTK/Qt/Hyprland/foot/QML themes, fonts dependency |
| `debsecos-shell` | real | Quickshell config (QML), liquid-glass shader |
| `debsecos-integration` | real | File-manager actions, `.desktop` entries and helper scripts that surface security tools inside everyday tasks |
| `debsecos-mirror` | real | Desktop receiver for phone mirroring |
| `debsecos-vault` | real | Vault helper around gocryptfs |
| `debsecos-tools` | meta | Preinstalled tool set from Parrot echo (no services enabled) |
| `debsecos-desktop` | meta | Everything above – what the ISO installs |
| `debsecos-l10n-<lang>` | data | Language packs (`.qm` + `.mo`) |

## Phone mirroring

See [mirroring.md](mirroring.md). Android: own sender app + `debsecos-mirror`. iPhone: view-only via UxPlay (AirPlay), Phase 5.

## Liquid glass

One shader, three places: bar, capsule, launcher/control center. Windows stay opaque. Eco mode replaces it with a flat tinted surface. See [design-rules.md](design-rules.md) rules 5 and 22.
