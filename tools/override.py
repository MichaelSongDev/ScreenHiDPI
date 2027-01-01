#!/usr/bin/env python3
"""Preview, install or undo additional macOS HiDPI modes for an external model."""
import argparse
import ctypes as ct
import hashlib
import os
from pathlib import Path
import plistlib
import re
import stat
import shlex
import struct
import subprocess
import sys
import tempfile

OVERRIDES = Path("/Library/Displays/Contents/Resources/Overrides")
BACKUPS = Path("/Library/Application Support/ScreenHiDPI")
SUDO = "/usr/bin/sudo"


def dimensions(value):
    if not re.fullmatch(r"[0-9]{3,4}x[0-9]{3,4}", value):
        raise ValueError("Use logical dimensions such as 1728x972.")
    w, h = map(int, value.split("x"))
    if min(w, h) < 320 or max(w, h) > 8192:
        raise ValueError("Each logical side must be 320–8192 points.")
    return w, h


def model_id(value):
    if not re.fullmatch(r"[0-9a-fA-F]{1,8}:[0-9a-fA-F]{1,8}", value):
        raise ValueError("Expected a hexadecimal vendor:product pair.")
    model = tuple(int(x, 16) for x in value.split(":"))
    if not all(model):
        raise ValueError("Missing hardware identifiers.")
    return model


def connected_model(target):
    # Query the user's WindowServer before asking for any privileged file copy.
    cg = ct.CDLL("/System/Library/Frameworks/CoreGraphics.framework/CoreGraphics")
    ids, n = (ct.c_uint32 * 64)(), ct.c_uint32()
    if cg.CGGetOnlineDisplayList(len(ids), ids, ct.byref(n)) or target not in ids[:n.value]:
        raise ValueError("Display not found. Check the display number in the 2× menu.")
    if (cg.CGDisplayIsBuiltin(target) or cg.CGDisplayIsInMirrorSet(target)
            or not cg.CGDisplayIsActive(target)):
        raise ValueError("Select an active external display in extended desktop mode.")

    def model(d):
        return (cg.CGDisplayVendorNumber(d) & 0xffffffff, cg.CGDisplayModelNumber(d) & 0xffffffff)

    pair = model(target)
    if not all(pair) or any(cg.CGDisplayIsBuiltin(d) and model(d) == pair for d in ids[:n.value]):
        raise ValueError("Unusable or ambiguous display identifiers.")
    return pair


def make_plist(before, model, resolutions):
    data = plistlib.loads(before) if before is not None else {}
    if not isinstance(data, dict):
        raise ValueError("Unexpected override format.")
    for key, value in zip(("DisplayVendorID", "DisplayProductID"), model):
        if data.setdefault(key, value) != value:
            raise ValueError("Existing override targets another model.")
    modes = data.setdefault("scale-resolutions", [])
    if not isinstance(modes, list) or any(not isinstance(item, bytes) for item in modes):
        raise ValueError("Unrecognized scale-resolutions. Leaving it untouched.")
    original_count = len(modes)
    for w, h in resolutions:
        # Use the panel's unrotated orientation. Width and height are backing pixels.
        for parts in [(w * 2, h * 2, 9, 0x200000), (w * 2, h * 2)]:
            encoded = struct.pack(">" + "I" * len(parts), *parts)
            if encoded not in modes:
                modes.append(encoded)
    if len(modes) == original_count:
        return before
    fmt = plistlib.FMT_BINARY if before and before.startswith(b"bplist") else plistlib.FMT_XML
    return plistlib.dumps(data, fmt=fmt)


def paths(model):
    vendor, product = model
    dest = OVERRIDES / f"DisplayVendorID-{vendor:x}" / f"DisplayProductID-{product:x}"
    return dest, BACKUPS / f"{vendor:x}-{product:x}.plist"


