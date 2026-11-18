#!/usr/bin/env python3
"""Extract GSC/CSC (and other rawfile) text from a BO1 fastfile: ff-scripts.py <file.ff> <out dir>.

BO1 PC .ff = 'IWffu100' + u32 version + zlib(zone); the site's repacked big zones are 'IWffr100' (zone stored raw). A rawfile in the zone is its name, NUL, u32 uncompressed size,
u32 compressed size, then zlib data. For reading stock scripts while writing remixes (ref/, not shipped)."""
import pathlib, re, struct, sys, zlib

src, out = sys.argv[1], pathlib.Path(sys.argv[2])
blob = open(src, 'rb').read()
assert blob[:8] in (b'IWffu100', b'IWffr100'), 'not a BO1 PC fastfile'
zone = zlib.decompressobj().decompress(blob[12:]) if blob[:8] == b'IWffu100' else blob
count = 0
for m in re.finditer(rb'([A-Za-z0-9_/\\.-]+\.(?:gsc|csc|gsh|csh|cfg|str|vision|txt|csv|atr))\x00', zone):
    end = m.end()
    if end + 8 > len(zone):
        continue
    size, packed = struct.unpack_from('<II', zone, end)
    if not (0 < packed <= size < 4 << 20):
        continue
    try:
        text = zlib.decompress(zone[end + 8:end + 8 + packed])
    except zlib.error:
        continue
    if len(text) != size:
        continue
    path = out / m.group(1).decode().replace('\\', '/')
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(text.rstrip(b'\x00'))
    count += 1
print(f'{src}: {count} files -> {out}')
