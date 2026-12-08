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
│ greetd + own login screen · xdg-desktop-portal-hyprland     │
├────────────────────────────────────────────────────────────┤
│ debsecos-base: APT pinning, zram, journald limits,          │
│ hardened sysctl, services off by default                    │
├────────────────────────────────────────────────────────────┤
│ Debian 13 "Trixie" (main, contrib, non-free-firmware)       │
│ + trixie-backports · Parrot tools: rootless container only  │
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
| `debsecos-tools` | real | Debian-main tools on the host + `debsecos-toolbox` (Parrot tools in a rootless container) |
| `debsecos-security` | real | Firewall, silent security updates, snapshots, disk/TPM helper, app permission check, AppArmor profiles, security status |
| `debsecos-desktop` | meta | Everything above – what the ISO installs |
| `debsecos-l10n-<lang>` | data | Language packs (`.qm` + `.mo`) |

## Phone mirroring

See [mirroring.md](mirroring.md). Android: own sender app + `debsecos-mirror`. iPhone: view-only via UxPlay (AirPlay), Phase 5.

## Liquid glass

One shader, three places: bar, capsule, launcher/control center. Windows stay opaque. Eco mode replaces it with a flat tinted surface. See [design-rules.md](design-rules.md) rules 5 and 22.
