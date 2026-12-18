#!/usr/bin/env bash
set -euo pipefail

MODE="${1:-run}"
BUILD_CONFIGURATION="${BUILD_CONFIGURATION:-debug}"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT_DIR="$ROOT_DIR/script"
# shellcheck source=app_metadata.sh
source "$SCRIPT_DIR/app_metadata.sh"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
APP_CONTENTS="$APP_BUNDLE/Contents"
APP_MACOS="$APP_CONTENTS/MacOS"
APP_RESOURCES="$APP_CONTENTS/Resources"
APP_BINARY="$APP_MACOS/$APP_NAME"
INFO_PLIST="$APP_CONTENTS/Info.plist"
ENTITLEMENTS_PATH="$ROOT_DIR/Resources/AirTranslate.entitlements"
DEBUG_ENTITLEMENTS_PATH="$ROOT_DIR/Resources/AirTranslate.debug.entitlements"
CODE_SIGN_IDENTITY="${CODE_SIGN_IDENTITY:-}"

case "$MODE" in
  --debug|debug)
    ENTITLEMENTS_PATH="$DEBUG_ENTITLEMENTS_PATH"
    ;;
esac

cd "$ROOT_DIR"

app_pids() {
  # macOS pgrep은 이름이 긴 node 명령의 마지막 경로까지 오인할 수 있다.
  /bin/ps -axo pid=,ucomm= | /usr/bin/awk -v app="$APP_NAME" '$2 == app { print $1 }'
}

if [[ -n "$(app_pids)" ]]; then
  echo "$APP_NAME is already running; quit it before rebuilding or verifying the app bundle." >&2
  exit 1
fi

SWIFT_BUILD_ARGUMENTS=(-c "$BUILD_CONFIGURATION")
SWIFT_SCRATCH_PATH="${SWIFT_BUILD_PATH:-$ROOT_DIR/.build}"
SWIFT_BUILD_ARGUMENTS+=(--scratch-path "$SWIFT_SCRATCH_PATH")
swift build "${SWIFT_BUILD_ARGUMENTS[@]}"
BUILD_BINARY="$(swift build "${SWIFT_BUILD_ARGUMENTS[@]}" --show-bin-path)/$APP_NAME"

rm -rf "$APP_BUNDLE"
mkdir -p "$APP_MACOS"
mkdir -p "$APP_RESOURCES"
cp "$BUILD_BINARY" "$APP_BINARY"
chmod +x "$APP_BINARY"
cp "$ROOT_DIR/Resources/AppIcon.icns" "$APP_RESOURCES/AppIcon.icns"
bash "$SCRIPT_DIR/embed_local_translation.sh" "$APP_BUNDLE" "$BUILD_BINARY"
bash "$SCRIPT_DIR/embed_local_speech.sh" "$APP_BUNDLE" "$BUILD_BINARY" "$SWIFT_SCRATCH_PATH"

"$SCRIPT_DIR/write_info_plist.sh" "$INFO_PLIST" local

select_code_sign_identity() {
  if [[ -n "$CODE_SIGN_IDENTITY" ]]; then
    printf '%s\n' "$CODE_SIGN_IDENTITY"
    return
  fi

  /usr/bin/security find-identity -v -p codesigning 2>/dev/null |
    /usr/bin/awk -F'"' '/"Apple Development:|Developer ID Application:|Mac Developer:/{ print $2; exit }'
}

SIGN_IDENTITY="$(select_code_sign_identity)"
bash "$SCRIPT_DIR/embed_update_helper.sh" "$APP_BUNDLE" "$BUILD_BINARY" "${SIGN_IDENTITY:--}"
/usr/bin/codesign --force --options runtime --timestamp=none --sign "${SIGN_IDENTITY:--}" "$APP_CONTENTS/Frameworks/llama.framework"
if [[ -n "$SIGN_IDENTITY" ]]; then
  /usr/bin/codesign --force --options runtime --entitlements "$ENTITLEMENTS_PATH" --timestamp=none --sign "$SIGN_IDENTITY" "$APP_BUNDLE"
else
  # Ad-hoc signatures have no Team ID, so hardened runtime library validation would
  # reject the separately signed embedded llama.framework at launch.
  /usr/bin/codesign --force --entitlements "$ENTITLEMENTS_PATH" --sign - "$APP_BUNDLE"
  echo "warning: no persistent code signing identity found; macOS privacy grants may reset after rebuilds" >&2
fi

open_app() {
  # 앱 번들로 실행해 설치본과 개발본의 프로세스·권한 식별을 일치시킨다.
  /usr/bin/open --stdout "$DIST_DIR/$APP_NAME.log" --stderr "$DIST_DIR/$APP_NAME.log" \
    --env "AIRTRANSLATE_LATENCY_TRACE=${AIRTRANSLATE_LATENCY_TRACE:-0}" \
    --env "AIRTRANSLATE_PRODUCT_HUNT_SCREENSHOTS=${AIRTRANSLATE_PRODUCT_HUNT_SCREENSHOTS:-0}" \
    "$APP_BUNDLE"
}

verify_running_app() {
  local pid
  local command
  pid="$(app_pids | /usr/bin/tail -n 1)"
  [[ -n "$pid" ]] || {
    echo "$APP_NAME did not start" >&2
    return 1
  }
  command="$(/bin/ps -p "$pid" -o command=)"
  [[ "$command" == "$APP_BINARY" ]] || {
    echo "Expected $APP_BINARY, but PID $pid is running $command" >&2
    return 1
  }
}

case "$MODE" in
  --reset-permissions|reset-permissions)
    /usr/bin/defaults delete "$BUNDLE_ID" "AirTranslate.screenRecordingAccessRequestAttempted" >/dev/null 2>&1 || true
    /usr/bin/tccutil reset ScreenCapture "$BUNDLE_ID" || true
    /usr/bin/tccutil reset AudioCapture "$BUNDLE_ID" || true
    /usr/bin/tccutil reset Microphone "$BUNDLE_ID" || true
    /usr/bin/tccutil reset SpeechRecognition "$BUNDLE_ID" || true
    echo "Reset AirTranslate privacy grants. Relaunch and approve Screen Recording, System Audio Recording, Microphone (when selected), and Speech Recognition once."
    ;;
  run)
    open_app
    ;;
  --debug|debug)
    lldb -- "$APP_BINARY"
    ;;
  --logs|logs)
    open_app
    /usr/bin/log stream --info --style compact --predicate "process == \"$APP_NAME\""
    ;;
  --telemetry|telemetry)
    open_app
    /usr/bin/log stream --info --style compact --predicate "subsystem == \"$BUNDLE_ID\""
    ;;
  --verify|verify)
    open_app
    sleep 1
    verify_running_app
    ;;
  *)
    echo "usage: $0 [run|--debug|--logs|--telemetry|--verify|--reset-permissions]" >&2
    exit 2
    ;;
esac
