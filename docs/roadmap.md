# Roadmap

Every phase ends with a **gate**: a concrete test that must pass before the next phase starts.

| Phase | Goal | Gate |
| --- | --- | --- |
| 0 | Repo, packages build, CI green | `build-packages.sh` builds every package; shellcheck clean |
| 1 | Bootable ISO: Debian + Hyprland + greetd | ISO boots in QEMU (UEFI + BIOS) to a Hyprland session, < 600 MB RAM idle |
| 2 | Theme + base tuning | Theme generator output applied to GTK, Qt, foot, Hyprland; idle RAM ≤ 650 MB; boot ≤ 15 s on test laptop |
| 3 | Shell core: bar, capsule (media, sliders, mic mute, notifications), launcher, control center, liquid glass | Shell runs 24 h without leak (> 20 MB growth fails); Eco mode visually approved |
| 4 | Vaults, integration actions, phone mirroring (Android) | Mirror: 1080p30 over Wi-Fi with < 150 ms latency; vault create/open/close from GUI only |
| 5 | Remaining capsule modules, iPhone view-only, Calamares installer with LUKS2 | Fresh install on 2 real machines with full-disk encryption |
| 6 | Language packs, public alpha | `debsecos-l10n-de` complete; license decided; no third-party assets (THIRD_PARTY.md reviewed) |