def validate_path(path, preview=False):
    # Only fixed names under system-owned directories are passed to sudo.
    for item in (*reversed(path.parents), path):
        try:
            meta = item.lstat()
        except FileNotFoundError:
            continue
        correct = stat.S_ISREG(meta.st_mode) if item == path else stat.S_ISDIR(meta.st_mode)
        if preview and item == path and correct and meta.st_uid == os.getuid():
            continue
        if not correct or meta.st_uid != 0 or meta.st_mode & stat.S_IWOTH:
            raise ValueError(f"Refusing unsafe path: {item}")


def read(path, preview=False):
    validate_path(path, preview)
    return path.read_bytes() if path.exists() else None


def write(path, payload, expected):
    if read(path) != expected:
        raise ValueError(f"File changed during operation: {path}")
    if not path.parent.exists():
        subprocess.run([SUDO, "/bin/mkdir", "-p", str(path.parent)], check=True)
    validate_path(path)
    with tempfile.NamedTemporaryFile() as tmp:
        tmp.write(payload)
        tmp.flush()
        subprocess.run([SUDO, "/usr/bin/install", "-S", "-o", "root", "-g", "wheel",
                        "-m", "0644", tmp.name, str(path)], check=True)
    if read(path) != payload:
        raise ValueError(f"Could not verify {path}")


def remove(path, expected):
    if expected is None or read(path) != expected:
        raise ValueError(f"Refusing to remove changed file: {path}")
    subprocess.run([SUDO, "/bin/rm", str(path)], check=True)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def install(model, resolutions, preview):
    dest, backup = paths(model)
    before = read(dest, preview=preview)
    after = make_plist(before, model, resolutions)
    token = "%x:%x" % model
    print(f"Model {token} (all units of this model)\n{dest}")
    for w, h in resolutions:
        print(f"  {w}x{h} points -> {2*w}x{2*h} backing pixels")
    if preview and before is not None and dest.stat().st_uid != 0:
        print("Existing file is not root-owned. Install will refuse to replace it.")
    if before == after:
        print("These records already exist. Nothing to change.")
        return
    if read(backup) is not None:
        raise ValueError("Backup exists. Restore it before installing another set.")
    print(f"Undo: python3 {shlex.quote(str(Path(__file__).resolve()))} restore {token}")
    if preview:
        print("Preview only. No changes made.")
        return
    if input(f"Type {token} to install: ").strip() != token:
        raise ValueError("Cancelled.")
    record = plistlib.dumps({"existed": before is not None, "original": before or b"",
                           "installed": digest(after)}, fmt=plistlib.FMT_BINARY)
    write(backup, record, None)
    write(dest, after, before)
    print("Installed. Reconnect or restart, then check the 2× menu.")


def restore(model):
    dest, backup = paths(model)
    record = read(backup)
    if record is None:
        raise ValueError("No ScreenHiDPI backup for this model.")
    data = plistlib.loads(record)
    before = data["original"] if data["existed"] else None
    current = read(dest)
    if current != before and (current is None or digest(current) != data["installed"]):
        raise ValueError("Override changed outside ScreenHiDPI. Left both files untouched.")
    token = "%x:%x" % model
    if input(f"Type {token} to restore {dest}: ").strip() != token:
        raise ValueError("Cancelled.")
    if current != before:
        if before is None:
            remove(dest, current)
        else:
            write(dest, before, current)
    if read(dest) != before:
        raise ValueError("Could not verify restoration. Backup retained.")
    remove(backup, record)
    print("Restored. Reconnect or restart.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="action", required=True)
    for name in ("plan", "install"):
        sub = commands.add_parser(name)
        sub.add_argument("display", type=int, help="External display number from make list")
        sub.add_argument("sizes", nargs="+", type=dimensions, help="Logical sizes before rotation")
    commands.add_parser("restore").add_argument("model", type=model_id)
    args = parser.parse_args()
    if args.action == "restore":
        restore(args.model)
    else:
        install(connected_model(args.display), args.sizes, args.action == "plan")


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, KeyError, EOFError, plistlib.InvalidFileException,
            subprocess.CalledProcessError) as error:
        sys.exit(f"Stopped: {error}")
