#!/bin/sh
# Runs inside a privileged debian:trixie container (see .github/workflows/iso.yml):
# installs the build tools, builds the DebSecOS packages, checks that everything the image
# needs resolves (fails in minutes instead of deep inside live-build), then builds the ISO.
set -eu
cd "$(dirname "$0")/.."
echo 'deb http://deb.debian.org/debian trixie-backports main contrib non-free-firmware' > /etc/apt/sources.list.d/backports.list
apt-get update
apt-get install -y --no-install-recommends live-build debootstrap squashfs-tools xorriso \
    dosfstools mtools grub-efi-amd64-bin grub-pc-bin isolinux syslinux-common \
    debhelper dpkg-dev python3 qt6-shader-baker qt6-l10n-tools ca-certificates
scripts/build-packages.sh

echo ">> dependency check (simulated install of the image package set)"
(cd out/debs && dpkg-scanpackages . /dev/null > Packages)
echo "deb [trusted=yes] file://$PWD/out/debs ./" > /etc/apt/sources.list.d/debsecos-local.list
cp live-build/config/archives/debsecos-backports.pref.chroot /etc/apt/preferences.d/debsecos-backports
apt-get update
pkgs=$(grep -hv '^\s*#' live-build/config/package-lists/*.list.chroot | tr -s ' \n' ' ')
# shellcheck disable=SC2086
apt-get install -s --no-install-recommends $pkgs > /tmp/sim.txt 2>&1 || { cat /tmp/sim.txt; exit 1; }
grep -c '^Inst' /tmp/sim.txt | sed 's/^/   packages to install: /'
rm -f /etc/apt/sources.list.d/debsecos-local.list /etc/apt/preferences.d/debsecos-backports out/debs/Packages

scripts/build-iso.sh
