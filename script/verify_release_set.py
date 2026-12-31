#!/usr/bin/env python3
"""Check the six release files, then optionally compare them to GitHub's release API."""

import argparse
import hashlib
import json
import plistlib
import re
import stat
import subprocess
import sys
import zipfile
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
REPOSITORY = "https://github.com/himomohi/AirTranslate"


@dataclass(frozen=True)
class Metadata:
    app: str
    version: str
    build: str
    identifier: str
    minimum: str

    @classmethod
    def read(cls):
        values = subprocess.check_output(
            ["bash", "-c", 'source "$1" && printf "%s\\n" "$APP_NAME" "$VERSION" "$BUILD_NUMBER" '
             '"$BUNDLE_ID" "$MIN_SYSTEM_VERSION"', "metadata", str(ROOT / "script/app_metadata.sh")],
            text=True,
        )
        return cls(*values.splitlines())

    def names(self):
        versioned = f"{self.app}-{self.version}"
        return (f"{self.app}.dmg", f"{versioned}.dmg", f"{self.app}.dmg.sha256",
                f"{versioned}.dmg.sha256", f"{versioned}.zip", f"{versioned}-{self.build}.zip")


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def sha256(stream):
    result = hashlib.sha256()
    for block in iter(lambda: stream.read(1024 * 1024), b""):
        result.update(block)
    return result.hexdigest()


def check_zip(path, meta, root):
    """Compare payloads, not ZIP timestamps. Never unpack or run downloaded binaries."""
    prefix = f"{meta.app}.app/Contents/"
    resources = {"LICENSE": root / "LICENSE", "NOTICE": root / "NOTICE",
                 "THIRD_PARTY_NOTICES.md": root / "THIRD_PARTY_NOTICES.md",
                 "AppIcon.icns": root / "Resources/AppIcon.icns"}
    for license_path in (root / "Resources/ThirdParty").glob("*-LICENSE.txt"):
        resources[f"ThirdParty/{license_path.name}"] = license_path
    binaries = (f"MacOS/{meta.app}", "Helpers/AirTranslateUpdater")
    expected = {"Info.plist", "_CodeSignature/CodeResources", *binaries}
    expected.update("Resources/" + name for name in resources)
    allowed_dirs = {parent.as_posix() + "/" for name in expected
                    for parent in Path(prefix + name).parents if parent != Path(".")}
    directories = {}
    contents = {}
    with zipfile.ZipFile(path) as archive:
        for entry in archive.infolist():
            mode = entry.external_attr >> 16
            if entry.is_dir():
                require(entry.filename in allowed_dirs and entry.filename not in directories
                        and stat.S_ISDIR(mode) and mode & stat.S_IRUSR and mode & stat.S_IXUSR
                        and entry.file_size == 0, f"{path.name}: invalid ZIP directory or permissions")
                directories[entry.filename] = mode
                continue
            relative = entry.filename[len(prefix):]
            require(entry.filename.startswith(prefix) and relative in expected and relative not in contents
                    and stat.S_ISREG(mode) and mode & stat.S_IRUSR and entry.file_size,
                    f"{path.name}: unexpected, unreadable or empty ZIP entry")
            with archive.open(entry) as stream:
                contents[relative] = (mode, sha256(stream))

        def read(name):
            require(name in contents, f"{path.name}: missing {name}")
            return archive.read(prefix + name)

        info = plistlib.loads(read("Info.plist"))
        for key, value in {
            "CFBundleIdentifier": meta.identifier, "CFBundleExecutable": meta.app,
            "CFBundleShortVersionString": meta.version, "CFBundleVersion": meta.build,
            "LSMinimumSystemVersion": meta.minimum,
        }.items():
            require(info.get(key) == value, f"{path.name}: incorrect {key}")

        for binary in binaries:
            require(binary in contents and contents[binary][0] & stat.S_IXUSR,
                    f"{path.name}: missing or non-executable {binary}")
        seals = plistlib.loads(read("_CodeSignature/CodeResources"))["files2"]
        for filename, source in resources.items():
            name = "Resources/" + filename
            original = source.read_bytes()
            require(original and read(name) == original, f"{path.name}: different {filename}")
            require(seals.get(name, {}).get("hash2") == hashlib.sha256(original).digest(),
                    f"{path.name}: incorrect resource seal for {filename}")
        return contents, directories


def check_files(directory, meta, root=ROOT):
    require(re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", meta.version) and
            re.fullmatch(r"[0-9]+", meta.build), "invalid version or build")
    require(meta.app and Path(meta.app).name == meta.app, "invalid app name")
    manifest = {}
    for name in meta.names():
        path = directory / name
        require(path.is_file() and not path.is_symlink() and path.stat().st_size > 0,
                f"missing or invalid release file: {name}")
        with path.open("rb") as stream:
            manifest[name] = {"size": path.stat().st_size, "digest": "sha256:" + sha256(stream)}
    stable, versioned, _, _, archive, numbered = meta.names()
    for name in (stable, versioned):
        expected = manifest[name]["digest"][7:] + "  " + name + "\n"
        require((directory / (name + ".sha256")).read_bytes() == expected.encode(),
                f"incorrect checksum or filename for {name}")
    require(manifest[stable] == manifest[versioned], "disk images differ")
    require(manifest[stable]["size"] <= 1_073_741_824, "DMG exceeds the in-app updater limit")
    require(check_zip(directory / archive, meta, root) == check_zip(directory / numbered, meta, root),
            "ZIP payloads differ")
    return manifest


def check_github(release, meta, manifest, draft=False):
    """Mirror the stable asset requirements in AppUpdateService.availableRelease."""
    tag = "v" + meta.version
    require(release["tag_name"] == tag and release["draft"] is draft and
            release["prerelease"] is False, "unexpected GitHub release tag or publication state")
    assets = release["assets"]
    require(len(assets) == len(manifest) and {a["name"] for a in assets} == set(manifest),
            "GitHub release asset list differs")
    for asset in assets:
        name = asset["name"]
        require(asset["state"] == "uploaded" and
                all(asset.get(k) == v for k, v in manifest[name].items()),
                f"incomplete upload or digest mismatch: {name}")
        if not draft:
            require(asset["browser_download_url"] == f"{REPOSITORY}/releases/download/{tag}/{name}",
                    f"unexpected download URL: {name}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path, nargs="?", default=ROOT / "Release/product")
    parser.add_argument("--github-json", type=Path, help="GitHub REST release response, including asset digests")
    parser.add_argument("--draft", action="store_true", help="expect a draft upload before publication")
    args = parser.parse_args()
    if args.draft and not args.github_json:
        parser.error("--draft requires --github-json")
    meta = Metadata.read()
    manifest = check_files(args.directory, meta)
    if args.github_json:
        check_github(json.loads(args.github_json.read_text(encoding="utf-8")), meta, manifest, args.draft)
    print(json.dumps(manifest, indent=2, sort_keys=True))


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, KeyError, TypeError, plistlib.InvalidFileException, zipfile.BadZipFile) as exc:
        sys.exit(f"Release verification failed: {exc}")
