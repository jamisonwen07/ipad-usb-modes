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
cp Scripts/signing.sh "$work/Scripts/"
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
printf 'invalid\n' >> "$app/Contents/Resources/LICENSE"
reject "$guard" verify "$app"
cp "$new/Contents/Resources/LICENSE" "$app/Contents/Resources/"
/usr/bin/codesign --force --sign - "$app" 2>/dev/null
/usr/bin/codesign --verify --strict "$app"
reject "$guard" verify "$app"
reject ./Scripts/signing.sh compare "$app" "$new"
reject ./Scripts/signing.sh compare "$new" "$app"
/usr/bin/plutil -replace CFBundleIdentifier -string example.invalid "$app/Contents/Info.plist"
reject "$guard" sign "$app"
echo "Signing checks passed (pin, certificate, integrity, ad hoc, bundle ID, update)."
