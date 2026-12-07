#!/usr/bin/env python3
"""Scan a BO1 PC fastfile for D3D9 SM2/3 shader bytecode blobs and match against pack keys."""

import hashlib
import re
import struct
import sys
import zlib

_KEY_RE = re.compile(rb"[0-9a-f]{64}")
_U32 = struct.Struct("<I")
_MAX_SHADER_BYTES = 200000


def ff_data(path):
    with open(path, "rb") as f:
        b = f.read()
    assert b[:8] == b"IWffu100"
    return zlib.decompressobj().decompress(b[12:])


def _find_aligned(data, needle, start, stop):
    pos = data.find(needle, start, stop)
    while pos != -1 and (pos & 3):
        pos = data.find(needle, pos + 1, stop)
    return pos


def _header_offsets(data):
    """Yield 4-byte aligned offsets of D3D9 SM2/3 shader version tokens in ascending order."""
    n = len(data)
    p_vs = data.find(b"\xfe\xff", 2)
    p_ps = data.find(b"\xff\xff", 2)
    while p_vs != -1 or p_ps != -1:
        if p_vs != -1 and (p_ps == -1 or p_vs < p_ps):
            p = p_vs
            p_vs = data.find(b"\xfe\xff", p + 1)
        else:
            p = p_ps
            p_ps = data.find(b"\xff\xff", p + 1)
        if (p & 3) == 2 and data[p - 2] <= 3 and 2 <= data[p - 1] <= 3:
            yield p - 2


def shaders(data):
    """D3D9 SM2/3 bytecode blobs: version token FFFE/FFFF xx yy ... end token 0000FFFF."""
    out = []
    n = len(data)
    for s in _header_offsets(data):
        e = s + 4
        limit = min(n, s + _MAX_SHADER_BYTES + 4)
        while e + 4 <= limit:
            end_pos = _find_aligned(data, b"\xff\xff\x00\x00", e, limit)
            cmt_stop = end_pos if end_pos != -1 else limit
            cmt_pos = _find_aligned(data, b"\xfe\xff", e, cmt_stop)
            if cmt_pos != -1:
                tok = _U32.unpack_from(data, cmt_pos)[0]
                e = cmt_pos + 4 + 4 * ((tok >> 16) & 0x7FFF)
                continue
            if end_pos != -1 and end_pos - s <= _MAX_SHADER_BYTES:
                out.append(data[s:end_pos + 4])
            break
    return out


def pack_keys(path):
    with open(path, "rb") as f:
        d = f.read(0x80178)
    return {m.group(0).decode("ascii") for m in _KEY_RE.finditer(d)}


if __name__ == "__main__":
    keys = set()
    for p in sys.argv[2:]:
        keys |= pack_keys(p)
    sh = {hashlib.sha256(s).hexdigest(): s for s in shaders(ff_data(sys.argv[1]))}
    hit = sum(h in keys for h in sh)
    print(f"{sys.argv[1]}: {len(sh)} unique shaders, {hit} in pack(s) ({len(keys)} keys)")
