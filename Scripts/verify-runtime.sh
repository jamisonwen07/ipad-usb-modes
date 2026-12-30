#!/bin/bash
# Check each Mach-O slice, including the helper that runs in its own process.
set -euo pipefail
app=${1:?Missing app}
for name in JAiPad PreviewInput; do
    binary="$app/Contents/MacOS/$name"
    /usr/bin/codesign --verify --all-architectures --strict "$binary"
    architectures=$(xcrun lipo -archs "$binary")
    for arch in $architectures; do
        signature=$(/usr/bin/codesign -d --arch "$arch" -vv "$binary" 2>&1)
        if ! grep -Eq '^CodeDirectory .*flags=0x[[:xdigit:]]+\(([^,]+,)*runtime[,)]' <<< "$signature"; then
            echo "$name ($arch) 缺少 Hardened Runtime，已停止。" >&2
            exit 1
        fi
    done
done

# Only the main app opens the AVFoundation device for Smooth USB preview.
/usr/bin/codesign --verify --all-architectures --strict -R='entitlement[com.apple.security.device.camera] exists' "$app"
/usr/bin/codesign --verify --all-architectures --strict -R='! entitlement[com.apple.security.device.camera] exists' "$app/Contents/MacOS/PreviewInput"
