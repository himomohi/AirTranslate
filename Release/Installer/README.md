# Finder artwork

The package script copies the two prebuilt assets into the DMG. No additional
Python packages or Finder automation are needed to build a release.

To regenerate the assets in this directory on macOS, run `swift Artwork.swift`
and `python3 layout.py` with the versions listed in layout.py. To preview the
composition locally, put a 128 px copy of the app icon in icon.png and run
`swift Artwork.swift --preview`. The icons in preview.png are illustrative.
Only the background TIFF ships in the image alongside the Finder metadata.

Keep the volume name AirTranslate and the relative path .background/AirTranslate.tiff
in sync with the layout. Before publication, open a fresh copy on a Mac with
Finder in icon view. Confirm both icon labels and the complete arrow are visible,
the folder resolves to /Applications, and the background loads without the
build directory. Eject the test volume.
