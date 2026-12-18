#!/usr/bin/env bash
set -euo pipefail

APP_BUNDLE="$1"
BUILD_DIRECTORY="$(dirname "$2")"
CHECKOUTS="$3/checkouts"

MLX_BUNDLE="$BUILD_DIRECTORY/mlx-swift_Cmlx.bundle"
[[ -s "$MLX_BUNDLE/Contents/Resources/default.metallib" ]] || {
  echo "Missing MLX shader library in $MLX_BUNDLE" >&2
  exit 1
}
/usr/bin/ditto "$MLX_BUNDLE" "$APP_BUNDLE/Contents/Resources/mlx-swift_Cmlx.bundle"

THIRD_PARTY="$APP_BUNDLE/Contents/Resources/ThirdParty"
mkdir -p "$THIRD_PARTY"
for checkout in "$CHECKOUTS"/*; do
  for license in "$checkout"/LICENSE* "$checkout"/NOTICE*; do
    [[ -f "$license" ]] || continue
    install -m 644 "$license" "$THIRD_PARTY/$(basename "$checkout")-$(basename "$license")"
  done
done

CMLX="$CHECKOUTS/mlx-swift/Source/Cmlx"
for license in "$CMLX"/fmt/LICENSE "$CMLX"/metal-cpp/LICENSE.txt "$CMLX"/mlx/LICENSE "$CMLX"/mlx-c/LICENSE; do
  install -m 644 "$license" "$THIRD_PARTY/$(basename "$(dirname "$license")")-$(basename "$license")"
done
