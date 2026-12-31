import hashlib
import plistlib
import tempfile
import unittest
from pathlib import Path
from zipfile import ZipFile, ZipInfo

from script.verify_release_set import Metadata, REPOSITORY, check_files, check_github


class ReleaseSetTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.meta = Metadata("AirTranslate", "3.2.1", "321", "dev.appcaster.AirTranslate", "26.0")
        self.out = self.root / "artifacts"
        self.out.mkdir()
        self.assets = [self.out / name for name in self.meta.names()]
        for image in self.assets[:2]:
            self.write_image(image, b"disk image")
        self.resources = {}
        for name in ("LICENSE", "NOTICE", "THIRD_PARTY_NOTICES.md", "Resources/AppIcon.icns", "Resources/ThirdParty/Hy-MT3-LICENSE.txt"):
            file = self.root / name
            file.parent.mkdir(parents=True, exist_ok=True)
            file.write_bytes(name.encode())
            self.resources["Resources/" + name.removeprefix("Resources/")] = file.read_bytes()
        for file in self.assets[4:]:
            self.write_zip(file)

    def write_image(self, path, payload):
        path.write_bytes(payload)
        path.with_suffix(".dmg.sha256").write_text(hashlib.sha256(payload).hexdigest() + "  " + path.name + "\n")

    def write_zip(self, path, build="321", payload=b"app", omit=None, bad_seal=False, executable=True):
        seals = {key: {"hash2": hashlib.sha256(data).digest()} for key, data in self.resources.items()}
        if bad_seal:
            seals["Resources/NOTICE"]["hash2"] = b"incorrect"
        info = {"CFBundleExecutable": self.meta.app, "CFBundleIdentifier": self.meta.identifier,
                "CFBundleShortVersionString": self.meta.version,
                "CFBundleVersion": build, "LSMinimumSystemVersion": self.meta.minimum}
        files = {**self.resources, "MacOS/AirTranslate": payload, "Helpers/AirTranslateUpdater": b"helper",
                 "_CodeSignature/CodeResources": plistlib.dumps({"files2": seals}), "Info.plist": plistlib.dumps(info)}
        with ZipFile(path, "w") as z:
            for key, data in files.items():
                if key == omit:
                    continue
                entry = ZipInfo(f"AirTranslate.app/Contents/{key}")
                mode = 0o100755 if executable and key.startswith(("MacOS/", "Helpers/")) else 0o100644
                entry.external_attr = mode << 16
                z.writestr(entry, data)

    def verify(self):
        return check_files(self.out, self.meta, self.root)

    def release(self):
        assets = [{"name": name, "state": "uploaded", "size": info["size"], "digest": info["digest"],
                   "browser_download_url": f"{REPOSITORY}/releases/download/v3.2.1/{name}"}
                  for name, info in self.verify().items()]
        return {"draft": False, "prerelease": False, "tag_name": "v3.2.1", "assets": assets}

    def test_matching_upload_and_stable_release(self):
        release = self.release()
        manifest = self.verify()
        self.assertEqual(len(manifest), 6)
        check_github(release, self.meta, manifest)
        release["draft"] = True
        check_github(release, self.meta, manifest, draft=True)
        with self.assertRaisesRegex(ValueError, "publication state"):
            check_github(release, self.meta, manifest)

    def test_same_digest_for_wrong_filename(self):
        self.assets[3].write_bytes(self.assets[2].read_bytes())
        with self.assertRaisesRegex(ValueError, "checksum or filename"):
            self.verify()

    def test_individually_valid_but_different_dmgs(self):
        self.write_image(self.assets[1], b"another build")
        with self.assertRaisesRegex(ValueError, "disk images differ"):
            self.verify()

    def test_reject_old_build_or_other_app_payload(self):
        self.write_zip(self.assets[5], build="320")
        with self.assertRaisesRegex(ValueError, "CFBundleVersion"):
            self.verify()
        self.write_zip(self.assets[5], payload=b"another build")
        with self.assertRaisesRegex(ValueError, "ZIP payloads differ"):
            self.verify()

    def test_reject_missing_licenses_and_invalid_resource_seal(self):
        self.write_zip(self.assets[4], omit="Resources/ThirdParty/Hy-MT3-LICENSE.txt")
        with self.assertRaisesRegex(ValueError, "Hy-MT3-LICENSE"):
            self.verify()
        self.write_zip(self.assets[4], bad_seal=True)
        with self.assertRaisesRegex(ValueError, "resource seal"):
            self.verify()

    def test_reject_missing_updater_or_unusable_permissions(self):
        self.write_zip(self.assets[4], omit="Helpers/AirTranslateUpdater")
        with self.assertRaisesRegex(ValueError, "missing or non-executable"):
            self.verify()
        self.write_zip(self.assets[4], executable=False)
        with self.assertRaisesRegex(ValueError, "non-executable"):
            self.verify()

    def test_reject_unlisted_files_in_both_archives(self):
        for archive in self.assets[4:]:
            with ZipFile(archive, "a") as z:
                z.writestr("AirTranslate.app/Contents/Resources/extra.txt", b"unexpected")
        with self.assertRaisesRegex(ValueError, "unexpected"):
            self.verify()

    def add_directory(self, path, mode, name="AirTranslate.app/Contents/MacOS/"):
        entry = ZipInfo(name)
        entry.external_attr = mode << 16
        with ZipFile(path, "a") as z:
            z.writestr(entry, b"")

    def test_identical_usable_directory_modes(self):
        for archive in self.assets[4:]:
            self.add_directory(archive, 0o040755)
        self.verify()

    def test_reject_different_directory_permissions(self):
        self.add_directory(self.assets[4], 0o040755)
        self.add_directory(self.assets[5], 0o040700)
        with self.assertRaisesRegex(ValueError, "ZIP payloads differ"):
            self.verify()

    def test_reject_unusable_or_unexpected_directories(self):
        for path, mode in [("AirTranslate.app/Contents/MacOS/", 0o040000),
                           ("AirTranslate.app/Contents/Helpers/", 0o100755),
                           ("AirTranslate.app/Contents/../outside/", 0o040755)]:
            with self.subTest(path=path):
                self.write_zip(self.assets[5])
                self.add_directory(self.assets[5], mode, path)
                with self.assertRaisesRegex(ValueError, "invalid ZIP directory"):
                    self.verify()

    def test_reject_incompatible_update_assets(self):
        for field, value in [("digest", "sha256:" + "0" * 64), ("state", "new"),
                             ("size", 1), ("browser_download_url", "https://example.org/file.dmg")]:
            with self.subTest(field=field):
                release = self.release()
                release["assets"][1][field] = value
                with self.assertRaises(ValueError):
                    check_github(release, self.meta, self.verify())

    def test_reject_duplicate_assets_even_if_all_expected_names_exist(self):
        release = self.release()
        release["assets"].append(release["assets"][0])
        with self.assertRaisesRegex(ValueError, "asset list"):
            check_github(release, self.meta, self.verify())


if __name__ == "__main__":
    unittest.main()
