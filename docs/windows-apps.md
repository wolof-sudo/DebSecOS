# Windows programs (.exe / .msi)

Owner request 2026-12-04: a Windows program should open like any other Linux app. As hidden as possible:
no Bottles or Wine window, no setup wizard where avoidable, own name and icon in launcher and dock.
Research: "Windows-Apps auf Linux" doc (Claude Docs), section 4 = build plan.

## What the user sees

1. Double-click `Notepad++ Setup 8.6.exe` in Thunar.
2. One short question: **"Open Notepad++?"** – "Windows program from ~/Downloads. It runs separately
   from your files." – `Open` / `Cancel`. (Kept on purpose: it is the only security gate before foreign
   code runs. It comes once per file; a known file opens without asking.)
3. A small pill above the dock: "Preparing Notepad++", then "Installing Notepad++".
4. The installed program opens. From now on it is in the launcher with its own name and icon, and its
   windows group under that icon in the dock.

When something does not run: "Notepad++ doesn't run here" with `Find a Linux app` (Flathub search),
`Details` (log) and `Close`.

## How it works

| Piece | Where |
|---|---|
| `.exe/.msi` handler, default app for the Windows MIME types | `debsecos-exe-open` (+ `/etc/xdg/hyprland-mimeapps.list`) |
| Logic (bottles, installers, launcher entries, settings) | `desktop/winapps/debsecos_winapps.py` → `/usr/bin/debsecos-winapps` |
| Prompt and busy pill (Quickshell IPC target `prompt`) | `shell/modules/Prompt.qml` |
| Settings page "Windows apps" (IPC target `winapps`) | `shell/modules/WindowsApps.qml` |
| Bottles + Steam preinstalled from Flathub | `live-build/config/hooks/normal/0510-debsecos-flatpaks.hook.chroot` |

- **One bottle per program** (Bottles template `application`), named `<Name>-<hash6>`. The file's SHA-256
  is remembered, so opening the same file again goes straight to the program.
- **Installers** are recognised by type (MSI, NSIS, Inno Setup) or by "setup/install" in the name.
  Silent switches: MSI `/qn`, NSIS `/S`, Inno `/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP-`.
  Other installers (InstallShield, custom) show their own wizard – there is no general silent switch.
- After the installer: new Start-menu shortcuts (`.lnk`) in the bottle are read (own small parser),
  uninstall/readme/website links are skipped, and each remaining program gets a launcher entry with
  the icon from its `.exe` (icoutils), its name, and `StartupWMClass=<exe name>` so the dock can match
  its windows. One program installed → it opens right away.
- **Portable programs** (no installer): a launcher entry points at the file where it lies.
- **Sandbox**: Bottles runs as Flatpak with no home and no host access, Downloads read-only (system
  override in `postinst`). For each run, only the program's own folder is added read-only. Per app:
  internet off (`flatpak run --unshare=network`) and extra shared folders – both set on the settings page.
- **Not done on purpose**: no system-wide Wine, no `binfmt_misc` (package conflicts with `wine-binfmt`),
  no own Wine fork, no promise for anti-cheat games, Office or Adobe.
- Bottles itself is hidden from the launcher (`Settings.hiddenApps`). Steam stays visible for games (Proton).

## What is not invisible (honest list)

- **The one question** before a new file runs (security; see above).
- **First run ever** can take a minute: Bottles downloads its Wine runner and components. The pill says
  "Preparing …"; without internet the first program cannot start.
- **Installers without a silent switch** show their wizard.
- **Silent install = defaults**: the installer's default options are taken (licence accepted, default
  folder, bundled extras if the default ticks them). Most good installers default to sensible options.
- **Wine's own windows** can appear for some programs (e.g. "Wine Mono/Gecko" downloads, crash dialog).
- **Window look**: Windows programs draw their own title bar and controls; they will not look like
  DebSecOS apps.
- **Dock icon match** depends on the window class Wine reports; if a program reports another name,
  its windows show under a generic icon.

## Tested / not tested

Tested here (CI): name cleanup, installer detection, `.lnk` parsing, the full open → install → launcher
entry → reopen → settings → delete flow against a fake `bottles-cli`; package build; QML parses.

Not tested: real Bottles/Wine (no Flatpak in the build container), the exact `bottles-cli` behaviour
(`run` with `.msi` and `-a`, whether `run` waits; we wait on the bottle's processes via `/proc` anyway),
Quickshell `IpcHandler`/`FolderDialog`, the dock match via `StartupWMClass`, silent switches on real
installers, the Flatpak preload hook on a real ISO build.
