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
WAYLAND_DISPLAY=""
for _ in $(seq 50); do
    for s in "$XDG_RUNTIME_DIR"/wayland-[0-9]; do [ -S "$s" ] && WAYLAND_DISPLAY=$(basename "$s"); done
    [ -n "$WAYLAND_DISPLAY" ] && break
    sleep 0.2
done
export WAYLAND_DISPLAY
export QT_QPA_PLATFORM=wayland
quickshell -p "$work/shell" > "$work/qs.log" 2>&1 &
qs=$!
sleep 10
# with gdb installed (CI): a backtrace if the shell crashes in the checks below
if command -v gdb > /dev/null; then
    gdb -p "$qs" -batch -ex "set pagination off" -ex "handle SIGPIPE nostop noprint" -ex continue \
        -ex "thread apply all bt 25" > "$work/gdb.log" 2>&1 &
    sleep 3
fi
# Lock screen and control center open over IPC without crashing the shell (sway speaks
# ext-session-lock-v1 too). A crash here took the whole desktop down in the ISO boot test.
export LANG=C.UTF-8
ipc() { timeout 10 quickshell ipc --any-display -p "$work/shell" call "$@" 2>&1 | tail -n 1; }
surfaces=ok
echo "lock: $(ipc lock lock)"; sleep 4
state=$(ipc lock state); echo "lock state: $state"
[ "$state" = secure ] || { sleep 5; state=$(ipc lock state); echo "lock state (again): $state"; }
kill -0 "$qs" 2>/dev/null || surfaces="shell died after locking"
[ "$state" = secure ] || [ "$surfaces" != ok ] || surfaces="lock state is '$state', not secure"
echo "controlcenter: $(ipc controlcenter toggle)"; sleep 3
kill -0 "$qs" 2>/dev/null || [ "$surfaces" != ok ] || surfaces="shell died after opening the control center"
kill "$qs" 2>/dev/null; wait "$qs" 2>/dev/null
kill "$sway" 2>/dev/null
cat "$work/qs.log"; echo "== sway"; tail -n 20 "$work/sway.log"
if grep -q "Failed to load configuration" "$work/qs.log" || ! [ -s "$work/qs.log" ]; then
    echo "shell did not load" >&2; exit 1
fi
# runtime QML problems that do not stop loading but break a surface
if grep -E "Cannot use same item on different windows|is not a type|ReferenceError|TypeError" "$work/qs.log"; then
    echo "shell has runtime QML errors" >&2; exit 1
fi
if [ "$surfaces" != ok ]; then
    echo "$surfaces" >&2
    [ -f "$work/gdb.log" ] && { echo "== gdb"; grep -v "^\[New Thread\|^\[Thread\|^Downloading\|^warning:" "$work/gdb.log" | head -n 200; }
    find "$XDG_RUNTIME_DIR" "$HOME/.cache/quickshell/crashes" -name report.txt 2>/dev/null | while read -r f; do echo "== $f"; tail -n 40 "$f"; done
    exit 1
fi
