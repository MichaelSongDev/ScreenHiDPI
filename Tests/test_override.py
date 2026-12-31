import contextlib
import io
import plistlib
import struct
import unittest
from unittest.mock import patch, Mock
from tools import override as tool

MODEL = (0xaaaa, 0xbbbb)
SIZES = [(1920, 1080), (1600, 900)]


class Plists(unittest.TestCase):
    def test_encoding(self):
        result = plistlib.loads(tool.make_plist(None, MODEL, SIZES))
        self.assertEqual(result["DisplayVendorID"], MODEL[0])
        self.assertEqual(result["DisplayProductID"], MODEL[1])
        a, b, c, d = result["scale-resolutions"]
        self.assertEqual(struct.unpack(">4I", a), (3840, 2160, 9, 0x200000))
        self.assertEqual(b, a[:8])
        self.assertEqual(d, c[:8])
        self.assertEqual(struct.unpack(">2I", d), (3200, 1800))

    def test_preserves_existing_and_is_idempotent(self):
        old = plistlib.dumps({"OtherKey": 7, "scale-resolutions": [b"old"]}, fmt=plistlib.FMT_BINARY)
        new = tool.make_plist(old, MODEL, SIZES * 2)
        self.assertTrue(new.startswith(b"bplist"))
        self.assertEqual(plistlib.loads(new)["OtherKey"], 7)
        self.assertEqual(len(plistlib.loads(new)["scale-resolutions"]), 5)
        self.assertEqual(tool.make_plist(new, MODEL, SIZES), new)

    def test_bad_input(self):
        for s in ("320x0", "0x0", "abc", "9999x9999", "../800x600"):
            with self.assertRaises(ValueError):
                tool.dimensions(s)
        for s in ("0:1", "12:../a", "test:abc"):
            with self.assertRaises(ValueError):
                tool.model_id(s)
        for data in ({"DisplayProductID": 2}, {"scale-resolutions": [1]}, []):
            with self.assertRaises(ValueError):
                tool.make_plist(plistlib.dumps(data), MODEL, SIZES)

    def test_refuse_builtin_and_mirror(self):
        cg = Mock()

        def enumerate_displays(limit, ids, count):
            ids[0] = 7
            count._obj.value = 1
            return 0

        cg.CGGetOnlineDisplayList.side_effect = enumerate_displays
        with patch.object(tool.ct, "CDLL", return_value=cg):
            for builtin, mirror in ((1, 0), (0, 1)):
                cg.CGDisplayIsBuiltin.return_value = builtin
                cg.CGDisplayIsInMirrorSet.return_value = mirror
                with self.assertRaises(ValueError):
                    tool.connected_model(7)


class Transaction(unittest.TestCase):
    # All I/O is in memory. These tests must never invoke sudo.
    def setUp(self):
        self.fs = {}
        self.dest, self.backup = tool.paths(MODEL)
        for item in [
            patch.object(tool, "read", side_effect=lambda p, **kw: self.fs.get(p)),
            patch.object(tool, "write", side_effect=self.write),
            patch.object(tool, "remove", side_effect=self.remove),
            patch("builtins.input", return_value="aaaa:bbbb"),
            patch("subprocess.run", side_effect=AssertionError("unexpected subprocess")),
            contextlib.redirect_stdout(io.StringIO()),
        ]:
            item.__enter__()
            self.addCleanup(item.__exit__, None, None, None)

    def write(self, path, data, expected):
        self.assertEqual(self.fs.get(path), expected)
        self.fs[path] = data

    def remove(self, path, expected):
        self.assertEqual(self.fs.pop(path), expected)

    def test_preview(self):
        tool.install(MODEL, SIZES, True)
        self.assertFalse(self.fs)

    def test_cancel(self):
        with patch("builtins.input", return_value="no"), self.assertRaises(ValueError):
            tool.install(MODEL, SIZES, False)
        self.assertFalse(self.fs)

    def test_restore_with_and_without_original(self):
        for original in ({}, {self.dest: plistlib.dumps({"Custom": True})}):
            self.fs = original.copy()
            tool.install(MODEL, SIZES, False)
            self.assertIn(self.backup, self.fs)
            tool.restore(MODEL)
            self.assertEqual(self.fs, original)

    def test_refuse_external_edits(self):
        tool.install(MODEL, SIZES, False)
        self.fs[self.dest] = b"other"
        with self.assertRaises(ValueError):
            tool.restore(MODEL)
        self.assertEqual(self.fs[self.dest], b"other")
        self.assertIn(self.backup, self.fs)


if __name__ == "__main__":
    unittest.main()
