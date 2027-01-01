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
