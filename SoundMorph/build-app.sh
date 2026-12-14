#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export MACOSX_DEPLOYMENT_TARGET=14.0
mkdir -p .vendor
if [[ ! -x .vendor/macos14/bin/lame ]]; then
    curl -fL --retry 2 https://downloads.sourceforge.net/project/lame/lame/3.100/lame-3.100.tar.gz -o .vendor/lame.tar.gz
    echo "ddfe36cab873794038ae2c1210557ad34857a4b6bdc515785d1da9e175b1da1e  .vendor/lame.tar.gz" | shasum -a 256 -c -
    mkdir -p .vendor/lame-source
    tar xf .vendor/lame.tar.gz -C .vendor/lame-source --strip-components=1
    prefix="$PWD/.vendor/macos14"
    (cd .vendor/lame-source && ./configure --prefix="$prefix" --disable-shared --disable-decoder --disable-gtktest --disable-nasm && make clean && make -j "$(sysctl -n hw.ncpu)" && make install)
fi
swift build -c release
app="$PWD/dist/Sound Morph.app"
mkdir -p "$app/Contents/"{MacOS,Resources}
cp "$(swift build -c release --show-bin-path)/SoundMorph" "$app/Contents/MacOS/"
cp .vendor/macos14/bin/lame "$app/Contents/Resources/"
cp .vendor/lame-source/COPYING "$app/Contents/Resources/LAME-LICENSE.txt"
cp Info.plist "$app/Contents/"
codesign --force --sign - "$app"
echo "$app"
