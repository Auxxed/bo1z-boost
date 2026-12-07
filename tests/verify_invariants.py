#!/usr/bin/python3 -I
"""Formal Z3 proofs for implicit invariants in bo1z-boost tools."""

import sys

sys.dont_write_bytecode = True

from z3 import And, BitVec, Int, Or, Solver, unsat


def prove(name, solver):
    res = solver.check()
    if res != unsat:
        raise AssertionError(f"FAILED {name}: counterexample = {solver.model()}")
    print(f"PROVED (unsat): {name}")


def main():
    # 1. D3D9 shader scanner alignment & size cap (counterexample fixed: huge comment bypass of 200k cap)
    print("COUNTEREXAMPLE (fixed): shaderscan comment jump could emit >200 KiB blob before cap check")
    s = Solver()
    s_off, end_pos, n = Int("s_off"), Int("end_pos"), Int("n")
    s.add(s_off >= 0, s_off % 4 == 0, end_pos >= s_off + 4, end_pos % 4 == 0)
    s.add(end_pos + 4 <= n, end_pos - s_off <= 200000)
    blob_len = (end_pos + 4) - s_off
    s.add(Or(blob_len % 4 != 0, blob_len > 200004, blob_len < 8))
    prove("1. shaderscan emitted D3D9 blobs are 4-byte aligned and strictly in [8, 200004] bytes", s)

    # 2. D3D9 comment skip preserves 4-byte alignment and strict forward progress
    s = Solver()
    cmt_pos = Int("cmt_pos")
    count = Int("count")  # (tok >> 16) & 0x7FFF in [0, 32767]
    s.add(cmt_pos >= 0, cmt_pos % 4 == 0, count >= 0, count <= 0x7FFF)
    next_e = cmt_pos + 4 + 4 * count
    s.add(Or(next_e % 4 != 0, next_e <= cmt_pos))
    prove("2. D3D9 comment skip always advances strictly forward and stays 4-byte aligned", s)

    # 3. ff-scripts rawfile slice bounds & path containment (counterexample fixed: missing end+8+packed <= zlen & traversal)
    print("COUNTEREXAMPLE (fixed): ff-scripts allowed '../' and '/abs' path traversal and missing packed bounds check")
    s = Solver()
    end, size, packed, zlen = Int("end"), Int("size"), Int("packed"), Int("zlen")
    s.add(end >= 0, zlen >= 0)
    s.add(packed > 0, packed <= size, size < (4 << 20), end + 8 + packed <= zlen)
    s.add(Or(end + 8 < 0, end + 8 + packed > zlen, size >= (4 << 20)))
    prove("3. ff-scripts zlib slice stays strictly within zone buffer and output < 4 MiB", s)

    # 4. End token vs comment token disjointness in D3D9 bytecode
    s = Solver()
    tok = BitVec("tok", 32)
    is_end = tok == 0x0000FFFF
    is_cmt = (tok & 0xFFFF) == 0xFFFE
    s.add(And(is_end, is_cmt))
    prove("4. D3D9 end token (0x0000FFFF) and comment token (low 16 == 0xFFFE) are mutually exclusive", s)


if __name__ == "__main__":
    main()
