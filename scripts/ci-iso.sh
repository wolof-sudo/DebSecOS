#!/bin/sh
# Runs inside a privileged debian:trixie container (see .github/workflows/iso.yml):
# installs the build tools, builds the DebSecOS packages, then the ISO into out/iso.
set -eu
cd "$(dirname "$0")/.."
echo 'deb http://deb.debian.org/debian trixie-backports main' > /etc/apt/sources.list.d/backports.list
apt-get update
apt-get install -y --no-install-recommends live-build debootstrap squashfs-tools xorriso \
    dosfstools mtools grub-efi-amd64-bin grub-pc-bin isolinux syslinux-common \
    debhelper dpkg-dev python3 qt6-shader-baker qt6-l10n-tools ca-certificates
scripts/build-packages.sh
scripts/build-iso.sh
