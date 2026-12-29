import plistlib
import struct
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / "Release/Installer"


class InstallerLayoutTests(unittest.TestCase):
    def setUp(self):
        self.data = (ART / "FinderLayout.bin").read_bytes()

    def record(self, name, code):
        # DS_Store blob keys use a UTF-16BE file name followed by a four-byte code.
        key = struct.pack(">I", len(name)) + name.encode("utf-16-be") + code + b"blob"
        self.assertEqual(self.data.count(key), 1)
        start = self.data.index(key) + len(key)
        length, = struct.unpack_from(">I", self.data, start)
        return self.data[start+4:start+4+length]

    def test_drag_targets(self):
        for name, x in (("AirTranslate.app", 154), ("Applications", 566)):
            self.assertEqual(struct.unpack_from(">II", self.record(name, b"Iloc")), (x, 190))
        window = plistlib.loads(self.record(".", b"bwsp"))
        self.assertEqual(window["WindowBounds"], "{{180, 160}, {720, 400}}")
        self.assertFalse(window["ShowToolbar"])
        view = plistlib.loads(self.record(".", b"icvp"))
        self.assertEqual(view["arrangeBy"], "none")
        self.assertEqual(view["iconSize"], 112)
        self.assertEqual(view["backgroundType"], 2)
        self.assertIn(b"/.background/AirTranslate.tiff", view["backgroundImageAlias"])
        self.assertNotIn(b"/Users/", self.data)

    def test_standard_and_retina_images(self):
        data = (ART / "AirTranslate.tiff").read_bytes()
        order = ">" if data[:2] == b"MM" else "<"
        offset, = struct.unpack_from(order + "I", data, 4)
        sizes = []
        for _ in range(2):
            count, = struct.unpack_from(order + "H", data, offset)
            offset += 2
            tags = {}
            for _ in range(count):
                tag, kind = struct.unpack_from(order + "HH", data, offset)
                if tag in (256, 257):
                    tags[tag], = struct.unpack_from(order + ("H" if kind == 3 else "I"), data, offset+8)
                offset += 12
            sizes.append((tags[256], tags[257]))
            offset, = struct.unpack_from(order + "I", data, offset)
        self.assertEqual(sizes, [(720, 400), (1440, 800)])
