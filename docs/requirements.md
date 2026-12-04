# Requirements: Do's and Don'ts

Owner's list from 2026-12-03. Every item is a binding requirement for DebSecOS.

Status: **plan** = already in the design/plan, **new** = added because of this list, **gap** = hard on this stack, honest limits noted.

## Do's

| # | Requirement | How DebSecOS does it | Phase | Status |
| --- | --- | --- | --- | --- |
| 1 | Uniform design language | One shell, one token file → GTK, Qt, Hyprland, terminal, Android app (design rules 1–22) | 2–3 | plan |
| 2 | Simple, decluttered UI | Rules 20–21: icon-first, no labels under buttons, "remove one more element" test | 3 | plan |
| 3 | Customization of themes, icons, layouts | **Curated, not unlimited** (see below): light/dark/auto, 6 tested accent colors, 3 text/scale steps, wallpaper, Eco mode. No icon themes, layouts or third-party themes in Settings | 4 | resolved |
| 4 | Speed and efficiency | Hardware budgets (docs/hardware.md), `vfr`, zram, no polling below 2 s | 1–3 | plan |
| 5 | Minimal background processes, no bloat | systemd preset disables services; tools have no services; one app per job | 1 | plan |
| 6 | Performance monitoring and management | Capsule "System" tile (CPU/RAM/temp) + a small task view (end process, see what wakes the CPU) built on `/proc`, no extra daemon | 4 | new |
| 7 | Strong, user-friendly security | Security v1 in [security.md](security.md): mandatory LUKS2 + TPM2, Secure Boot, firewall, Flatpak sandbox, tools container, security panel | 1–5 | plan |
| 8 | Regular, unobtrusive security updates | `unattended-upgrades` for Debian security only, daily, a quiet restart icon in the bar when needed – never a forced restart; snapshot before every update | 4 | built |
| 9 | Advanced privacy settings, clear data management | Settings → Privacy: one page that lists what is stored where (vaults, browser data, recent files, clipboard history) with a clear button each; Tor/VPN toggle | 4 | new |
| 10 | Compatibility with older software/hardware | Cheap form only: Debian amd64 baseline, Xwayland for X11 apps, Eco path for old GPUs. Wine/Flatpak optional, not preinstalled | 1–5 | plan |
| 11 | Legacy options in settings | Rows inside Advanced mode: Xwayland scaling, older GPU path (= Eco). After the first alpha | 6+ | resolved |
| 12 | Detailed notification control | Per-app: show / silent / off, priority, lock screen visibility | 4 | new |
| 13 | Mute or prioritize notifications | Do-not-disturb from the capsule, with "allow priority apps" | 3 | plan |
| 14 | Better virtual desktops and window management | Hyprland workspaces, overview with live previews (shell), move windows by drag | 3–4 | plan |
| 15 | Seamless multi-monitor | Hyprland per-monitor config; shell runs per screen (`Variants` over screens); hot-plug | 3 | plan |
| 16 | Snap layouts, task view | Layout picker on long-press of a window edge / `Super+Z`: halves, thirds, quarters via `hyprctl dispatch`; task view = overview | 4 | new |
| 17 | Fast, comprehensive search incl. local files and settings | Launcher searches apps, settings pages, files and folders. Files: `plocate` index refreshed when idle and on AC only (no constant indexer); results < 100 ms | 3–4 | new |
| 18 | Customizable search scope and sources | Settings → Search: include/exclude folders, toggle sources (apps, settings, files, web off by default) | 4 | new |
| 19 | One consolidated settings menu | One settings app in the OS style, one flat list with search on top; no second "control panel" | 4 | new |
| 20 | Advanced mode for power users | Single switch in Settings: shows extra *technical* rows (services, firewall rules, kernel params) inline in the same pages and look. Adds no appearance options | 4 | resolved |
| 21 | No interference during gaming | Cheap, automatic form: when a window is fullscreen the shell pauses glass, animations and notifications. `gamemode` optional. After the first alpha | 6+ | resolved |
| 22 | Comprehensive accessibility | Scaling, contrast, reduced motion (= Eco motion), large cursor, keyboard-only navigation of the shell, screen reader names on every control (rule 20) | 3–5 | **gap** (see below) |
| 23 | Voice control, screen reader, options for disabilities | Orca screen reader; voice control via an open-source offline tool (candidate: Numen, to be evaluated) | 5 | **gap** |

## Don'ts

| # | Requirement | DebSecOS |
| --- | --- | --- |
| 1–2 | No online account required; local accounts without limits | There is no DebSecOS account. Local users only. |
| 3–4 | No forced browser; respect default apps | Browser picked in the installer (Firefox ESR default, others one click); Settings → Default apps uses `xdg-mime` |
| 5–6 | No bloatware, trialware, adware | Debian main + chosen tools only, no proprietary trials, rule 21 |
| 7–8 | No forced/disruptive updates; scheduling and deferral | Security updates silent; everything else on demand with "remind me in 1 day / 1 week"; never reboots by itself |
| 9–10 | Transparent data collection; telemetry opt-out | **No telemetry at all.** No `popularity-contest`. Documented in docs/privacy.md (to write). Network-reaching features are listed with what they contact |
| 11–12 | No forced assistants; easy removal | No AI assistant built in. Every DebSecOS component is a package and can be removed with apt |
| 13–14 | No ads or promotions in core UI | None. Ever. No "suggested apps", no tips popups |
| 15–16 | Stable, predictable, long-term | Debian stable cycle (~2 years, ~5 years support incl. LTS); DebSecOS UI changes only with a major release |
| 17–18 | Simple licensing; one clear edition | GPL-3.0, no activation, one edition (tools are always included) |
| 19–20 | No features that waste resources | Hardware budgets with gates per phase; every feature must state its cost (docs/hardware.md) |

## Customization vs. minimalism (resolved 2026-12-03)

The list asks for "comprehensive customization", "a uniform design language", "declutter" and an "advanced mode" at the same time. Every free option is a place where the OS can look inconsistent or broken, so DebSecOS resolves it like this:

- **Options change values the design already has, never shapes, spacing or components.** Settings → Appearance offers: light/dark/auto, one of 6 accent colors that pass contrast checks in light and dark, 3 text/scale steps, wallpaper, Eco mode.
- **Deliberately not in Settings:** icon themes, shell layouts, bar position, radii, spacing, fonts, third-party GTK/Qt themes. Tinkerers can override the Hyprland and Quickshell configs in their home directory; that is documented, not offered in the UI.
- **Advanced mode** shows technical rows (services, firewall, kernel params) in the same pages. It is not a design toolkit.
- **Gaming and legacy support** stay, in their cheap automatic form, after the first alpha.
- **Rule for new options:** only if it looks right in light, dark and Eco, and helps more people than tinkerers.

## Honest gaps

- **Accessibility on Wayland compositors is weaker than on GNOME/KDE.** Orca works with GTK/Qt apps, but a custom Quickshell shell has to expose its own accessibility tree. Qt's `Accessible` properties are set on every control, but whether Orca reads Quickshell layer surfaces well must be tested in Phase 3. If it fails, this is a release blocker for a public alpha, not a "later".
- **Voice control** for the whole desktop is immature on Linux. Numen (wlroots/Hyprland, offline) is the best candidate I know of, but it is command-based, not natural language. Needs a test before promising anything.
- **Snap layouts**: Hyprland has no built-in snap zones; the picker is our own shell feature on top of `hyprctl`. Doable, but it is real work.
