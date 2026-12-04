# DebSecOS

A clean, minimal, hardware-friendly desktop operating system for everyday use, built on **Debian 13 "Trixie"** – secure and private by default.

- **Everyday desktop first**: browsing, documents, media, files and your phone, in one calm, consistent interface.
- **Minimal and debloated**: one app per job, icon-first controls without labels under buttons, nothing preinstalled that you would not use daily.
- **Calm, premium design**: Hyprland compositor with a custom Quickshell shell (top bar, Activity Capsule, launcher, control center). A subtle liquid-glass material (ported from [liquidGL](https://github.com/naughtyduk/liquidGL), MIT) on a few floating surfaces only.
- **Your phone on your desktop**: real screen mirroring from Android through the small *DebSecOS Mirror* app (`android-mirror/`) – encrypted, paired with a 6-digit code, nothing else.
- **Secure by default**: mandatory LUKS2 full-disk encryption with TPM2 unlock and recovery key, Secure Boot, silent security updates, snapshots before every update, default-deny firewall, sandboxed Flatpak apps, vaults (gocryptfs). See [docs/security.md](docs/security.md).
- **Windows programs just open**: double-click an `.exe` or `.msi`, confirm once, and it runs like any other app – each program in its own sandboxed Bottles bottle, installers silent where possible, with its own name and icon in the launcher and dock. See [docs/windows-apps.md](docs/windows-apps.md).
- **Light on hardware**: zram, tmpfs `/tmp`, minimal services, Eco mode that turns off blur, glass, shadows and animations.
- **Security tools that blend in**: pentest and forensics tools are preinstalled (the Parrot set in a separate rootless container), but they appear where everyday tasks happen ("Inspect file", "Devices on this network") instead of a separate hacking menu. No background services until you use one. See [docs/integration.md](docs/integration.md).
- **English first**, other languages via open, community-maintained language packs.

## Preview

![DebSecOS shell demo: bar, Activity Capsule, dock, launcher, prompt, Windows apps page, phone receiver, Eco mode](docs/media/demo-preview.gif)

Recorded automatically by [`.github/workflows/demo-video.yml`](.github/workflows/demo-video.yml): a Debian 13 VM on a GitHub runner installs the packages, logs into the real Hyprland session and a script drives every surface the shell has so far with mouse and keyboard. Settings, control center, vault, search and lock screen are not built in the shell yet. The runner has no GPU, so everything is software-rendered (Mesa llvmpipe) and sped up here; on real hardware motion is smoother. Full video with captions: the `debsecos-demo-video` artifact of the latest run.

> Status: **pre-alpha / scaffolding.** Nothing here boots yet. See [docs/roadmap.md](docs/roadmap.md) and the binding [Do's and Don'ts](docs/requirements.md).

## Repository layout

| Path | What lives there |
| --- | --- |
| `packages/` | One Debian source package per component (`debsecos-base`, `-theme`, `-shell`, …) |
| `shell/` | Quickshell (QML) source of the desktop shell |
| `theme/` | Design tokens and the generator that turns them into GTK, Qt, Hyprland, Quickshell and terminal themes |
| `i18n/` | Translation templates and language packs |
| `desktop/mirror/` | Desktop receiver for phone mirroring (`debsecos-mirror`) |
| `android-mirror/` | Android sender app (Kotlin) |
| `live-build/` | `live-build` configuration that produces the ISO |
| `scripts/` | Build and helper scripts |
| `docs/` | Architecture, roadmap, design rules, decisions |
| `design/` | Exported design references (screens, token sheet) |

## Building (once Phase 1 is done)

Requirements: a Debian 13 build host (VM or container).

```sh
sudo apt install live-build debootstrap squashfs-tools xorriso debhelper devscripts python3
./scripts/build-packages.sh   # builds all packages into ./out/debs
./scripts/build-iso.sh        # builds the hybrid ISO into ./out/iso
```

Android app: `cd android-mirror && gradle assembleDebug` (needs the Android SDK, or let CI build it).

## Principles

1. One shell, one toolkit, one style.
2. Nothing runs that you did not ask for.
3. Effects are optional, never required.
4. Debian stability beats bleeding edge.
5. Everything is a package.
6. Less is more: if a feature, label or app is not needed daily, it is not there.
7. Copy nothing: no third-party UI assets, fonts, names or code without a compatible license (see [THIRD_PARTY.md](THIRD_PARTY.md)).

## Legal

The included security tools are legal to own; using them against systems without permission usually is not. DebSecOS is not affiliated with Debian, Parrot Security or Google.

License: **GPL-3.0** (see [LICENSE](LICENSE)). Third-party code: [THIRD_PARTY.md](THIRD_PARTY.md).
