#!/usr/bin/env python3
"""Extract GSC/CSC (and other rawfile) text from a BO1 fastfile: ff-scripts.py <file.ff> <out dir>.

BO1 PC .ff = 'IWffu100' + u32 version + zlib(zone); the site's repacked big zones are 'IWffr100' (zone stored raw).
A rawfile in the zone is its name, NUL, u32 uncompressed size, u32 compressed size, then zlib data.
For reading stock scripts while writing remixes (ref/, not shipped).
"""

import pathlib
import re
import struct
import sys
import zlib

_RAWFILE_RE = re.compile(rb"([A-Za-z0-9_/\\.-]+\.(?:gsc|csc|gsh|csh|cfg|str|vision|txt|csv|atr))\x00")
_U32_PAIR = struct.Struct("<II")
_MAX_RAWFILE = 4 << 20


def safe_relpath(raw_name):
    """Normalize a rawfile path and reject absolute paths or parent-directory traversal."""
    parts = [p for p in raw_name.replace("\\", "/").split("/") if p not in ("", ".")]
    if not parts or raw_name.startswith(("/", "\\")) or ".." in parts:
        return None
    return pathlib.PurePosixPath(*parts)


def extract_scripts(blob, out_dir):
    if blob[:8] not in (b"IWffu100", b"IWffr100"):
        raise ValueError("not a BO1 PC fastfile")
    zone = zlib.decompressobj().decompress(blob[12:]) if blob[:8] == b"IWffu100" else blob
    mv = memoryview(zone)
    zlen = len(zone)
    out = pathlib.Path(out_dir).resolve()
    count = 0
    for m in _RAWFILE_RE.finditer(zone):
        end = m.end()
        if end + 8 > zlen:
            continue
        size, packed = _U32_PAIR.unpack_from(zone, end)
        if not (0 < packed <= size < _MAX_RAWFILE) or end + 8 + packed > zlen:
            continue
        rel = safe_relpath(m.group(1).decode("ascii", "replace"))
        if rel is None:
            continue
        try:
            d = zlib.decompressobj()
            text = d.decompress(mv[end + 8:end + 8 + packed], size + 1)
            if not d.eof:
                continue
        except zlib.error:
            continue
        if len(text) != size:
            continue
        dest = (out / rel).resolve()
        try:
            dest.relative_to(out)
        except ValueError:
            continue
        dest.parent.mkdir(parents=True, exist_ok=True)
        dest.write_bytes(text.rstrip(b"\x00"))
        count += 1
    return count


def main(argv):
    src, out = argv[1], pathlib.Path(argv[2])
    blob = pathlib.Path(src).read_bytes()
    count = extract_scripts(blob, out)
    print(f"{src}: {count} files -> {out}")


if __name__ == "__main__":
    main(sys.argv)
