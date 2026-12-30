#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
old=${1:?Missing reference app}
new=${2:?Missing candidate}
./Scripts/signing.sh compare "$old" "$new"

# Exercise failure cases in a separate directory. Never rewrite the real pin or app.
work=$(mktemp -d "$PWD/build/sign-tests.XXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir "$work/Scripts"
cp Scripts/signing.sh Scripts/verify-runtime.sh "$work/Scripts/"
cp JAiPad.entitlements "$work/"
guard="$work/Scripts/signing.sh"
reject() {
    if "$@" >"$work/result" 2>&1; then
        echo "應拒絕但通過：$1 $2" >&2
        exit 1
    fi
}
reject "$guard" check
printf '%s\n' '-' > "$work/.signing-identity"
reject "$guard" check
reject "$guard" pin
printf '%040d\n' 0 > "$work/.signing-identity"
reject "$guard" check
reject "$guard" verify "$PWD/$new"
cp .signing-identity "$work/"
app="$work/Test.app"
ditto "$new" "$app"
"$guard" verify "$app"
./Scripts/verify-runtime.sh "$app"
printf 'invalid\n' >> "$app/Contents/Resources/LICENSE"
reject "$guard" verify "$app"
cp "$new/Contents/Resources/LICENSE" "$app/Contents/Resources/"
/usr/bin/codesign --force --entitlements JAiPad.entitlements --sign - "$app" 2>/dev/null
/usr/bin/codesign --verify --strict "$app"
reject ./Scripts/verify-runtime.sh "$app"
reject "$guard" verify "$app"
reject ./Scripts/signing.sh compare "$app" "$new"
reject ./Scripts/signing.sh compare "$new" "$app"
# A valid runtime signature alone cannot grant access to Smooth USB capture.
/usr/bin/codesign --force --options runtime --sign - "$app" 2>/dev/null
reject ./Scripts/verify-runtime.sh "$app"
# A hardened outer bundle must not mask a non-hardened helper.
/usr/bin/codesign --force --sign - "$app/Contents/MacOS/PreviewInput" 2>/dev/null
/usr/bin/codesign --force --options runtime --entitlements JAiPad.entitlements --sign - "$app" 2>/dev/null
/usr/bin/codesign --verify --deep --all-architectures --strict "$app"
reject ./Scripts/verify-runtime.sh "$app"
# The input helper has no reason to open camera devices.
/usr/bin/codesign --force --options runtime --entitlements JAiPad.entitlements --sign - "$app/Contents/MacOS/PreviewInput" 2>/dev/null
/usr/bin/codesign --force --options runtime --entitlements JAiPad.entitlements --sign - "$app" 2>/dev/null
reject ./Scripts/verify-runtime.sh "$app"
/usr/bin/plutil -replace CFBundleIdentifier -string example.invalid "$app/Contents/Info.plist"
reject "$guard" sign "$app"
echo "Signing checks passed (pin, certificate, integrity, runtime, ad hoc, bundle ID, update)."
