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
if [[ -f "$app/Contents/MacOS/PreviewInput" ]]; then
    codesign --force --sign - "$app/Contents/MacOS/PreviewInput"
    codesign -d -vv "$app/Contents/MacOS/PreviewInput" 2>&1 | grep -Fx 'Signature=adhoc' >/dev/null
fi
codesign --force --sign - "$app"
codesign --verify --all-architectures --strict "$app"
for arch in arm64 x86_64; do
    # Drain all output so pipefail cannot treat a successful match as SIGPIPE.
    codesign -d --arch "$arch" -vv "$app" 2>&1 | grep -Fx 'Signature=adhoc' >/dev/null
done
echo "$app"
