#!/bin/bash
# Sign and notarize the app, then package it in a signed and notarized DMG.
set -euo pipefail
cd "$(dirname "$0")/.."

APP="build/OnlyEQ.app"
: "${APPLE_DEVID_APP_CERT_NAME:?Developer ID Application identity is required}"
VERSION=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Contents/Info.plist")

codesign --force --sign "$APPLE_DEVID_APP_CERT_NAME" --options runtime --timestamp "$APP"
codesign --verify --strict "$APP"
TEAM_ID=$(codesign -dv --verbose=2 "$APP" 2>&1 | sed -n 's/^TeamIdentifier=//p')

# Local builds can reuse a notarytool Keychain profile; CI uses repository secrets.
if [[ -n "${NOTARY_PROFILE:-}" ]]; then
    NOTARY_ARGS=(--keychain-profile "$NOTARY_PROFILE")
else
    : "${APPLE_ID_USER:?Apple ID is required}"
    : "${APPLE_ID_PASS:?Apple app-specific password is required}"
    NOTARY_ARGS=(--apple-id "$APPLE_ID_USER" --password "$APPLE_ID_PASS" --team-id "$TEAM_ID")
fi

notarize() {
    local result="build/notarization.json"
    local submission
    xcrun notarytool submit "$1" "${NOTARY_ARGS[@]}" --wait --timeout 25m --output-format json > "$result"
    cat "$result"
    if [[ "$(plutil -extract status raw "$result")" != Accepted ]]; then
        submission=$(plutil -extract id raw "$result")
        xcrun notarytool log "$submission" "${NOTARY_ARGS[@]}" || true
        return 1
    fi
}

# Staple before making the DMG so the installed app carries its own ticket.
ditto -c -k --keepParent "$APP" build/OnlyEQ-notarization.zip
notarize build/OnlyEQ-notarization.zip
xcrun stapler staple "$APP"
xcrun stapler validate "$APP"

STAGING="build/dmg"
rm -rf "$STAGING"
mkdir -p "$STAGING" dist
ditto "$APP" "$STAGING/OnlyEQ.app"
ln -s /Applications "$STAGING/Applications"
DMG="dist/OnlyEQ-$VERSION-macOS-universal.dmg"
hdiutil create -volname OnlyEQ -srcfolder "$STAGING" -format UDZO -ov "$DMG"
codesign --sign "$APPLE_DEVID_APP_CERT_NAME" --timestamp "$DMG"
notarize "$DMG"
xcrun stapler staple "$DMG"
xcrun stapler validate "$DMG"
codesign --verify --strict "$APP"
codesign --verify --strict "$DMG"
spctl --assess --type execute --verbose=2 "$APP"
spctl --assess --type open --context context:primary-signature --verbose=2 "$DMG"
printf '\nRelease ready: %s\n' "$DMG"
