#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
swift build --configuration release --product PulseBar
bin="$(swift build --configuration release --show-bin-path)/PulseBar"
mkdir -p dist
stage="$(mktemp -d "$PWD/.build/bundle.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
app="$stage/Пульс.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin" "$app/Contents/MacOS/PulseBar"
strip -x "$app/Contents/MacOS/PulseBar"
cp Resources/Info.plist "$app/Contents/Info.plist"
swift Tools/Icon.swift "$stage/Pulse.iconset"
iconutil -c icns -o "$app/Contents/Resources/Pulse.icns" "$stage/Pulse.iconset"
plutil -lint "$app/Contents/Info.plist"
codesign --force --sign - --identifier local.pulsebar.monitor --timestamp=none "$app"
codesign --verify --strict --verbose=2 "$app"
ditto -c -k --keepParent --norsrc "$app" "$stage/PulseBar.zip"
if [[ -e 'dist/Пульс.app' ]]; then
    if [[ "$(plutil -extract CFBundleIdentifier raw 'dist/Пульс.app/Contents/Info.plist')" != local.pulsebar.monitor ]]; then
        echo 'В dist уже есть другое приложение с именем «Пульс».' >&2
        exit 1
    fi
    mv 'dist/Пульс.app' "$stage/old.app"
fi
mv "$app" 'dist/Пульс.app'
mv "$stage/PulseBar.zip" dist/PulseBar.zip
echo "Готово: $PWD/dist/Пульс.app"
