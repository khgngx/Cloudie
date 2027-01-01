# Releases and auto-update (#11)

**Status: the release script is ready but has never run to the end**, because it needs a paid Apple
Developer account. Auto-update is not started.

## What is needed
1. A paid Apple Developer account and a **Developer ID Application** certificate in the login keychain.
2. A saved notarization profile: `xcrun notarytool store-credentials CloudieNotary`.
3. Approval to add [Sparkle 2](https://sparkle-project.org), which would be Cloudie's first dependency.

## Making a release
```sh
export CLOUDIE_SIGN_IDENTITY="Developer ID Application: <Name> (<Team ID>)"
export CLOUDIE_NOTARY_PROFILE="CloudieNotary"
Scripts/release.sh 0.2.0 2
```
The script runs the tests, signs the app and widget with the hardened runtime, notarizes, staples and
writes `build/Cloudie-0.2.0.zip`. Open that zip on a clean Mac before uploading it to GitHub Releases.

## Auto-update, once approved
- Add Sparkle through SwiftPM and copy its framework into the app in `Scripts/build-app.sh`.
- Keep the EdDSA private key in the keychain, never in the repository; put the public key in Info.plist.
- Publish `appcast.xml` with each release, then check that an older build updates itself.
