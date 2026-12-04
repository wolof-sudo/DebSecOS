#!/bin/bash
# Runs as root inside the demo VM (cloud-init runcmd). Installs Hyprland/Quickshell from
# trixie-backports plus the freshly built DebSecOS packages, logs user "demo" straight into
# the real DebSecOS session (greetd initial_session) and collects logs when the demo is done.
# Output goes to the serial port, so the GitHub log shows it.
set -eux
seed=/mnt/seed
out=/srv/out
mkdir -p "$out"
mount -t 9p -o trans=virtio,version=9p2000.L,msize=262144 out "$out"
chmod 777 "$out"
mkdir -p "$out/shots" && chmod 777 "$out/shots"

fail() { echo "DEMO-FAIL $*" > /dev/ttyS1; collect; poweroff; exit 1; }
collect() {
    journalctl -b --no-pager > "$out/journal.txt" 2>&1 || true
    find /run/user/1000/hypr /tmp/hypr -name '*.log' -exec cp {} "$out/" \; 2>/dev/null || true
    cp /home/demo/.cache/hyprland/hyprlandCrashReport*.txt "$out/" 2>/dev/null || true
    ls -la /run/user/1000 /dev/dri > "$out/env.txt" 2>&1 || true
    loginctl list-sessions >> "$out/env.txt" 2>&1 || true
    pgrep -a -u demo >> "$out/env.txt" 2>&1 || true
    cp /var/log/cloud-init-output.log "$out/" 2>/dev/null || true
    sync
}

export DEBIAN_FRONTEND=noninteractive
echo 'deb http://deb.debian.org/debian trixie-backports main contrib non-free-firmware' > /etc/apt/sources.list.d/backports.list
cp "$seed/debsecos-backports.pref" /etc/apt/preferences.d/debsecos-backports
apt-get update || fail "apt update"
mkdir -p /opt/debs && cp "$seed"/debs/*.deb /opt/debs/
# Only the desktop parts: base/security change firewall and initramfs, not needed for the video.
debs=$(ls /opt/debs/debsecos-{theme,shell,session,mirror,integration}_*.deb)
# shellcheck disable=SC2086
apt-get install -y --no-install-recommends $debs \
    libgl1-mesa-dri libegl-mesa0 mesa-vulkan-drivers xwayland dbus-user-session polkitd \
    firefox-esr adwaita-icon-theme hicolor-icon-theme \
    ydotool wtype grim jq || fail "apt install"
apt-get install -y --no-install-recommends hyprland-guiutils || true   # else Hyprland shows a warning
dpkg -l hyprland quickshell | tail -n 2

# demo user: the session script and config straight from the packages
install -d -o demo -g demo /home/demo/.config/hypr
cat > /home/demo/.config/hypr/user.conf <<'CONF'
# demo VM only
monitor = , 1440x900@60, 0x0, 1
cursor {
    no_hardware_cursors = true
}
ecosystem {
    no_update_news = true
    no_donation_nag = true
}
exec-once = /opt/demo/demo.sh
CONF
chown -R demo:demo /home/demo/.config
install -d /opt/demo && install -m 755 "$seed/demo.sh" /opt/demo/demo.sh

# virtual pointer for clicks (uinput needs root)
cat > /etc/systemd/system/ydotoold.service <<'UNIT'
[Unit]
Description=ydotool daemon (demo VM)
[Service]
ExecStart=/usr/bin/ydotoold --socket-path=/tmp/.ydotool_socket --socket-perm=0666
[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable --now ydotoold

# straight into the DebSecOS session, as the live ISO would
cat > /etc/greetd/config.toml <<'TOML'
[terminal]
vt = 1

[initial_session]
command = "sh -c 'debsecos-session > /srv/out/session.log 2>&1'"
user = "demo"

[default_session]
command = "agreety --cmd debsecos-session"
user = "_greetd"
TOML
systemctl stop getty@tty1 || true
systemctl mask getty@tty1
echo "DEMO-SESSION starting" > /dev/ttyS1
systemctl restart greetd

# wait for the demo (writes $out/DONE): 4 minutes to get going, then at most 15 more
set +x
for i in $(seq 1140); do
    [ -f "$out/DONE" ] && break
    if [ "$i" = 240 ] && ! grep -q DEMO-START "$out/demo.log" 2>/dev/null; then
        echo "DEMO-FAIL session did not start the demo"; break
    fi
    sleep 1
done
set -x
[ -f "$out/DONE" ] || echo "DEMO-FAIL timeout, no DONE" > /dev/ttyS1
sleep 2
collect
echo "DEMO-POWEROFF" > /dev/ttyS1
poweroff
