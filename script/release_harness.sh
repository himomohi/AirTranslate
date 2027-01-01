#!/bin/bash
# Native open-source release checks, including a read-only check of an existing set.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
working_directory="$PWD"
cd "$ROOT"
# shellcheck source=script/app_metadata.sh
source script/app_metadata.sh
mode="${1:-build}"
product="$ROOT/Release/product"

case "$mode" in
  --help|-h)
    echo "Usage: $0 [build | verify [release-directory]]"
    echo "build runs tests and packages both ZIPs and DMGs. verify reads a previously built set."
    echo "Neither command uploads files or changes GitHub settings."
    exit 0 ;;
  build) [[ $# -le 1 ]] || exit 2 ;;
  verify)
    [[ $# -le 2 ]] || exit 2
    product="${2:-$product}"
    [[ "$product" == /* ]] || product="$working_directory/$product"
    ;;
  *) echo "Use build, verify, or --help." >&2; exit 2 ;;
esac
if [[ "$(uname -s)" != Darwin || "$(uname -m)" != arm64 ]]; then
  echo "Use an Apple Silicon Mac without Rosetta for native release checks." >&2
  exit 1
fi

export LC_ALL=C PYTHONUTF8=1
if [[ "$mode" == build ]]; then
  python3 script/update_copyright.py --check
fi
python3 script/check_release_readmes.py "$VERSION"
scratch="$(mktemp -d "${TMPDIR:-/tmp}/airtranslate-release.XXXXXX")"
mount="$scratch/mounted"
mounted=0
cleanup() {
  if [[ "$mounted" == 1 ]]; then
    hdiutil detach "$mount" >/dev/null || { echo "Could not unmount $mount" >&2; return 1; }
  fi
  rm -rf "$scratch"
}
trap cleanup EXIT

stress_test() {
  local filter="$1" expected="$2" log="$scratch/test.log" attempt
  for attempt in {1..20}; do
    echo "Regression $attempt/20 ($filter)"
    swift test --filter "$filter" 2>&1 | tee "$log"
    grep -Fq "Test run with $expected passed" "$log" || {
      echo "Expected $expected for $filter" >&2
      exit 1
    }
  done
}

if [[ "$mode" == build ]]; then
  command -v cmake >/dev/null || { echo "Install CMake before building." >&2; exit 1; }
  xcodebuild -version
  swift --version
  sdk="$(xcrun --sdk macosx --show-sdk-version)"
  [[ "${sdk%%.*}" -ge 27 ]] || { echo "Select Xcode with the macOS 27 SDK or later." >&2; exit 1; }
  git merge-base --is-ancestor v1.5.1 HEAD
  git diff --quiet HEAD -- || { echo "Commit local changes before building." >&2; exit 1; }
  ./script/verify_packaging_permissions.sh
  python3 script/check_capture_control_state.py
  python3 script/check_keychain_access.py
  python3 script/check_test_settings_isolation.py
  python3 -m unittest discover -s script/tests -v
  stress_test 'orphanTerminalRecoversAfterElapsedMetadataGrace|terminalWithMissingPredecessorRecoversAfterElapsedMetadataGrace' '2 tests in 1 suite'
  stress_test 'restoredGeminiTranscriptionPreservesFloatingCaptionPreference' '1 test in 1 suite'
  swift test --no-parallel
  swift build -c release
  SIGNING_IDENTITY=- ./Release/build_open_source_release.sh all
fi

python3 script/verify_release_set.py "$product"
hdiutil verify "$product/$APP_NAME.dmg"
hdiutil verify "$product/$APP_NAME-$VERSION.dmg"
mkdir -p "$scratch/numbered" "$scratch/stable" "$mount"
ditto -x -k "$product/$APP_NAME-$VERSION-$BUILD_NUMBER.zip" "$scratch/numbered"
ditto -x -k "$product/$APP_NAME-$VERSION.zip" "$scratch/stable"
hdiutil attach -readonly -nobrowse -mountpoint "$mount" "$product/$APP_NAME.dmg"
mounted=1
[[ -L "$mount/Applications" && "$(readlink "$mount/Applications")" == /Applications ]]

reference="$scratch/stable/$APP_NAME.app"
cmp "$ROOT/Release/Installer/FinderLayout.bin" "$mount/.DS_Store"
cmp "$ROOT/Release/Installer/AirTranslate.tiff" "$mount/.background/AirTranslate.tiff"
for folder in "$scratch/numbered" "$scratch/stable" "$mount"; do
  app="$folder/$APP_NAME.app"
  [[ -d "$app" && ! -L "$app" ]]
  codesign --verify --deep --strict --verbose=2 "$app"
  if [[ "$app" != "$reference" ]]; then
    diff -rq "$reference" "$app"
  fi
done
if [[ "$mode" == build ]]; then
  diff -rq "$product/$APP_NAME.app" "$reference"
fi

lipo "$reference/Contents/MacOS/$APP_NAME" -verify_arch arm64
lipo "$reference/Contents/Helpers/AirTranslateUpdater" -verify_arch arm64
codesign -dvv "$reference" >"$scratch/signature" 2>&1
grep -Fq 'Signature=adhoc' "$scratch/signature"
grep -Eq 'flags=.*runtime' "$scratch/signature"
codesign -d --entitlements :- "$reference" >"$scratch/entitlements.plist" 2>/dev/null
plutil -lint "$scratch/entitlements.plist"
[[ "$(/usr/libexec/PlistBuddy -c 'Print :com.apple.security.device.audio-input' "$scratch/entitlements.plist")" == true ]]
if /usr/libexec/PlistBuddy -c 'Print :com.apple.security.get-task-allow' "$scratch/entitlements.plist" >/dev/null 2>&1; then
  echo "Release contains debugging entitlements." >&2
  exit 1
fi

# Reuse the CI credential pattern as data. Never print matched lines or source a workflow.
pattern="$(sed -n "s/^[[:space:]]*secret_pattern='\\(.*\\)'$/\\1/p" .github/workflows/release-verify.yml)"
[[ -n "$pattern" ]] || { echo "Missing release scan pattern." >&2; exit 1; }
if /usr/bin/grep -aERq -e "$pattern" -e '/(Users|home)/[^[:space:]]+' "$reference"; then
  echo "Possible credential or local build path in the app." >&2
  exit 1
else
  [[ "$?" -eq 1 ]] || { echo "Release scan failed." >&2; exit 1; }
fi
hdiutil detach "$mount"
mounted=0
echo "Verified $APP_NAME $VERSION ($BUILD_NUMBER) in $product"
