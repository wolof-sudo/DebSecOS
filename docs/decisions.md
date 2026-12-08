# Decision log

| # | Decision | Why | Status |
| --- | --- | --- | --- |
| D1 | Debian 13 Trixie as base | Stability, long support | decided |
| D2 | Hyprland from trixie-backports + own Quickshell shell | Only stack that allows the custom look without forking a DE | decided |
| D3 | ~~Security tools from Parrot echo, pinned 100~~ → replaced by D13 | – | superseded |
| D4 | Everyday OS first; tools preinstalled but integrated into everyday tasks, no "hacking" menu | Owner decision 2026-12-03 | decided |
| D5 | English first, language packs `debsecos-l10n-<lang>` via Weblate/PRs | Owner decision | decided |
| D6 | Minimal, icon-first UI: no labels under buttons, full debloat | Owner decision 2026-12-03 – see design rules 20–21 | decided |
| D7 | Android mirroring with own Kotlin sender app + desktop receiver (view only) | Owner wants a dedicated app in the OS design that does nothing else | decided |
| D8 | Liquid glass material ported from liquidGL (MIT) as one shader, used sparingly | Owner decision; liquidGL is browser JS, so the shader is ported, not embedded | decided |
| D9 | iPhone: view-only via UxPlay | Apple allows no control from Linux without jailbreak | decided |
| D10 | License GPL-3.0 for the whole repo | Owner set it when creating the repo | decided |
| D11 | Owner's Do's and Don'ts list is binding (docs/requirements.md) | Owner decision 2026-12-03 | decided |
| D12 | Taskbar is a dock at the bottom centre (owner rejected the top-bar island 30a because it clashes with the capsule). Own ring state signal, no magnification by default | Owner decision 2026-12-04 | decided |
| D13 | Security v1 per owner's research (docs/security.md): mandatory LUKS2 + TPM2/recovery key, Secure Boot, silent security updates, Btrfs+snapper, Flatpak, portals + screenshare indicator, Parrot tools in a rootless container, nftables default deny, security panel | Owner decision 2026-12-04 | decided |
| D14 | Glass budget with the dock: dock is glass at rest and turns opaque while any popup is open (never more than 3 lenses); written into rule 22 | Owner confirmed 2026-12-04 | decided |
| D15 | Dock hover magnification is a setting (on/off, default off): only the icon under the pointer grows to 125 %, 200 ms; off in Eco and with reduced motion; written into rule 23 | Owner confirmed 2026-12-04 | decided |
| D16 | Windows programs open like any other app: `.exe/.msi` handler → one Bottles (Flatpak) bottle per program, one confirmation per new file, silent installers where possible, own launcher entries; no system Wine, no binfmt_misc; Steam (Proton) for games (docs/windows-apps.md) | Owner request 2026-12-04, based on research | decided |
| D17 | Concentric radii everywhere (rule 24), one icon stroke (1.6 px visible), spacing on the 8 px grid | Owner decision 2026-12-04: “all roundings must match, dock bar and icons included” | decided |
| D18 | One component set ("Bausteine", docs/components.md): five heights 24/32/40/48/56, click area ≥ 40, tooltip chain, delayed spinner, undo toast instead of questions for reversible actions; Linse = real refraction (displacement), 3 px blur only for readability | Owner request 2026-12-04 (canvas v42) | decided |
| D19 | Two motion curves: "Keim" cubic-bezier(0.16, 1, 0.3, 1) for open/show/move (150/200/250 ms), "Rückzug" cubic-bezier(0.7, 0, 0.84, 0) for close/hide (100–150 ms), from tokens into QML, Hyprland and Android. No middle-dot chains in UI strings, extra info as a second line (rule 25, CI lint) | Owner decision 2026-12-04 (canvas v44) | decided |

| D20 | Colours from the design token sheet: warm greys and brass accent replace the placeholder palette in tokens, shell icons, Android and the default wallpaper. Brass replaces amber in the 6 accents. Light brass, teal and rose darkened slightly (#8A6A2B → #856629, #167A67 → #167865, #C2416A → #B83E65) because they missed WCAG AA on the warm light ground. New token `warning`; security lights show a dot only when something needs action | Design token sheet (canvas Regel-Check), rule 21 | decided |
| D21 | Every app looks like part of the system: debsecos-theme sets fontconfig (Inter/JetBrains Mono, grayscale antialiasing, slight hinting), GSettings defaults for GTK and the settings portal (dark, font, Adwaita cursor), qt6ct for Qt apps and skel files for libadwaita colours and foot; Hyprland scale `auto` for HiDPI panels; brightness keys. Checked in the boot test | Premium research 2026-12-06: consistency across apps is the biggest gap between shell and system | decided |
| D22 | Graphical login: greetd runs `debsecos-greeter` (a small Hyprland without Xwayland or key bindings, as `_greetd`) with `shell/greeter.qml`, which uses the same view as the lock screen (`AuthView.qml`). Remembers the last account, power buttons, falls back to the text login (agreety) if the graphical one cannot start. Boot test: log out, wrong password refused, right one starts the session | Premium gap 2026-12-06 (text login was the first thing a user saw after install) | decided |
| D23 | Memory: unattended-upgrades keeps its shutdown guard but without a resident process (drop-in + `uu-shutdown-guard` at ExecStop). Hidden shell windows stay loaded: in scripts/shell-ram.sh every "without module X" run is ~20 MB below "full", the hidden popups included, so that is run-to-run noise, not their cost (lazy loading them was tried and dropped) | Boot test RAM 1.2 GB vs. 600 MB gate, no function given up | decided |
| D24 | No grey text on overlay glass (rule 26): secondary text on popups over windows uses the primary text colour; hierarchy by size and weight. Glass stays as transparent as before | Owner decision 2026-12-08 (contrast of Text 2 over bright windows ~1.2:1) | decided |

## Open

- Pin the Parrot tools image digest; package grub-btrfs (not in Debian).
- Does Quickshell load `.qm` translations by itself? (Phase 3 test)
- Wayland drag-and-drop from a layer-shell surface (capsule "Shelf") – needs a spike.
- Accessibility of the Quickshell shell with Orca (Phase 3 test, release blocker).
- Voice control candidate (Numen?) – evaluate.
- Rule 6/13 vs. rule 20: text chips in the capsule stay (navigation), labels on buttons go. Owner to confirm.
