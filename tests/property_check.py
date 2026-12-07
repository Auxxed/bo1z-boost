#!/usr/bin/python3 -I
"""Property-based tests for bo1z-boost tools (Hypothesis)."""

import importlib.util
import pathlib
import re
import struct
import sys
import tempfile
import zlib

sys.dont_write_bytecode = True

from hypothesis import given, settings, strategies as st

ROOT = pathlib.Path(__file__).resolve().parents[1]


def load(rel):
    spec = importlib.util.spec_from_file_location(rel.replace("/", "_").replace("-", "_"), ROOT / rel)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


shaderscan = load("tools/shaderscan.py")
ffscripts = load("tools/ff-scripts.py")


def naive_shaders_oracle(data):
    """Reference implementation matching D3D9 SM2/3 shader scan with exact 200 KiB cap."""
    out = []
    for m in re.finditer(rb"[\x00\x01\x02\x03][\x02\x03]\xfe\xff|[\x00\x01\x02\x03][\x02\x03]\xff\xff", data):
        s = m.start()
        if s % 4:
            continue
        e = s + 4
        while e + 4 <= len(data):
            if e - s > 200000:
                break
            tok = struct.unpack_from("<I", data, e)[0]
            if tok == 0x0000FFFF:
                out.append(data[s:e + 4])
                break
            if (tok & 0xFFFF) == 0xFFFE:
                e += 4 + 4 * ((tok >> 16) & 0x7FFF)
                continue
            e += 4
    return out


@settings(max_examples=120)
@given(
    dwords=st.lists(
        st.one_of(
            st.sampled_from([
                0xFFFF0300, 0xFFFE0300, 0xFFFF0201, 0x0000FFFF,
                0x0002FFFE, 0x0005FFFE, 0x0000FFFE, 0x00010002, 0xDEADBEEF,
            ]),
            st.integers(0, 0xFFFFFFFF),
        ),
        min_size=0,
        max_size=60,
    )
)
def test_shaderscan_matches_naive_oracle_including_comments(dwords):
    data = struct.pack(f"<{len(dwords)}I", *dwords)
    got = shaderscan.shaders(data)
    exp = naive_shaders_oracle(data)
    assert got == exp
    for blob in got:
        assert len(blob) <= 200004
        assert len(blob) % 4 == 0
        assert blob[-4:] == b"\xff\xff\x00\x00"


@settings(max_examples=100)
@given(
    name=st.one_of(
        st.sampled_from([
            "../../etc/passwd.txt", "/abs/path.gsc", "\\win\\abs.cfg",
            "maps/../../escape.gsc", "maps/a/b.gsc", "maps\\sub\\x.csc",
        ]),
        st.text(alphabet="abc/\\.012", min_size=1, max_size=24),
    )
)
def test_ffscripts_safe_relpath_blocks_traversal_and_abs_paths(name):
    rel = ffscripts.safe_relpath(name)
    if rel is not None:
        assert not rel.is_absolute()
        assert ".." not in rel.parts


def test_ffscripts_extract_roundtrip_and_traversal_blocked():
    with tempfile.TemporaryDirectory() as tmp:
        out = pathlib.Path(tmp) / "out"
        out.mkdir()
        good_payload = b"main() {\n    // bo1z remix script\n}\n" * 4
        good_packed = zlib.compress(good_payload)
        evil_payload = b"pwned payload repeated for compression " * 4
        evil_packed = zlib.compress(evil_payload)
        zone = (
            b"IWffr100\x00\x00\x00\x00"
            + b"maps/test.gsc\x00" + struct.pack("<II", len(good_payload), len(good_packed)) + good_packed
            + b"../escape.txt\x00" + struct.pack("<II", len(evil_payload), len(evil_packed)) + evil_packed
            + b"/tmp/abs.txt\x00" + struct.pack("<II", len(evil_payload), len(evil_packed)) + evil_packed
        )
        count = ffscripts.extract_scripts(zone, out)
        assert count == 1
        assert (out / "maps" / "test.gsc").read_bytes() == good_payload
        assert not (pathlib.Path(tmp) / "escape.txt").exists()


def main():
    test_shaderscan_matches_naive_oracle_including_comments()
    test_ffscripts_safe_relpath_blocks_traversal_and_abs_paths()
    test_ffscripts_extract_roundtrip_and_traversal_blocked()
    print("All 3 Hypothesis property suites passed!")


if __name__ == "__main__":
    main()
