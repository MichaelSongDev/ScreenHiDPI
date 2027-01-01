import plistlib
from pathlib import Path
import tempfile
import unittest
from Packaging import release

SHA = 'a' * 64
CASK = f'  version "1.2.9"\n  sha256 "{SHA}"\n'


class Release(unittest.TestCase):
    def test_only_matching_release_tags(self):
        info = plistlib.dumps({"CFBundleShortVersionString": "1.2.3"})
        self.assertEqual(release.check_tag("v1.2.3", info), "1.2.3")
        for tag in ("1.2.3", "v1.2.30", "v1.2.3-beta", "v1.2.3/evil"):
            with self.assertRaises(ValueError):
                release.check_tag(tag, info)

    def test_cask_upgrade_and_replay(self):
        new = release.updated_cask(CASK, "1.2.10", 'b' * 64)
        self.assertIn('version "1.2.10"', new)
        self.assertIn('b' * 64, new)
        self.assertEqual(release.updated_cask(CASK, "1.2.9", SHA), CASK)
        for version, sha in [("1.2.8", SHA), ("1.2.9", 'c' * 64), ("2.0.0", "broken")]:
            with self.assertRaises(ValueError):
                release.updated_cask(CASK, version, sha)

    def test_both_guides(self):
        for lang in ("README.md", "README.en.md"):
            new = release.updated_readme((release.ROOT / lang).read_text(), "10.3.14")
            self.assertIn("/v10.3.14/ScreenHiDPI-10.3.14-universal.dmg", new)
            if lang == "README.md":
                self.assertIn("ScreenHiDPI-10.3.14-universal.dmg.sha256", new)

    def test_checksum(self):
        with tempfile.TemporaryDirectory() as folder:
            p = Path(folder) / "sample.dmg"
            p.write_bytes(b"abc")
            expected = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
            Path(str(p) + ".sha256").write_text(f"{expected}  sample.dmg\n")
            self.assertEqual(release.checksum(p), expected)
            p.write_bytes(b"changed")
            with self.assertRaises(ValueError):
                release.checksum(p)
