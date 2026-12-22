#!/bin/sh
set -eu

cd "$(dirname "$0")"
swift build -c release
binary_dir="$(swift build -c release --show-bin-path)"
app="$PWD/dist/Live Granulator.app"
mkdir -p "$app/Contents/MacOS"
mkdir -p "$app/Contents/Resources"
cp AppIcon.icns "$app/Contents/Resources/BlueSquare.icns"
cp Info.plist "$app/Contents/Info.plist"
cp "$binary_dir/LiveGranulator" "$app/Contents/MacOS/LiveGranulator"
codesign --force --sign - "$app"
touch "$app"
printf '%s\n' "$app"
