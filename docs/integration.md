# How the security tools blend in

The tools are preinstalled (`debsecos-tools`): everyday-safe ones from Debian main on the host, the Parrot set in a rootless container (`debsecos-toolbox`, see [security.md](security.md)). There is **no separate "Security" or "Hacking" menu**. Each tool shows up where an everyday task already happens, as one quiet action. Nothing runs in the background; no tool installs a service that starts at boot.

| Everyday place | Action (icon + tooltip) | Tools behind it |
| --- | --- | --- |
| Files → right click on a file | **Inspect** – what is this file really? metadata, hidden data, malware check | `file`, `exiftool`, `binwalk`, `clamscan` (on demand), `sha256sum` |
| Files → right click on an image/PDF | **Remove metadata** | `mat2` |
| Files → right click on a folder | **Lock in vault** | `gocryptfs` via `debsecos-vault` |
| Files → right click | **Encrypt for…** | `age`, `gpg` |
| Control center → Wi-Fi | **Devices on this network** | `nmap -sn`, `arp-scan` |
| Control center → Wi-Fi | **Check this network** (open ports on router, DNS) | `nmap`, `dig` |
| Launcher → type a URL or domain | **Look up** (whois, DNS, TLS certificate) | `whois`, `dig`, `openssl s_client` |
| Settings → Passwords | **Check password strength / leaked** (offline k-anonymity) | `pwgen`, local hash check |
| Settings → Privacy | **Private connection** (Tor / VPN toggle) | `tor`, `torsocks`, WireGuard |
| Terminal | Every tool works as usual | all of `debsecos-tools` |

Rules:
1. An action appears only where it makes sense for the selected thing (file type, network state).
2. Results open in the same calm panel style, not in a terminal, unless the user picks "Open in terminal".
3. Scans of other machines always ask first and say what will happen ("This will contact 254 addresses on your network").
4. Any long task shows up in the Activity Capsule with a stop button.
