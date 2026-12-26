#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT_DIR="$ROOT_DIR/script"
# shellcheck source=app_metadata.sh
source "$SCRIPT_DIR/app_metadata.sh"

INSTALL_PATH="${INSTALL_PATH:-/Applications/$APP_NAME.app}"
SIGN_IDENTITY="$(bash "$SCRIPT_DIR/signing_identity.sh" --local)"

cd "$ROOT_DIR"

echo "Using local signing identity: $SIGN_IDENTITY"

# Build the statically linked release bundle (includes LICENSE/NOTICE, Hardened Runtime, AirTranslateUpdater).
SIGNING_IDENTITY="$SIGN_IDENTITY" bash "$ROOT_DIR/Release/build_open_source_release.sh" all
SOURCE_APP="$ROOT_DIR/Release/product/$APP_NAME.app"

if [[ ! -d "$SOURCE_APP" ]]; then
  echo "Expected built app at $SOURCE_APP" >&2
  exit 1
fi

/usr/bin/codesign --verify --deep --strict "$SOURCE_APP"

if /usr/bin/pgrep -x "$APP_NAME" >/dev/null 2>&1; then
  echo "Quitting running $APP_NAME before replacing $INSTALL_PATH..."
  /usr/bin/osascript -e "tell application \"$APP_NAME\" to quit" >/dev/null 2>&1 || true
  for _ in {1..30}; do
    if ! /usr/bin/pgrep -x "$APP_NAME" >/dev/null 2>&1; then
      break
    fi
    sleep 0.2
  done
  if /usr/bin/pgrep -x "$APP_NAME" >/dev/null 2>&1; then
    echo "$APP_NAME is still running; quit it manually and rerun $0." >&2
    exit 1
  fi
fi

BACKUP_APP="${INSTALL_PATH}.previous.$$"
HAD_EXISTING=0
if [[ -d "$INSTALL_PATH" ]]; then
  HAD_EXISTING=1
  /bin/mv "$INSTALL_PATH" "$BACKUP_APP"
fi

if ! /usr/bin/ditto "$SOURCE_APP" "$INSTALL_PATH"; then
  if [[ "$HAD_EXISTING" -eq 1 && -d "$BACKUP_APP" ]]; then
    /bin/mv "$BACKUP_APP" "$INSTALL_PATH"
  fi
  echo "Failed to install $APP_NAME to $INSTALL_PATH" >&2
  exit 1
fi

if [[ "$HAD_EXISTING" -eq 1 && -d "$BACKUP_APP" ]]; then
  /bin/rm -rf "$BACKUP_APP"
fi

/usr/bin/codesign --verify --deep --strict "$INSTALL_PATH"
INSTALLED_VER="$(/usr/bin/defaults read "$INSTALL_PATH/Contents/Info.plist" CFBundleShortVersionString)"
INSTALLED_BUILD="$(/usr/bin/defaults read "$INSTALL_PATH/Contents/Info.plist" CFBundleVersion)"
DR_OUTPUT="$(/usr/bin/codesign -dr - "$INSTALL_PATH" 2>&1)"

echo "Installed: $INSTALL_PATH ($INSTALLED_VER / build $INSTALLED_BUILD)"
echo "$DR_OUTPUT"
if printf '%s\n' "$DR_OUTPUT" | /usr/bin/grep -q 'certificate leaf\[subject\.CN\]'; then
  echo "STATUS: Certificate-signed (stable Designated Requirement) — macOS TCC permissions persist across updates."
else
  echo "STATUS: Ad-hoc signed (cdhash-only) — macOS TCC permissions may reset after updates."
fi
