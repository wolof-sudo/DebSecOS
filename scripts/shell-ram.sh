#!/bin/sh
# Report only: how much memory each part of the shell costs. Starts the shell under a headless
# sway with the real wallpaper, once complete and once without each top-level module, and prints
# the shell's resident memory after it settled. Software rendering (llvmpipe), like the ISO
# boot test, so absolute numbers are higher than on a GPU; the differences show what to cut.
# Needs the same packages as scripts/check-shell-load.sh.
set -u
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
cp -r "$root/shell" "$work/base"
python3 "$root/theme/generator/generate.py" "$root/theme/tokens/tokens.json" "$work/theme" >/dev/null
cp "$work/theme/dark/Theme.qml" "$work/base/components/Theme.qml"
qsb=$(command -v qsb || echo /usr/lib/qt6/bin/qsb)
"$qsb" --glsl "100es,120,150" --hlsl 50 --msl 12 -o "$work/base/shaders/liquidglass.frag.qsb" "$work/base/shaders/liquidglass.frag"
grep -rl "/usr/share/debsecos/wallpapers/default.png" "$work/base" | while read -r f; do
    sed -i "s|/usr/share/debsecos/wallpapers/default.png|$root/theme/wallpapers/default.png|" "$f"
done

export XDG_RUNTIME_DIR="$work/rt"; mkdir -m 700 "$XDG_RUNTIME_DIR"
export WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 LANG=C.UTF-8
printf 'output HEADLESS-1 resolution 1920x1080\n' > "$work/sway.conf"
sway -c "$work/sway.conf" > "$work/sway.log" 2>&1 &
sway=$!
WAYLAND_DISPLAY=""
for _ in $(seq 50); do
    for s in "$XDG_RUNTIME_DIR"/wayland-[0-9]; do [ -S "$s" ] && WAYLAND_DISPLAY=$(basename "$s"); done
    [ -n "$WAYLAND_DISPLAY" ] && break
    sleep 0.2
done
export WAYLAND_DISPLAY QT_QPA_PLATFORM=wayland

measure() {    # $1 = label, $2 = shell dir, rest = extra env
    label=$1 dir=$2; shift 2
    env "$@" quickshell -p "$dir" > "$work/qs-$label.log" 2>&1 &
    p=$!
    sleep 15
    rss=$(awk '/^VmRSS:/ {printf "%d", $2 / 1024}' "/proc/$p/status" 2>/dev/null)
    anon=$(awk '/^RssAnon:/ {printf "%d", $2 / 1024}' "/proc/$p/status" 2>/dev/null)
    printf '%-28s rss %5s MB  anon %5s MB\n' "$label" "${rss:-dead}" "${anon:-?}"
    kill "$p" 2>/dev/null; wait "$p" 2>/dev/null
}

measure full "$work/base"
# one module removed at a time (its line in shell.qml)
for m in "Bar {" "Capsule {" "Dock {" "DockEdge {" "ControlCenter {" "Launcher {" "Prompt {" "WindowsApps {" "LockScreen {"; do
    name=$(echo "$m" | tr -d ' {')
    rm -rf "$work/v"; cp -r "$work/base" "$work/v"
    grep -v "^ *$m" "$work/base/shell.qml" > "$work/v/shell.qml"
    measure "without-$name" "$work/v"
done
# wallpaper window removed (the PanelWindow with the background Image)
rm -rf "$work/v"; cp -r "$work/base" "$work/v"
python3 - "$work/v/shell.qml" <<'EOF'
import re, sys
p = sys.argv[1]; s = open(p).read()
s = re.sub(r"source: \"file://[^\"]*default.png\"", 'source: ""', s, count=1)
open(p, "w").write(s)
EOF
measure without-wallpaper-image "$work/v"
measure full-basic-loop "$work/base" QSG_RENDER_LOOP=basic
measure full-no-disk-cache "$work/base" QML_DISABLE_DISK_CACHE=1
kill "$sway" 2>/dev/null
exit 0
