#!/bin/bash
# Compare only. Never check out upstream files or update the embedded sender.
set -euo pipefail
cd "$(dirname "$0")/.."
repo=Upstream/opendisplay
url=https://github.com/peetzweg/opendisplay.git
read -r version base < Vendor/OpenDisplay/VERSION
case "${1:-}" in
  --offline) ;;
  "")
    if [[ ! -d "$repo/.git" ]]; then
      git clone "$url" "$repo"
    else
      [[ "$(git -C "$repo" remote get-url origin)" == "$url" ]] || {
        echo "來源與 OpenDisplay 官方倉庫不符，已取消下載。" >&2
        exit 1
      }
      git -C "$repo" fetch --tags origin main:refs/remotes/origin/main
    fi ;;
  *) echo "用法：$0 [--offline]" >&2; exit 2 ;;
esac
[[ -d "$repo/.git" ]] || { echo '請先執行 make check-opendisplay 下載上游。' >&2; exit 1; }
upstream() { git --no-pager -C "$repo" "$@"; }
[[ "$(upstream rev-parse "$version^{commit}")" == "$base" ]] || {
  echo '上游標籤和鎖定版本不符，請先人工確認。' >&2
  exit 1
}
head=$(upstream rev-parse origin/main)
latest=$(upstream tag -l 'v*' --sort=-v:refname | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | sed -n '1p')
echo "內建基準 $version (${base:0:10})　最新正式標籤 ${latest}　origin/main ${head:0:10}"
echo "https://github.com/peetzweg/opendisplay/compare/$version...main"
echo '上游新提交（最近 20 筆）'
upstream log --oneline -20 "$base..$head"
echo 'Mac、協定與 iPad 接收端變更'
paths=(Mac Shared iOS MacTests PROTOCOL.md COMPATIBILITY.md project.yml LICENSE)
if upstream diff --quiet "$base" "$head" -- "${paths[@]}"; then
  echo '無變更'
else
  upstream diff --name-only "$base" "$head" -- "${paths[@]}" | while IFS= read -r file; do
    case "$file" in
      Mac/Usbmux.swift) area=USB連線 ;;
      Mac/MacSender.swift) area=串流與重連 ;;
      Mac/*Encoder*|Mac/StreamConfiguration.swift) area=編碼與畫質 ;;
      Mac/*Display*|Mac/*Canvas*|Mac/DesktopPolicy.swift) area=桌面與顯示器 ;;
      Mac/InputInjector.swift) area=觸控輸入 ;;
      Mac/PhoneInfo.swift|Shared/*|PROTOCOL.md|COMPATIBILITY.md) area=共用功能與協定相容性 ;;
      iOS/*) area=iPad接收端 ;;
      project.yml|LICENSE) area=建置或授權 ;;
      *) area=其他Mac功能或測試 ;;
    esac
    printf '  [%s] %s\n' "$area" "$file"
  done
fi
echo '內建檔案差異（左欄是上游變更，右欄是本專案調整）'
for file in Vendor/OpenDisplay/{Mac,Shared}/* Vendor/OpenDisplay/LICENSE; do
  [[ -f "$file" ]] || continue
  path=${file#Vendor/OpenDisplay/}
  old=$(upstream rev-parse "$base:$path")
  new=$(upstream rev-parse --verify -q "$head:$path" || echo removed)
  local_hash=$(git hash-object --no-filters "$file")
  left='　　'; right='　　'
  if [[ "$old" != "$new" ]]; then left='上游'; fi
  if [[ "$old" != "$local_hash" ]]; then right='本機'; fi
  if [[ "$old" != "$new" || "$old" != "$local_hash" ]]; then
    echo "$left  $right  $path"
  fi
done
