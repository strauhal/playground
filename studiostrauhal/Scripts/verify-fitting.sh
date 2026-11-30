#!/bin/zsh
set -euo pipefail
project_dir="${0:A:h:h}"
cd "$project_dir"
swift build
binary_dir="$(swift build --show-bin-path)"
objects=("$binary_dir/studiostrauhal.build/"*.swift.o)
filtered=()
for object in "${objects[@]}"; do
    if [[ "${object:t}" != "Pix2PixStudioApp.swift.o" ]]; then
        filtered+=("$object")
    fi
done
verification_dir="$(mktemp -d)"
trap 'rm -rf "$verification_dir"' EXIT
swiftc -parse-as-library -I "$binary_dir/Modules" Scripts/verify-fitting.swift "${filtered[@]}" -o "$verification_dir/verify"
"$verification_dir/verify"
