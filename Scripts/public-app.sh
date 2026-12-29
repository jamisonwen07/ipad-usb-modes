#!/bin/bash
# Build a separate public app. Do not copy the locally signed app or read its signing identity.
set -euo pipefail
cd "$(dirname "$0")/.."
make check-localizations
make binary ARCH=arm64
make binary ARCH=x86_64
make preview-input
out=$(mktemp -d build/public.XXXXXX)
app="$out/iPad USB 模式切換.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Info.plist "$app/Contents/"
cp Resources/AppIcon.icns LICENSE LICENSE-MIT ThirdPartyNotices.txt "$app/Contents/Resources/"
cp -R Resources/*.lproj "$app/Contents/Resources/"
xcrun lipo -create build/arm64/iPadUSBModes build/x86_64/iPadUSBModes -output "$app/Contents/MacOS/iPad USB Modes"
./Scripts/package-input.sh "$app"
helper="$app/Contents/MacOS/PreviewInput"
main="$app/Contents/MacOS/iPad USB Modes"
# Linked native objects can retain absolute paths in the Mach-O debug map
# even with Rust path remapping enabled. Only strip the public copies.
for binary in "$main" "$helper"; do
    if codesign -d "$binary" 2>/dev/null; then
        codesign --remove-signature "$binary"
    fi
    xcrun strip -S "$binary"
done
codesign --force --sign - "$helper"
codesign --force --sign - "$app"
codesign --verify --deep --all-architectures --strict "$app"
for arch in arm64 x86_64; do
    for target in "$app" "$helper"; do
        codesign -d --arch "$arch" -vv "$target" 2>&1 | grep -Fx 'Signature=adhoc' >/dev/null
    done
done
python3 - "$main" "$helper" <<'PY'
import os
import sys
from pathlib import Path

paths = ["/Users/", "/var/folders/", os.path.expanduser("~"), os.getcwd()]
for name in sys.argv[1:]:
    binary = Path(name).read_bytes()
    if any(p.encode(enc) in binary for p in paths if len(p) > 1
           for enc in ("utf-8", "utf-16le", "utf-16be")):
        sys.exit(f"Local build path found in {Path(name).name}. Public build rejected.")
PY
echo "$app"
