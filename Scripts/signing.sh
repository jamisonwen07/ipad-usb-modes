#!/bin/bash
# Store only the public certificate fingerprint. The signing key stays in Keychain.
set -euo pipefail
cd "$(dirname "$0")/.."
pin=.signing-identity
bundle=io.github.jamisonwen07.ipad-usb-modes

fail() { echo "$*" >&2; exit 1; }

identities() {
    /usr/bin/security find-identity -v -p codesigning |
        awk '$3 == "\"Apple" && $4 == "Development:" { print toupper($2) }' | sort -u
}

check_identity() {
    [[ "$identity" =~ ^[0-9A-F]{40}$ ]] || fail "簽署指紋格式錯誤，已停止。"
    identities | grep -Fxq "$identity" ||
        fail "找不到指定的有效 Apple Development 憑證與私鑰，已停止。請檢查 Xcode 及鑰匙圈。"
}

pin_identity() {
    [[ ! -e "$pin" && ! -L "$pin" ]] || fail "已有簽署設定，請先檢查，避免意外更換。"
    if [[ -n "$1" ]]; then
        identity=$(printf '%s' "$1" | tr 'a-f' 'A-F')
    else
        identity=$(identities)
        [[ -n "$identity" ]] || fail "請先在 Xcode 建立 Apple Development 憑證。"
        [[ "$identity" != *$'\n'* ]] || fail "有多張憑證，請用 make pin-signing IDENTITY=憑證指紋 選定一張。"
    fi
    check_identity
    (set -C; printf '%s\n' "$identity" > "$pin")
    echo "已固定本機的 Apple Development 簽署身分。"
}

check_bundle() {
    [[ -d "$1" && ! -L "$1" ]] || fail "找不到 App 或路徑為符號連結。"
    [[ $(/usr/bin/plutil -extract CFBundleIdentifier raw "$1/Contents/Info.plist") == "$bundle" ]] ||
        fail "App 識別碼不同，已停止。"
}

verify() {
    check_bundle "$1"
    /usr/bin/codesign --verify --all-architectures --strict -R="identifier \"$bundle\" and anchor apple generic and certificate leaf = H\"$identity\"" "$1" ||
        fail "簽章、識別碼或憑證不符，請勿覆蓋已安裝的版本。"
}

requirement() {
    local rule
    rule=$(/usr/bin/codesign -d -r- "$1" 2>&1 | sed -nE 's/^(# )?designated => //p')
    [[ -n "$rule" && "$rule" != *cdhash* ]] || fail "無法取得穩定的簽署要求。"
    printf '%s\n' "$rule"
}

compare() {
    verify "$1"
    verify "$2"
    # Older installations can predate Hardened Runtime. Only require it on the candidate.
    ./Scripts/verify-runtime.sh "$2"
    local previous next
    previous=$(requirement "$1")
    next=$(requirement "$2")
    /usr/bin/codesign --verify --all-architectures --strict -R="$previous" "$2"
    /usr/bin/codesign --verify --all-architectures --strict -R="$next" "$1"
    echo "兩版使用相同的簽署憑證，且雙向通過 macOS 指定要求檢查。"
}

if [[ ${1:-} == pin ]]; then
    pin_identity "${2:-}"
    exit 0
fi
[[ -f "$pin" && ! -L "$pin" ]] || fail "尚未設定固定簽署身分，請先執行 make pin-signing。"
identity=$(cat "$pin")
[[ "$identity" =~ ^[0-9A-F]{40}$ ]] || fail "本機簽署設定無效。"
case "${1:-}" in
    check) check_identity ;;
    sign)
        check_identity
        check_bundle "$2"
        /usr/bin/codesign --force --options runtime --sign "$identity" --identifier "$bundle.preview-input" "$2/Contents/MacOS/PreviewInput"
        /usr/bin/codesign --force --options runtime --entitlements JAiPad.entitlements --sign "$identity" "$2"
        verify "$2"
        ./Scripts/verify-runtime.sh "$2"
        requirement "$2" >/dev/null ;;
    verify) verify "$2" ;;
    compare) compare "$2" "$3" ;;
    *) fail "用法：$0 pin [指紋] | check | sign App | verify App | compare 舊版 新版" ;;
esac
