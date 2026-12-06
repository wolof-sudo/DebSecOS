#!/bin/sh
# Fails if the image or a DebSecOS package pulls in telemetry / usage reporting (docs/privacy.md).
set -eu
cd "$(dirname "$0")/.."
bad='popularity-contest|ubuntu-report|apport|whoopsie|kde-telemetry|plasma-welcome'
hits=$(grep -nE "(^|[ ,|])($bad)([ ,|(]|$)" live-build/config/package-lists/*.list.chroot packages/*/debian/control || true)
if [ -n "$hits" ]; then echo "telemetry package referenced:"; echo "$hits"; exit 1; fi
for f in live-build/config/includes.chroot/etc/firefox/policies/policies.json \
         live-build/config/includes.chroot/etc/firefox-esr/policies/policies.json; do
    python3 -c 'import json,sys; p=json.load(open(sys.argv[1]))["policies"]; assert p["DisableTelemetry"] and p["DisableFirefoxStudies"]' "$f" \
        || { echo "$f: telemetry policy missing"; exit 1; }
done
echo "privacy check ok"
