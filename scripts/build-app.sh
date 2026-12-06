#!/bin/bash
# Build OnlyEQ.app from the SwiftPM package (no Xcode required).
#   ./scripts/build-app.sh            debug build, host arch
#   ./scripts/build-app.sh release    universal (arm64 + x86_64) release build
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${1:-debug}"
APP="build/OnlyEQ.app"
# Set to a Developer ID Application identity (or its SHA-1) for personal builds.
SIGN_IDENTITY="${SIGN_IDENTITY:--}"
# Use the native build layout expected by the bundle paths below.
BUILD_FLAGS=(--build-system "${BUILD_SYSTEM:-native}")

if [ "$CONFIG" = "release" ]; then
    # CLT has no xcbuild, so multi-arch needs per-triple builds + lipo.
    swift build "${BUILD_FLAGS[@]}" -c release --triple arm64-apple-macosx14.4
    swift build "${BUILD_FLAGS[@]}" -c release --triple x86_64-apple-macosx14.4
    mkdir -p build
    lipo -create \
        .build/arm64-apple-macosx/release/OnlyEQ \
        .build/x86_64-apple-macosx/release/OnlyEQ \
        -output build/OnlyEQ-universal
    BIN="build/OnlyEQ-universal"
    RESOURCE_BUNDLE=".build/arm64-apple-macosx/release/OnlyEQ_OnlyEQ.bundle"
else
    swift build "${BUILD_FLAGS[@]}" -c "$CONFIG"
    BIN="$(swift build "${BUILD_FLAGS[@]}" -c "$CONFIG" --show-bin-path)/OnlyEQ"
    RESOURCE_BUNDLE="$(swift build "${BUILD_FLAGS[@]}" -c "$CONFIG" --show-bin-path)/OnlyEQ_OnlyEQ.bundle"
fi

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Resources/Info.plist "$APP/Contents/"
cp "$BIN" "$APP/Contents/MacOS/OnlyEQ"
[ -d "$RESOURCE_BUNDLE" ] && cp -R "$RESOURCE_BUNDLE" "$APP/Contents/Resources/"
[ -f Resources/AppIcon.icns ] && cp Resources/AppIcon.icns "$APP/Contents/Resources/"

if [ "$SIGN_IDENTITY" = "-" ]; then
    # Preserve the upstream local-build permission identity.
    codesign --force --sign - \
        --identifier com.onlyeq.app \
        --requirements '=designated => identifier "com.onlyeq.app"' \
        "$APP"
else
    # Use the default certificate-bound requirement and Hardened Runtime.
    codesign --force --sign "$SIGN_IDENTITY" --options runtime --timestamp "$APP"
fi
codesign --verify --strict --verbose=2 "$APP"

echo "Built $APP"
