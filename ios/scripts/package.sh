#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
if [[ "$(uname -s)" != Darwin ]]; then echo 'Requires macOS and Xcode.' >&2; exit 1; fi
bash ios/scripts/build-go.sh device
python3 ios/scripts/notices.py
source_revision="$(git rev-parse HEAD)"
# GitHub starts a fresh workflow at run 1. Keep upgrades above the predecessor.
build_number="${UNORA_BUILD_NUMBER:-$((100 + ${GITHUB_RUN_NUMBER:-12}))}"
version="$(sed -nE "s/^[[:space:]]+MARKETING_VERSION: '([0-9]+\.[0-9]+\.[0-9]+)'$/\1/p" ios/project.yml)"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && "$build_number" =~ ^[0-9]+$ ]]
if [[ "${GITHUB_REF_TYPE:-}" == tag ]]; then [[ "${GITHUB_REF_NAME:-}" == "ios-v$version" ]]; fi
if [[ -n "${SPOTIFY_CLIENT_ID:-}" && ! "${SPOTIFY_CLIENT_ID:-}" =~ ^[A-Fa-f0-9]{32}$ ]]; then
  echo 'Invalid public Spotify client configuration' >&2
  exit 1
fi
xcodegen generate --spec ios/project.yml
xcodebuild -project ios/MusicDL.xcodeproj -scheme MusicDL -configuration Release \
  -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath ios/build/DerivedData \
  CODE_SIGNING_ALLOWED=NO SPOTIFY_CLIENT_ID="${SPOTIFY_CLIENT_ID:-}" CURRENT_PROJECT_VERSION="$build_number" UNORA_SOURCE_REVISION="$source_revision" \
  PRODUCT_BUNDLE_IDENTIFIER="${IOS_APP_ID:-com.guohuiyuan.musicdl.nativedesign}" build
app="$PWD/ios/build/DerivedData/Build/Products/Release-iphoneos/MusicDL.app"
plist="$app/Info.plist"
plutil -lint "$plist"
[[ "$(plutil -extract UIBackgroundModes.0 raw -o - "$plist")" == audio ]]
[[ " $(lipo -archs "$app/MusicDL") " == *' arm64 '* ]]
[[ "$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$plist")" == "${IOS_APP_ID:-com.guohuiyuan.musicdl.nativedesign}" ]]
[[ "$(/usr/libexec/PlistBuddy -c 'Print CFBundleDisplayName' "$plist")" == Unora ]]
[[ "$(/usr/libexec/PlistBuddy -c 'Print CFBundleName' "$plist")" == Unora ]]
[[ "$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$plist")" == "$version" ]]
[[ "$(/usr/libexec/PlistBuddy -c 'Print CFBundleVersion' "$plist")" == "$build_number" ]]
icon_base="$(/usr/libexec/PlistBuddy -c 'Print CFBundleIcons:CFBundlePrimaryIcon:CFBundleIconFiles:0' "$plist")"
swift ios/scripts/icon.swift ios/MusicDL/Assets.xcassets/UnoraIcon.appiconset/Unora-Default.png "$app/${icon_base}@2x.png"
[[ "$(/usr/libexec/PlistBuddy -c 'Print UnoraSourceRevision' "$plist")" == "$source_revision" ]]
codesign --remove-signature "$app" 2>/dev/null || true
package_dir="$(mktemp -d "$PWD/ios/build/Package.XXXXXX")"
trap 'rm -rf "$package_dir"' EXIT
mkdir -p "$package_dir/Payload"
ditto "$app" "$package_dir/Payload/MusicDL.app"
ipa="Unora-v$version-Build$build_number.ipa"
output="$PWD/$ipa"
rm -f "$output"
(cd "$package_dir" && zip -qry "$output" Payload)
unzip -tq "$output"
python3 ios/scripts/verify-ipa.py "$output" --bundle-id "${IOS_APP_ID:-com.guohuiyuan.musicdl.nativedesign}" \
  --output Unora-verification.json
python3 - "$output" "${IOS_APP_ID:-com.guohuiyuan.musicdl.nativedesign}" <<'PY'
import json, plistlib, sys, zipfile
with zipfile.ZipFile(sys.argv[1]) as archive:
    info = plistlib.loads(archive.read('Payload/MusicDL.app/Info.plist'))
    for key in ('CFBundleDisplayName', 'CFBundleName'):
        assert info[key] == 'Unora', (key, info[key])
    assert info['CFBundleIdentifier'] == sys.argv[2]
    print('Packaged IPA metadata: ' + json.dumps({key: info[key] for key in (
        'CFBundleDisplayName', 'CFBundleName', 'CFBundleIdentifier', 'CFBundleVersion'
    )}))
PY
shasum -a 256 "$ipa" > "$ipa.sha256"
git rev-parse HEAD > Unora-source.txt
cp LICENSE Unora-LICENSE.txt
cp ios/MusicDL/ThirdPartyNotices.txt Unora-ThirdPartyNotices.txt
git archive --format=zip -o Unora-source.zip HEAD
echo 'Unsigned IPA prepared for SideStore re-signing. Device acceptance is still required.'
