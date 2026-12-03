# Hardware budgets

Targets on a 4 GB RAM, 4-thread laptop with integrated graphics.

| Item | Budget | How |
| --- | --- | --- |
| Idle RAM after login | ≤ 650 MB | No desktop daemons beyond PipeWire/NetworkManager; tools have no services |
| Idle CPU | < 1 % | Shell only redraws on change; no polling below 2 s |
| Boot to greeter | ≤ 15 s (SSD) | Disabled services list in `debsecos-base` |
| Swap | zram 50 % of RAM, zstd | `zram-tools` config |
| Liquid glass | ≤ 3 surfaces, frost samples ≤ 8 | Off in Eco mode; off automatically on battery < 20 % |
| Phone mirroring | Hardware decode where available | GStreamer `decodebin` picks VA-API when present |
