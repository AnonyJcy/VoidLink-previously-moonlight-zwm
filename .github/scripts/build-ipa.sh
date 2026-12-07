#!/usr/bin/env bash
set -euo pipefail

source_dir="$1"
dist="$2"
mkdir -p "$dist"
cd "$source_dir"

xcodebuild -version
xcrun --sdk iphoneos --show-sdk-version
git submodule status --recursive
if git submodule status --recursive | grep '^[-+U]'; then
  echo "::error::A submodule is missing or does not match the source commit."
  exit 1
fi

# Use precisely the iOS device archive shipped in the upstream source tree.
python3 - <<'PY'
import hashlib
import json
from pathlib import Path

artifacts = Path("Integrations/EasyTier/Artifacts")
manifest = json.loads((artifacts / "manifest.json").read_text())
for name, expected in manifest["sha256"].items():
    actual = hashlib.file_digest((artifacts / name).open("rb"), "sha256").hexdigest()
    if actual != expected:
        raise SystemExit(f"EasyTier checksum mismatch: {name}")
print(f"Verified upstream EasyTier {manifest['easytier_patched_version']}")
PY

archive="$RUNNER_TEMP/VoidLink.xcarchive"
xcodebuild -project VoidLink.xcodeproj -scheme VoidLink \
  -configuration Release -sdk iphoneos -destination 'generic/platform=iOS' \
  -archivePath "$archive" -onlyUsePackageVersionsFromResolvedFile -scmProvider system \
  ARCHS=arm64 CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY= DEVELOPMENT_TEAM= CURRENT_PROJECT_VERSION="$GITHUB_RUN_NUMBER" \
  archive 2>&1 | tee "$RUNNER_TEMP/xcodebuild.log"

staging="$(mktemp -d)"
trap 'rm -rf "$staging"' EXIT
mkdir "$staging/Payload"
app="$staging/Payload/VoidLink.app"
ditto "$archive/Products/Applications/VoidLink.app" "$app"

plist=/usr/libexec/PlistBuddy
executable="$app/$("$plist" -c 'Print :CFBundleExecutable' "$app/Info.plist")"
framework="$app/Frameworks/VoidLinkEasyTierPayload.framework"
payload="$framework/$("$plist" -c 'Print :CFBundleExecutable' "$framework/Info.plist")"

# ld may ad-hoc sign arm64 output even when Xcode signing is disabled.
while IFS= read -r -d '' binary; do
  if [[ "$(file -b "$binary")" == *Mach-O* ]] && codesign -d "$binary" 2>/dev/null; then
    codesign --remove-signature "$binary"
  fi
done < <(find "$app" -type f -print0)
find "$app" -depth -type d -name _CodeSignature -exec rm -rf {} +
find "$app" -type f -name embedded.mobileprovision -delete

for binary in "$executable" "$payload"; do
  [[ "$(xcrun lipo -archs "$binary")" == arm64 ]]
  xcrun vtool -show-build "$binary" | tee "$RUNNER_TEMP/macho-platform.txt"
  grep -Eq 'platform[[:space:]]+IOS$' "$RUNNER_TEMP/macho-platform.txt"
  if codesign -d "$binary" 2>/dev/null; then
    echo "::error::Unexpected code signature in $binary."
    exit 1
  fi
done
xcrun nm -gU "$payload" > "$RUNNER_TEMP/easytier-exports.txt"
grep -Eq '[[:space:]]_vl_et_start$' "$RUNNER_TEMP/easytier-exports.txt"
"$plist" -c 'Print :NSLocalNetworkUsageDescription' "$app/Info.plist"
"$plist" -c 'Print :UISupportedExternalAccessoryProtocols' "$app/Info.plist"

cp LICENSE.txt "$app/VoidLink-LICENSE.txt"
cp Integrations/EasyTier/Artifacts/EasyTier-LICENSE.txt "$app/EasyTier-LICENSE.txt"
cp README.md "$app/VoidLink-ATTRIBUTION.md"
ditto -c -k --keepParent "$staging/Payload" "$dist/VoidLink.ipa"
unzip -tq "$dist/VoidLink.ipa"

{
  printf 'iOS %s+ device IPA; EasyTier payload minimum iOS %s.\n\n' \
    "$("$plist" -c 'Print :MinimumOSVersion' "$app/Info.plist")" \
    "$("$plist" -c 'Print :MinimumOSVersion' "$framework/Info.plist")"
  (cd "$dist" && shasum -a 256 VoidLink.ipa)
} | tee -a "$GITHUB_STEP_SUMMARY"
