#!/usr/bin/env python3
"""Rule 24: every line icon shows a 1.6 px stroke on screen, whatever size it is drawn at.

Source icons use viewBox 0 0 24 24. The visible stroke is stroke-width * size / 24, so each
render size gets its own file:  shell/icons/<name>.svg = 20 px (bar, capsule, dock buttons),
shell/icons/16/<name>.svg = 16 px (buttons inside rows), shell/icons/16/on/<name>.svg = 16 px in
the dark ink for light "on" tiles (control center).  Run after adding or editing an icon;
CI fails if the files are out of date (--check)."""
import os
import re
import sys

VISIBLE = 1.6
# (render size, sub directory, ink colour or None to keep the source colour)
VARIANTS = [(20, "", None), (16, "16", None), (16, "16/on", "#131312")]
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "shell", "icons")


def width_for(size):
    return f"{VISIBLE * 24 / size:.3g}"


def main():
    check = "--check" in sys.argv
    stale = []
    for name in sorted(f for f in os.listdir(ROOT) if f.endswith(".svg")):
        src = open(os.path.join(ROOT, name), encoding="utf-8").read()
        for size, sub, ink in VARIANTS:
            out = re.sub(r'stroke-width="[^"]*"', f'stroke-width="{width_for(size)}"', src)
            if ink:
                out = re.sub(r'stroke="#[0-9A-Fa-f]{6}"', f'stroke="{ink}"', out)
            path = os.path.join(ROOT, sub, name)
            current = open(path, encoding="utf-8").read() if os.path.exists(path) else None
            if current != out:
                stale.append(os.path.relpath(path, ROOT))
                if not check:
                    os.makedirs(os.path.dirname(path), exist_ok=True)
                    with open(path, "w", encoding="utf-8") as f:
                        f.write(out)
    if check and stale:
        sys.exit("icon strokes out of date, run scripts/icon-strokes.py: " + ", ".join(stale))
    print(f"updated {len(stale)} files" if stale else "icons ok")


if __name__ == "__main__":
    main()
