#!/bin/bash
# Package an already signed bundle. Finder draws both draggable items itself.
set -euo pipefail
[[ $# == 2 && -d "$1" && "$2" == *.dmg ]] || exit 2
assets="$(cd "$(dirname "$0")/../Release/Installer" && pwd)"
stage="$(mktemp -d "${TMPDIR:-/tmp}/airtranslate-dmg.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
/usr/bin/ditto "$1" "$stage/AirTranslate.app"
ln -s /Applications "$stage/Applications"
mkdir "$stage/.background"
cp "$assets/AirTranslate.tiff" "$stage/.background/AirTranslate.tiff"
cp "$assets/FinderLayout.bin" "$stage/.DS_Store"
chmod 755 "$stage" "$stage/.background"
chmod 644 "$stage/.DS_Store" "$stage/.background/AirTranslate.tiff"
# Keep the volume name in sync with the volume-relative Finder alias.
/usr/bin/hdiutil create -volname AirTranslate -fs HFS+ -srcfolder "$stage" -ov -format UDZO "$2"
