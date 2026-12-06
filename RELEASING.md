# Building a signed release

This fork has no Sparkle updater. Releases are universal macOS DMGs with Developer ID signing and notarization tickets stapled to both the app and the DMG.

## GitHub Actions

Add these repository secrets, then run **Actions → Release → Run workflow**:

- `APPLE_DEVID_APP_CERT_DATA`: base64-encoded Developer ID Application `.p12`, including its private key.
- `APPLE_DEVID_APP_CERT_PASS`: password for that `.p12`.
- `APPLE_ID_USER`: Apple ID used for notarization.
- `APPLE_ID_PASS`: its app-specific password.

The workflow builds both architectures, runs the self-tests, and uploads `OnlyEQ-VERSION-macOS-universal.dmg` as an artifact. It does not publish a GitHub Release. The Team ID comes from the app's signature. The temporary signing keychain is left to the ephemeral hosted runner to discard.

## Local build

With your signing identity installed and notarization credentials stored using `notarytool store-credentials`:

```sh
bash scripts/build-app.sh release
build/OnlyEQ.app/Contents/MacOS/OnlyEQ --test
APPLE_DEVID_APP_CERT_NAME='Developer ID Application: Your Name (TEAMID)' \
  NOTARY_PROFILE=DeveloperID-notarization bash scripts/package-release.sh
```

On a Command Line Tools installation missing the macOS 27 SwiftUI macro plugin, use the installed macOS 26.5 SDK and native build system:

```sh
SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk \
  BUILD_SYSTEM=native bash scripts/build-app.sh release
```
