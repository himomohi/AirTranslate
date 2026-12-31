#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RESOURCES="${1:?Pass the app bundle Resources directory.}"

# Keep local and release bundles in sync. Only ship reviewed license files.
mkdir -p "$RESOURCES/ThirdParty"
install -m 644 "$ROOT_DIR/LICENSE" "$ROOT_DIR/NOTICE" "$ROOT_DIR/THIRD_PARTY_NOTICES.md" "$RESOURCES/"
install -m 644 \
  "$ROOT_DIR/Resources/ThirdParty/llama.cpp-LICENSE.txt" \
  "$ROOT_DIR/Resources/ThirdParty/Hy-MT2-LICENSE.txt" \
  "$ROOT_DIR/Resources/ThirdParty/Hy-MT3-LICENSE.txt" \
  "$RESOURCES/ThirdParty/"
