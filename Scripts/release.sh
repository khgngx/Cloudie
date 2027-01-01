#!/usr/bin/env bash
# Builds, signs, notarizes and zips a release: Scripts/release.sh <version> <build number>
# It uploads the app to Apple for notarization only; publishing the zip is a separate, manual step.
#
# Needs a paid Apple Developer account:
#   CLOUDIE_SIGN_IDENTITY   "Developer ID Application: Name (TEAMID)", in the login keychain
#   CLOUDIE_NOTARY_PROFILE  a profile saved with `xcrun notarytool store-credentials`
set -euo pipefail
cd "$(dirname "$0")/.."

fail() { echo "error: $*" >&2; exit 1; }

[[ $# -eq 2 ]] || fail "usage: Scripts/release.sh <version> <build number>"
[[ "$1" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail "version must look like 1.2.3, got \"$1\""
[[ "$2" =~ ^[0-9]+$ ]] || fail "build number must be a whole number, got \"$2\""
IDENTITY="${CLOUDIE_SIGN_IDENTITY:-}"
PROFILE="${CLOUDIE_NOTARY_PROFILE:-}"
[[ "$IDENTITY" == "Developer ID Application: "* ]] || fail "set CLOUDIE_SIGN_IDENTITY to a Developer ID Application certificate"
[[ -n "$PROFILE" ]] || fail "set CLOUDIE_NOTARY_PROFILE to a saved notarytool profile"
security find-identity -v -p codesigning | grep -qF "\"$IDENTITY\"" || fail "\"$IDENTITY\" is not in the keychain"
[[ -z "$(git status --porcelain)" ]] || fail "commit or stash changes first"
swift test

CLOUDIE_VERSION="$1" CLOUDIE_BUILD="$2" CLOUDIE_SIGN_IDENTITY="$IDENTITY" CLOUDIE_DISTRIBUTION=1 Scripts/build-app.sh

APP="build/Cloudie.app"
ZIP="build/Cloudie-$1.zip"
rm -f "$ZIP"
ditto -c -k --keepParent "$APP" "$ZIP"
xcrun notarytool submit "$ZIP" --keychain-profile "$PROFILE" --wait
xcrun stapler staple "$APP"
# Zip again so the download carries the stapled ticket and opens offline.
rm -f "$ZIP"
ditto -c -k --keepParent "$APP" "$ZIP"
spctl --assess --type execute --verbose "$APP"
echo "Ready: $ZIP"
