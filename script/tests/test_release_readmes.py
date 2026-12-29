import subprocess
import tempfile
import unittest
from pathlib import Path

from script.check_release_readmes import LOCALES, ROOT, check


class ReadmeTests(unittest.TestCase):
    def test_current_release(self):
        version = subprocess.check_output(
            ["bash", "-c", 'source script/app_metadata.sh && printf "%s" "$VERSION"'],
            cwd=ROOT, text=True)
        check(ROOT, version)

    def test_stale_localizations(self):
        version = subprocess.check_output(
            ["bash", "-c", 'source script/app_metadata.sh && printf "%s" "$VERSION"'],
            cwd=ROOT, text=True)
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            for path in ("Release", "docs", "THIRD_PARTY_NOTICES.md"):
                (root / path).symlink_to(ROOT / path)
            for name in LOCALES.values():
                (root / name).write_bytes((ROOT / name).read_bytes())
            check(root, version)
            for name in LOCALES.values():
                file = root / name
                original = file.read_text(encoding="utf-8")
                for token in (f"**v{version}**", f"/download/v{version}/",
                              f"/tag/v{version}", "AirTranslate.dmg.sha256)",
                              "\n> ", "](docs/hymt-local-translation.md)"):
                    with self.subTest(name=name, token=token):
                        file.write_text(original.replace(token, "stale"), encoding="utf-8")
                        with self.assertRaisesRegex(ValueError, name):
                            check(root, version)
                file.write_text(original, encoding="utf-8")
