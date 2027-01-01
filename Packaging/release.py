"""Validate a tag and prepare the Homebrew/README update for a verified DMG."""
import argparse
import hashlib
from pathlib import Path
import plistlib
import re

VERSION = r"(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)"
ROOT = Path(__file__).resolve().parents[1]


def version_tuple(version):
    if not re.fullmatch(VERSION, version):
        raise ValueError(f"Expected a release version X.Y.Z, got {version!r}")
    return tuple(map(int, version.split(".")))


def check_tag(tag, plist):
    version = plistlib.loads(plist)["CFBundleShortVersionString"]
    version_tuple(version)
    if tag != "v" + version:
        raise ValueError(f"Tag must match Info.plist (expected v{version})")
    return version


def updated_cask(text, version, digest):
    old = re.findall(r'^  version "([^"]+)"$', text, re.M)
    hashes = re.findall(r'^  sha256 "([a-f0-9]{64})"$', text, re.M)
    if len(old) != 1 or len(hashes) != 1 or not re.fullmatch("[a-f0-9]{64}", digest):
        raise ValueError("Expected one version and one SHA-256")
    if version_tuple(version) < version_tuple(old[0]):
        raise ValueError("Refusing to publish an older version")
    if version == old[0] and digest != hashes[0]:
        raise ValueError("Refusing to replace a published checksum")
    return text.replace(f'  version "{old[0]}"', f'  version "{version}"').replace(hashes[0], digest)


def updated_readme(text, version):
    version_tuple(version)
    result, links = re.subn(
        rf'/releases/download/v{VERSION}/ScreenHiDPI-{VERSION}-universal.dmg',
        f'/releases/download/v{version}/ScreenHiDPI-{version}-universal.dmg', text)
    if links != 1:
        raise ValueError("Expected a single versioned download link")
    result = re.sub(rf'/releases/tag/v{VERSION}', f'/releases/tag/v{version}', result)
    result = re.sub(rf'ScreenHiDPI v{VERSION}', f'ScreenHiDPI v{version}', result)
    return re.sub(rf'ScreenHiDPI-{VERSION}-universal\.dmg\.sha256',
                  f'ScreenHiDPI-{version}-universal.dmg.sha256', result)


def checksum(dmg):
    sha = hashlib.sha256(dmg.read_bytes()).hexdigest()
    if Path(str(dmg) + ".sha256").read_text().strip() != f"{sha}  {dmg.name}":
        raise ValueError("DMG checksum or filename mismatch")
    return sha


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("tag")
    parser.add_argument("--prepare", type=Path, help="Directory containing a DMG and checksum")
    args = parser.parse_args()
    version = check_tag(args.tag, (ROOT / "Sources/Info.plist").read_bytes())
    if args.prepare:
        sha = checksum(args.prepare / f"ScreenHiDPI-{version}-universal.dmg")
        cask = ROOT / "Casks/screenhidpi.rb"
        changes = {cask: updated_cask(cask.read_text(), version, sha)}
        for path in (ROOT / "README.md", ROOT / "README.en.md"):
            changes[path] = updated_readme(path.read_text(), version)
        for path, data in changes.items():
            path.write_text(data)
    print(version)


if __name__ == "__main__":
    main()
