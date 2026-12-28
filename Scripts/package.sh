#!/bin/bash
# Only publish a complete signed bundle after checking the previous installation.
set -euo pipefail
cd "$(dirname "$0")/.."
executable=${1:?Missing executable}
installed=${2:?Missing reference path}
name="iPad USB 模式切換.app"
stage=$(mktemp -d build/package.XXXXXX)
candidate="$stage/$name"
destination="build/$name"
cleanup() {
    if [[ -d "$stage/previous" && ! -e "$destination" ]]; then
        mv "$stage/previous" "$destination" || return 1
    fi
    rm -rf "$stage"
}
trap cleanup EXIT

mkdir -p "$candidate/Contents/MacOS" "$candidate/Contents/Resources"
cp Info.plist "$candidate/Contents/"
cp Resources/AppIcon.icns LICENSE LICENSE-MIT ThirdPartyNotices.txt "$candidate/Contents/Resources/"
cp -R Resources/*.lproj "$candidate/Contents/Resources/"
cp "$executable" "$candidate/Contents/MacOS/iPad USB Modes"
./Scripts/package-input.sh "$candidate"
./Scripts/signing.sh sign "$candidate"
if [[ -e "$installed" || -L "$installed" ]]; then
    ./Scripts/signing.sh compare "$installed" "$candidate"
fi
if [[ -e "$destination" || -L "$destination" ]]; then
    mv "$destination" "$stage/previous"
fi
mv "$candidate" "$destination"
echo "已完成固定簽署：$destination"
