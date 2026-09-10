#!/usr/bin/env python3
"""List or extract files from a Godot 4 .pck (format v2/v3), such as SlayTheSpire2.pck or a mod's pack.

Useful for copying vanilla localization formats, checking exact res:// paths, or verifying what
your own .pck contains. Pure standard library; no Godot needed.

usage:
  python scripts/pck-extract.py <file.pck> --list [--filter REGEX]
  python scripts/pck-extract.py <file.pck> --extract OUT_DIR --filter REGEX

examples:
  python scripts/pck-extract.py "C:/Program Files (x86)/Steam/steamapps/common/Slay the Spire 2/SlayTheSpire2.pck" --list --filter "^localization/eng/"
  python scripts/pck-extract.py "<game>/SlayTheSpire2.pck" --extract ./vanilla --filter "^localization/eng/(cards|relics|potions|powers)\\.json$"

Note: PNGs inside a pack are stored as imported .ctex textures, not as the original PNG; use GDRE Tools
(https://github.com/GDRETools/gdsdecomp) when you need the images themselves.
"""
import argparse
import os
import re
import struct
import sys


def read_index(f):
    """Parse the pack header and return (godot_version, [(path, offset, size)])."""
    if f.read(4) != b"GDPC":
        raise SystemExit("not a Godot pack (bad magic)")
    fmt, major, minor, patch = struct.unpack("<iiii", f.read(16))
    flags = files_base = 0
    if fmt >= 2:
        flags, = struct.unpack("<I", f.read(4))
        files_base, = struct.unpack("<Q", f.read(8))
    dir_offset = 0
    if fmt >= 3:
        dir_offset, = struct.unpack("<Q", f.read(8))
    f.read(16 * 4)  # reserved
    if dir_offset:
        f.seek(dir_offset)
    if flags & 1:
        raise SystemExit("encrypted pack directory; cannot read")
    count, = struct.unpack("<i", f.read(4))
    entries = []
    for _ in range(count):
        path_len, = struct.unpack("<i", f.read(4))
        path = f.read(path_len).rstrip(b"\0").decode("utf-8", "replace")
        offset, size = struct.unpack("<QQ", f.read(16))
        f.read(16)  # md5
        if fmt >= 2:
            f.read(4)  # per-file flags
        entries.append((path.replace("res://", "", 1), offset + files_base, size))
    return f"{major}.{minor}.{patch} (format v{fmt})", entries


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("pck")
    parser.add_argument("--list", action="store_true", help="print matching paths with sizes")
    parser.add_argument("--extract", metavar="OUT_DIR", help="write matching files under OUT_DIR")
    parser.add_argument("--filter", default="", help="regex applied to the path without the res:// prefix")
    args = parser.parse_args()
    if not args.list and not args.extract:
        parser.error("choose --list or --extract")

    pattern = re.compile(args.filter) if args.filter else None
    with open(args.pck, "rb") as f:
        version, entries = read_index(f)
        matches = [e for e in entries if not pattern or pattern.search(e[0])]
        print(f"{args.pck}: godot {version}, {len(entries)} files, {len(matches)} matched", file=sys.stderr)
        for path, offset, size in matches:
            if args.list:
                print(f"{size:>10}  {path}")
            if args.extract:
                target = os.path.join(args.extract, path)
                # dirname is "" for a top-level entry; makedirs("") raises, so skip it
                if os.path.dirname(target):
                    os.makedirs(os.path.dirname(target), exist_ok=True)
                f.seek(offset)
                with open(target, "wb") as out:
                    out.write(f.read(size))
        if args.extract:
            print(f"extracted {len(matches)} file(s) to {args.extract}", file=sys.stderr)


if __name__ == "__main__":
    main()
