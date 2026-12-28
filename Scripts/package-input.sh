#!/bin/bash
set -euo pipefail
framework=/Library/Developer/PrivateFrameworks/CoreDevice.framework
if [[ -f "$framework/Frameworks/UniversalHID.framework/UniversalHID" ]]; then
    cp build/preview-input/PreviewInput "$1/Contents/MacOS/"
    # A different private ABI may require a rebuild. Never load it into the GUI.
    plutil -extract CFBundleVersion raw -o - "$framework/Resources/Info.plist" >"$1/Contents/Resources/CoreDevice.version"
fi
