#!/bin/zsh
set -euo pipefail

project_dir="${0:A:h:h}"
configuration="release"
app_dir="$project_dir/dist/studiostrauhal.app"
contents="$app_dir/Contents"

cd "$project_dir"
swift build -c "$configuration"
binary_dir="$(swift build -c "$configuration" --show-bin-path)"

mkdir -p "$contents/MacOS" "$contents/Resources"
cp "$binary_dir/studiostrauhal" "$contents/MacOS/studiostrauhal"
cp "$project_dir/Resources/Info.plist" "$contents/Info.plist"
cp "$project_dir/Resources/AppIcon.icns" "$contents/Resources/AppIcon.icns"
codesign --force --deep --sign - "$app_dir"

echo "$app_dir"
