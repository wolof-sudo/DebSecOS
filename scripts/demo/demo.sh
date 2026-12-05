#!/bin/bash
# DebSecOS demo run (started by Hyprland exec-once in the demo VM, as user "demo").
# Opens and drives every surface the shell has, with a real pointer (QEMU tablet, driven by the host
# over the serial port) and keyboard (wtype). Each step is announced on the serial port
# ("DEMO-STEP <text>"); the host records the screen and turns the steps into captions.
set -u
out=/srv/out
shelldir=/usr/share/debsecos/shell
log() { echo "$(date +%T) $*" >> "$out/demo.log"; }
mark() { printf '%s\n' "$*" > /dev/ttyS1 2>/dev/null; case "$1" in DEMO-MOVE*) ;; *) log "$*" ;; esac; }
n=0
step() { n=$((n + 1)); mark "DEMO-STEP $*"; }
# screenshot + which shell surfaces (layer namespaces) and windows are on screen right now
shot() {
    grim "$out/shots/$(printf %02d "$n")-${1:-a}.png" 2>> "$out/demo.log" || true
    log "  layers: $(hyprctl layers -j | jq -r '[.. | .namespace? // empty] | unique | join(" ")')"
    log "  windows: $(hyprctl clients -j | jq -r '[.[].class] | join(" ")')"
}
ipc() { quickshell ipc -p "$shelldir" call "$@" >> "$out/demo.log" 2>&1; }

# pointer: the host moves QEMU's virtual tablet (a real input device for Hyprland), asked for
# over the serial port; keyboard: wtype
cx=0; cy=0
glide() {
    local tx=$1 ty=$2 i
    for i in 1 2 3 4 5 6 7 8 9 10 11 12; do
        mark "DEMO-MOVE $((cx + (tx - cx) * i / 12)) $((cy + (ty - cy) * i / 12))"
        sleep 0.04
    done
    cx=$tx; cy=$ty
}
click() { mark "DEMO-CLICK left"; sleep 0.2; }
rclick() { mark "DEMO-CLICK right"; sleep 0.2; }
key() { wtype -k "$1"; }
typeit() { wtype -d 90 "$1"; }

# Restart the shell with its output in the log (exec-once discards it).
pkill -x quickshell; pkill -f 'quickshell -p'; sleep 1
quickshell -p "$shelldir" > "$out/quickshell.log" 2>&1 &
for _ in $(seq 60); do ipc prompt idle && break; sleep 1; done
hyprctl monitors -j > "$out/monitors.json"
hyprctl configerrors >> "$out/demo.log" 2>&1
W=$(jq '.[0].width' "$out/monitors.json"); H=$(jq '.[0].height' "$out/monitors.json")
[ "$W" -gt 0 ] 2>/dev/null || { W=1440; H=900; }
cx=$((W / 2)); cy=$((H / 2)); mark "DEMO-MOVE $cx $cy"
sleep 3

# Dock geometry from the tokens: slot 40, padding 8, height 56, bottom gap 8, 4 pins, group gap 24
dock_y=$((H - 8 - 28))
pin_x() { echo $((W / 2 - (4 * 40 + other * 40 + (other > 0 ? 24 : 0)) / 2 + 20 + $1 * 40)); }
other_x() { echo $((W / 2 - (4 * 40 + other * 40 + 24) / 2 + 4 * 40 + 24 + 20 + $1 * 40)); }
other=0
dock_state() { quickshell ipc -p "$shelldir" call dock state 2>/dev/null; }
# Edge hover reveals the dock (pointer at the last pixel row, dwell 150 ms). The result is checked
# over IPC and logged as DEMO-CHECK, so a regression shows in the run log, not only in the video.
reveal() {
    glide $((W / 2)) $((H - 1)); sleep 0.8
    if [ "$(dock_state)" = shown ]; then mark "DEMO-CHECK dock-edge-reveal ok"
    else mark "DEMO-CHECK dock-edge-reveal FAIL ($(dock_state))"; open_dock; fi
    glide $((W / 2)) "$dock_y"; sleep 0.5
}
# Steps that only need the dock open, not the edge, use Super+T like a keyboard user would.
open_dock() { [ "$(dock_state)" = shown ] || { hyprctl dispatch global quickshell:taskbar > /dev/null; sleep 1; }; }

mark "DEMO-START"
sleep 1

step "Desktop: wallpaper, bar and liquid glass"
sleep 3; shot

