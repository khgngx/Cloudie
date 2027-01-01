# Signed & Notarized Releases with Auto-Update (#11)

## Prerequisites
- Paid Apple Developer account with a **Developer ID Application** certificate.
- App-specific password or App Store Connect API key for `notarytool`.
- Approval before adding an external auto-update dependency (e.g. **Sparkle**).

## Release Pipeline Outline
1. Build release binary (`swift build -c release`) and assemble `Cloudie.app` via `Scripts/build-app.sh`.
2. Codesign with hardened runtime and timestamp:
   ```sh
   codesign --force --options runtime --timestamp \
     --sign "Developer ID Application: <Team Name> (<Team ID>)" \
     Cloudie.app
   ```
3. Zip and submit for notarization:
   ```sh
   ditto -c -k --keepParent Cloudie.app Cloudie.zip
   xcrun notarytool submit Cloudie.zip --keychain-profile "CloudieNotary" --wait
   xcrun stapler staple Cloudie.app
   ```
4. Re-zip the stapled app (or package into a DMG) and upload to GitHub Releases.

## Auto-Update Plan
- Once approved, integrate **Sparkle 2** via SwiftPM.
- Host `appcast.xml` on GitHub Pages or inside the release assets.
- Sign release archives with Sparkle's EdDSA key and verify updates from an older build.
