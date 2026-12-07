#!/usr/bin/python3 -I
import importlib.util
import pathlib
import random
import struct
import sys
import time
import zlib

sys.dont_write_bytecode = True

ROOT = pathlib.Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("shaderscan", ROOT / "tools" / "shaderscan.py")
shaderscan = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(shaderscan)


def make_synthetic_zone():
    """Realistic 4 MiB zone buffer containing 80 valid D3D9 SM2/3 shaders (with comments)
    and 30 false-positive version headers (no end token within 200 KiB)."""
    rng = random.Random(42)
    buf = bytearray(4 * 1024 * 1024)
    # Fill with pseudo-random dwords avoiding accidental 0x0000FFFF
    for i in range(0, len(buf), 4):
        struct.pack_into("<I", buf, i, (i * 2654435761) & 0xFFFF0000 | 0x00001234)
    pos = 1024
    for i in range(80):
        # Valid SM3 pixel shader header: 0xFFFF0300 (bytes: 00 03 ff ff)
        struct.pack_into("<I", buf, pos, 0xFFFF0300 if i % 2 == 0 else 0xFFFE0300)
        p = pos + 4
        # Add a comment token of 20 dwords containing a decoy end token 0x0000FFFF
        struct.pack_into("<I", buf, p, (20 << 16) | 0xFFFE)
        struct.pack_into("<I", buf, p + 12, 0x0000FFFF)  # decoy inside comment!
        p += 4 + 20 * 4
        # Body of 1200 instruction dwords
        p += 1200 * 4
        struct.pack_into("<I", buf, p, 0x0000FFFF)
        pos = p + 4096
    # Add 30 false-positive version headers near the end (unterminated -> scans up to 200 KiB)
    for i in range(30):
        fp = 1_500_000 + i * 64000
        struct.pack_into("<I", buf, fp, 0xFFFF0200)
    return bytes(buf)


def bench(name, fn, iters):
    for _ in range(min(2, iters)):
        fn()
    t0 = time.perf_counter()
    for _ in range(iters):
        fn()
    dt = (time.perf_counter() - t0) / iters
    print(f"{name:34s}: {dt*1e3:8.3f} ms/op")


def main():
    zone = make_synthetic_zone()
    res = shaderscan.shaders(zone)
    print(f"found {len(res)} shaders")
    bench("shaderscan.shaders(4 MiB zone)", lambda: shaderscan.shaders(zone), 10)


if __name__ == "__main__":
    main()