step "Activity Capsule: status pill"
ipc capsule status 3; sleep 2; shot
glide $((W / 2)) 70; sleep 0.5; click; sleep 2.5; shot open
click; sleep 1.5; ipc capsule status ""; sleep 1

step "Dock: hidden behind the handle line; pointer at the edge grows it out"
glide $((W / 2)) $((H - 60)); sleep 1; shot handle
reveal; shot
for i in 0 1 2 3; do glide "$(pin_x $i)" "$dock_y"; sleep 1.2; done
shot tooltip

step "Dock hides again"
key Escape; glide $((W / 2)) $((H / 2)); sleep 2.5; shot
if [ "$(dock_state)" = hidden ]; then mark "DEMO-CHECK dock-autohide ok"; else mark "DEMO-CHECK dock-autohide FAIL ($(dock_state))"; fi

step "Launcher (Super+Space): search and start"
hyprctl dispatch global quickshell:launcher > /dev/null; sleep 1.2; shot
typeit "foot"; sleep 1.5; shot typed
key Return; sleep 3

step "Launcher: file manager"
hyprctl dispatch global quickshell:launcher > /dev/null; sleep 1
typeit "file man"; sleep 1.2; key Return; sleep 4; shot
hyprctl dispatch exec foot > /dev/null; sleep 3

step "Dock with open apps (opened with Super+T)"
open_dock; shot
for i in 0 1 2 3; do glide "$(pin_x $i)" "$dock_y"; sleep 0.8; done

step "Window list: app with two windows"
glide "$(pin_x 2)" "$dock_y"; sleep 0.5; click; sleep 2; shot
key Escape; sleep 0.5; glide $((W / 2)) $((H / 2 - 100)); click; sleep 1.5

step "Context menu (right click)"
open_dock
glide "$(pin_x 1)" "$dock_y"; sleep 0.5; rclick; sleep 2; shot
key Escape; sleep 0.5; glide $((W / 2)) $((H / 2 - 100)); click; sleep 1.5

step "Super+T: dock by keyboard"
hyprctl dispatch global quickshell:taskbar > /dev/null; sleep 1
key Right; sleep 0.7; key Right; sleep 0.7; shot; key Left; sleep 0.7
key Escape; sleep 1.5

step "Prompt: one short question"
fifo=$(mktemp -u); mkfifo "$fifo"; (cat "$fifo" >> "$out/demo.log" &)
ipc prompt ask "{\"title\":\"Open setup.exe?\",\"body\":\"It runs in its own sandbox and can only see Downloads.\",\"actions\":[{\"id\":\"cancel\",\"label\":\"Cancel\"},{\"id\":\"open\",\"label\":\"Open\",\"primary\":true}],\"reply\":\"$fifo\"}"
sleep 2.5; shot
key Return; sleep 1.5

step "Busy pill and undo toast"
ipc prompt busy "Checking file"; sleep 2.5; shot busy
ipc prompt idle; sleep 0.8
ipc prompt toast '{"text":"Metadata removed","undo":["true"],"commit":["true"]}'
sleep 3; shot toast; sleep 3

step "Windows apps page"
ipc winapps open; sleep 2.5; shot
glide 60 $((H / 2)); click; sleep 1.5

# The receiver has no window of its own until a phone connects, and the shell has no pairing
# code view yet (design "Mirror-Code"), so the video only shows that it is listed.
step "Phone receiver: in the launcher (pairing view not built yet)"
hyprctl dispatch global quickshell:launcher > /dev/null; sleep 1
typeit "phone"; sleep 2.5; shot; key Escape; sleep 1

step "Workspaces"
hyprctl dispatch workspace 2 > /dev/null; sleep 2; shot
hyprctl dispatch workspace 1 > /dev/null; sleep 2

step "Fullscreen: dock and handle step aside"
hyprctl dispatch fullscreen > /dev/null; sleep 2.5; shot
hyprctl dispatch fullscreen > /dev/null; sleep 1.5

step "Eco mode: glass, blur and animations off"
debsecos-eco on; sleep 1; open_dock; sleep 1.5; shot; key Escape
glide $((W / 2)) $((H / 2)); sleep 2; debsecos-eco off; sleep 2

step "Firefox from the dock"
open_dock; glide "$(pin_x 0)" "$dock_y"; sleep 0.5; click; sleep 10; shot

mark "DEMO-END"
hyprctl clients -j > "$out/clients.json"
hyprctl layers -j > "$out/layers.json"
sleep 1
touch "$out/DONE"
