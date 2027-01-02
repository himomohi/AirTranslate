import shutil
import subprocess
import sys
import tempfile
import unittest
from datetime import datetime, timezone
from pathlib import Path

from script.update_copyright import refresh


class CopyrightTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.path = Path(tmp.name) / "NOTICE"
        self.start = b"AirTranslate\nCopyright 2026 himomohi\n"
        self.tail = b"\nCopyright 2026 himomohi\nCopyright (c) 2023-2026 The ggml authors\r\n"
        self.path.write_bytes(self.start + self.tail)

    def at(self, year, check=False):
        return refresh(self.path, datetime(year, 1, 1, tzinfo=timezone.utc), check)

    def test_rollover(self):
        self.assertFalse(self.at(2026))
        for year in (2027, 2028):
            before = self.path.read_bytes()
            self.assertTrue(self.at(year, check=True))
            self.assertEqual(self.path.read_bytes(), before)
            self.assertTrue(self.at(year))
            self.assertFalse(self.at(year))
            expected = self.start.replace(b"2026", f"2026-{year}".encode())
            self.assertEqual(self.path.read_bytes(), expected + self.tail)

    def test_rejects_invalid_dates_and_owners(self):
        for header in (b"2025", b"2026-2025", b"2026-2029", b"2026-XXXX", b"2026-2026"):
            data = self.start.replace(b"2026", header)
            self.path.write_bytes(data)
            with self.assertRaises(ValueError):
                self.at(2028)
            self.assertEqual(self.path.read_bytes(), data)
        self.path.write_bytes(self.start.replace(b"himomohi", b"another"))
        with self.assertRaises(ValueError):
            self.at(2027)
        self.path.write_bytes(self.start)
        with self.assertRaises(ValueError):
            self.at(2025)

    def test_packaging_preflight(self):
        root = Path(__file__).resolve().parents[2]
        work = self.path.parent
        scripts = work / "script"
        scripts.mkdir()
        release = work / "Release"
        release.mkdir()
        for name in ("Release/build_open_source_release.sh", "script/app_metadata.sh",
                     "script/release_harness.sh", "script/update_copyright.py"):
            shutil.copyfile(root / name, work / name)

        # Stop at the next step. Never sign, compile or mount anything.
        (scripts / "signing_identity.sh").write_text("exit 73\n")
        (scripts / "check_release_readmes.py").write_text("raise SystemExit(74)\n")
        (work / "uname").write_text('#!/bin/sh\ncase "$1" in -s) echo Darwin;; -m) echo arm64;; esac\n')
        (work / "uname").chmod(0o755)
        (work / "sitecustomize.py").write_text("""
import datetime
class Clock(datetime.datetime):
    @classmethod
    def now(cls, tz=None):
        return cls(2028, 1, 1, tzinfo=tz)
datetime.datetime = Clock
""")
        env = {"PATH": f"{work}:{Path(sys.executable).parent}:/usr/bin:/bin",
               "PYTHONPATH": str(work), "PYTHONDONTWRITEBYTECODE": "1", "TMPDIR": str(work)}
        marker = release / "build" / "existing"
        marker.parent.mkdir()
        marker.write_text("keep")
        for year in (2027, 2028):
            self.at(year)
            original = self.path.read_bytes()
            for entry, mode, expected in [
                *[("Release/build_open_source_release.sh", mode, 73 if year == 2028 else 1)
                  for mode in ("zip", "dmg", "all")],
                ("script/release_harness.sh", "build", 74 if year == 2028 else 1),
                ("script/release_harness.sh", "verify", 74),
            ]:
                with self.subTest(year=year, entry=entry, mode=mode):
                    result = subprocess.run(["/bin/bash", work / entry, mode], cwd=release,
                                            env=env, capture_output=True)
                    self.assertEqual(result.returncode, expected, result.stderr)
                    if expected == 1:
                        self.assertIn(b"Run python3 script/update_copyright.py", result.stderr)
                    self.assertEqual(marker.read_text(), "keep")
                    self.assertFalse((release / "product").exists())
                    self.assertEqual(self.path.read_bytes(), original)
