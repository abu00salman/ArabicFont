#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
command -v xcodebuild >/dev/null || { echo "macOS with Xcode 26 or later required"; exit 1; }
command -v xcodegen >/dev/null || { echo "Install XcodeGen: brew install xcodegen"; exit 1; }
xcodegen generate
xcodebuild -project ArabicFont.xcodeproj -scheme ArabicFont -configuration Release -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath build-device CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" build
app="build-device/Build/Products/Release-iphoneos/ArabicFont.app"
test -f "$app/ArabicFont"
test -d "$app/PlugIns/ArabicFontMessages.appex"
mkdir -p dist
stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
mkdir "$stage/Payload"
ditto "$app" "$stage/Payload/ArabicFont.app"
rm -f dist/ArabicFontPro-1.0.0-unsigned.ipa
(cd "$stage" && zip -qry "$OLDPWD/dist/ArabicFontPro-1.0.0-unsigned.ipa" Payload)
unzip -tq dist/ArabicFontPro-1.0.0-unsigned.ipa
shasum -a 256 dist/*.ipa >dist/SHA256SUMS.txt
