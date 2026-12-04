#!/bin/sh
# Build the hybrid ISO with live-build. Needs a Debian 13 host and root.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
[ "$(id -u)" = 0 ] || { echo "run as root (live-build needs it)" >&2; exit 1; }
[ -d "$root/out/debs" ] || "$root/scripts/build-packages.sh"
work="$root/out/live"
rm -rf "$work"; mkdir -p "$work"
cp -r "$root/live-build/." "$work/"
# Big preloads (several GB) can be left out, e.g. for a quick VM test image:
#   DEBSECOS_PRELOAD_TOOLS=0     Parrot tools image (pulled on first use instead)
#   DEBSECOS_PRELOAD_FLATPAKS=0  Bottles + Steam (Bottles installs on first .exe)
[ "${DEBSECOS_PRELOAD_TOOLS:-1}" = 1 ] || rm -f "$work"/config/hooks/normal/0500-debsecos-preload-tools.hook.chroot
[ "${DEBSECOS_PRELOAD_FLATPAKS:-1}" = 1 ] || rm -f "$work"/config/hooks/normal/0510-debsecos-flatpaks.hook.chroot
mkdir -p "$work/config/packages.chroot"
cp "$root"/out/debs/*.deb "$work/config/packages.chroot/"
cd "$work"
lb config
lb build
mkdir -p "$root/out/iso"
mv ./*.iso "$root/out/iso/"
ls -lh "$root/out/iso"
