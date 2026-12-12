#!/usr/bin/env bash
set -euo pipefail

helper_dir="$1/Contents/Helpers"
helper="$helper_dir/AirTranslateUpdater"
mkdir -p "$helper_dir"
install -m 755 "$(dirname "$2")/AirTranslateUpdater" "$helper"
/usr/bin/strip -S "$helper"
# 업데이트 도구에는 본체의 오디오 입력이나 디버깅 권한을 부여하지 않는다.
/usr/bin/codesign --force --options runtime --timestamp=none --sign "$3" "$helper"
/usr/bin/codesign --verify --strict "$helper"
/usr/bin/codesign -d --entitlements - --xml "$helper" 2>/dev/null | /usr/bin/awk 'NF { exit 1 }'
/usr/bin/otool -L "$helper" | /usr/bin/awk 'NR > 1 && $1 !~ /^\/(System\/Library|usr\/lib)\// { exit 1 }'
if /usr/bin/grep -aEq '/(Users|home)/[^[:space:]]+' "$helper"; then
  echo "Updater contains a local build path." >&2
  exit 1
else
  [[ "$?" -eq 1 ]] || exit 1
fi
