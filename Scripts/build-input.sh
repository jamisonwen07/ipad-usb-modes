#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="$HOME/.cargo/bin:$PATH"
export MACOSX_DEPLOYMENT_TARGET=14.0
export CARGO_TARGET_DIR="$PWD/build/usb-cargo"
# Strip build-machine paths from release artifacts, including panic locations.
export CARGO_ENCODED_RUSTFLAGS="--remap-path-prefix=$HOME=/build"$'\x1f'"--remap-path-prefix=$PWD=/src"
out=build/preview-input
mkdir -p "$out"
if [[ ${1:-} == test ]]; then
    cargo test --locked --manifest-path InputBridge/Cargo.toml
    exit
fi
for arch in arm64 x86_64; do
    rust="${arch/arm64/aarch64}-apple-darwin"
    cargo build --locked --manifest-path InputBridge/Cargo.toml --release --target "$rust"
    xcrun swiftc -target "$arch-apple-macosx14.0" -module-cache-path build/ModuleCache -O -parse-as-library \
        -import-objc-header InputBridge/Device.h -module-name PreviewInput \
        InputBridge/PreviewInput.swift InputBridge/DeveloperImage.swift Sources/PreviewGeometry.swift \
        "$CARGO_TARGET_DIR/$rust/release/libipad_usb_input.a" -framework IOKit \
        -o "$out/PreviewInput-$arch"
done
xcrun lipo -create "$out/PreviewInput-arm64" "$out/PreviewInput-x86_64" -output "$out/PreviewInput"
