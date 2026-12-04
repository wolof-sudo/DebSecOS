#!/bin/sh
# Starts the shell (shell/) in Quickshell under a headless sway and fails on QML load errors.
# Needs quickshell, qt6-wayland, sway, qsb (see the shell-load job in .github/workflows/ci.yml).
set -u
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
cp -r "$root/shell" "$work/shell"
python3 "$root/theme/generator/generate.py" "$root/theme/tokens/tokens.json" "$work/theme" >/dev/null
cp "$work/theme/dark/Theme.qml" "$work/shell/components/Theme.qml"
qsb=$(command -v qsb || echo /usr/lib/qt6/bin/qsb)
"$qsb" --glsl "100es,120,150" --hlsl 50 --msl 12 -o "$work/shell/shaders/liquidglass.frag.qsb" "$work/shell/shaders/liquidglass.frag"

export XDG_RUNTIME_DIR="$work/rt"; mkdir -m 700 "$XDG_RUNTIME_DIR"
export WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1
printf 'output HEADLESS-1 resolution 1440x900\n' > "$work/sway.conf"
sway -c "$work/sway.conf" > "$work/sway.log" 2>&1 &
sway=$!
for _ in $(seq 50); do ls "$XDG_RUNTIME_DIR"/wayland-* >/dev/null 2>&1 && break; sleep 0.2; done
export WAYLAND_DISPLAY; WAYLAND_DISPLAY=$(basename "$(ls "$XDG_RUNTIME_DIR"/wayland-* | grep -v lock | head -n 1)")
export QT_QPA_PLATFORM=wayland
timeout 20 quickshell -p "$work/shell" > "$work/qs.log" 2>&1
kill "$sway" 2>/dev/null
cat "$work/qs.log"; echo "== sway"; tail -n 20 "$work/sway.log"
if grep -q "Failed to load configuration" "$work/qs.log" || ! [ -s "$work/qs.log" ]; then
    echo "shell did not load" >&2; exit 1
fi
