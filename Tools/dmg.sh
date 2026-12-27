#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
command -v dmgbuild >/dev/null || { echo "Install dmgbuild as described in README.md" >&2; exit 1; }
Tools/build.sh
app="dist/Пульс.app"
version="$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")"
arch="$(lipo -archs "$app/Contents/MacOS/PulseBar")"
[[ "$arch" == arm64 ]] || { echo "Build the DMG on Apple Silicon." >&2; exit 1; }
swift Tools/DiskBackground.swift .build "$version"
out="PulseBar-$version-$arch.dmg"
stage="$(mktemp -d "$PWD/.build/disk.XXXXXX")"
dmgbuild -s Tools/dmg.py "PulseBar $version" "$stage/$out"
hdiutil verify "$stage/$out"
mount="$stage/mounted"
mkdir "$mount"
hdiutil attach -readonly -nobrowse -mountpoint "$mount" "$stage/$out"
trap 'hdiutil detach "$mount"' EXIT
test "$(readlink "$mount/Applications")" = /Applications
codesign --verify --strict "$mount/Пульс.app"
diff -rq "$app" "$mount/Пульс.app"
hdiutil detach "$mount"
trap - EXIT
if [[ -d "$mount" ]]; then rmdir "$mount"; fi
mv "$stage/$out" "dist/$out"
rmdir "$stage"
shasum -a 256 "dist/$out"
