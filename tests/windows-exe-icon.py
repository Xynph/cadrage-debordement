"""Le constructeur Windows redonne à l'icône de l'EXE le nom que Godot cherche (GODOT_ICON)."""
import importlib.util
from pathlib import Path
import struct
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("native_build", ROOT / "scripts/build-godot-prototype.py")
build = importlib.util.module_from_spec(spec)
spec.loader.exec_module(build)

PE, OPTIONAL, SECTION, RSRC, ROOM = 0x80, 0x98, 0x98 + 240, 0x400, 0x200
TAIL = b"pck embarque"


def sample(name="", room=ROOM):
    """EXE minimal : une section .rsrc avec un groupe d'icônes nommé, suivie d'autres octets."""
    head = bytearray(RSRC)
    head[:2] = b"MZ"
    struct.pack_into("<I", head, 0x3C, PE)
    head[PE:PE + 4] = b"PE\0\0"
    struct.pack_into("<H", head, PE + 6, 1)
    struct.pack_into("<H", head, PE + 20, 240)
    struct.pack_into("<H", head, OPTIONAL, 0x20B)
    struct.pack_into("<I", head, OPTIONAL + 32, 0x1000)
    data = bytearray()
    data += struct.pack("<IIHHHH", 0, 0, 0, 0, 0, 1) + struct.pack("<II", 14, 0x80000000 | 24)
    data += struct.pack("<IIHHHH", 0, 0, 0, 0, 1, 0) + struct.pack("<II", 0x80000000 | 48, 0)
    data += struct.pack("<H", len(name)) + name.encode("utf-16le")
    used = len(data)
    head[SECTION:SECTION + 8] = b".rsrc\0\0\0"
    struct.pack_into("<IIII", head, SECTION + 8, used, 0x1000, room, RSRC)
    struct.pack_into("<II", head, OPTIONAL + 112 + 16, 0x1000, used)
    return bytes(head) + bytes(data).ljust(room, b"\0") + TAIL


def icon_name(content):
    data = content[RSRC:]
    at = struct.unpack_from("<I", data, 40)[0] & 0x7FFFFFFF
    length = struct.unpack_from("<H", data, at)[0]
    return data[at + 2:at + 2 + 2 * length].decode("utf-16le")


class WindowIcon(unittest.TestCase):
    def patched(self, content):
        with tempfile.TemporaryDirectory(prefix="cd-exe-icon-") as folder:
            path = Path(folder) / "jeu.exe"
            path.write_bytes(content)
            build.name_window_icon(path)
            return path.read_bytes()

    def test_empty_name_becomes_the_name_the_engine_loads(self):
        before = sample()
        after = self.patched(before)
        self.assertEqual(icon_name(before), "")
        self.assertEqual(icon_name(after), "GODOT_ICON")
        self.assertEqual(len(after), len(before))
        self.assertTrue(after.endswith(TAIL))
        used = struct.unpack_from("<I", after, SECTION + 8)[0]
        self.assertEqual(used, struct.unpack_from("<I", after, OPTIONAL + 112 + 20)[0])
        self.assertLessEqual(used, ROOM)

    def test_already_correct_executable_is_left_alone(self):
        for content in (sample("GODOT_ICON"), self.patched(sample())):
            self.assertEqual(self.patched(content), content)

    def test_no_room_stops_the_build(self):
        with self.assertRaises(AssertionError):
            self.patched(sample(room=52))


if __name__ == "__main__":
    unittest.main()
