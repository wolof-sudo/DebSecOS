#!/bin/sh
# Build every package in packages/ into out/debs.
# Shared sources (theme/, shell/, i18n/, desktop/mirror) are copied into each package's
# staging tree so debian/rules only uses paths inside its own tree.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
out="$root/out"
rm -rf "$out/src"
mkdir -p "$out/src" "$out/debs"

only="${*:-}"
for dir in "$root"/packages/*/; do
    name=$(basename "$dir")
    if [ -n "$only" ]; then
        case " $only " in *" $name "*) ;; *) continue ;; esac
    fi
    stage="$out/src/$name"
    cp -r "$dir" "$stage"
    case "$name" in
        debsecos-theme) cp -r "$root/theme" "$stage/theme" ;;
        debsecos-shell) cp -r "$root/theme" "$stage/theme"; cp -r "$root/shell" "$stage/shell" ;;
        debsecos-mirror) cp -r "$root/desktop/mirror" "$stage/mirror"; rm -rf "$stage/mirror/tests" ;;
        debsecos-exe-open) cp -r "$root/desktop/winapps" "$stage/winapps"; rm -rf "$stage/winapps/tests" ;;
        debsecos-l10n-*) cp -r "$root/i18n" "$stage/i18n" ;;
    esac
    echo ">> $name"
    (cd "$stage" && dpkg-buildpackage -us -uc -b -d >/dev/null)
    mv "$out"/src/"$name"_*.deb "$out/debs/"
done
ls -1 "$out/debs"
