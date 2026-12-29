#!/bin/bash
set -euo pipefail
helper=build/preview-input/PreviewInput
architectures=" $(xcrun lipo -archs "$helper") "
[[ "$architectures" == *" arm64 "* && "$architectures" == *" x86_64 "* ]] || exit 1
cp "$helper" "$1/Contents/MacOS/"
