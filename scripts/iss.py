#!/usr/bin/env python3
"""iss.py - tiny RV32I instruction-set simulator used as a golden model.

Runs a .hex program (one word per line, text at 0x00400000, data at
0x10010000, same map as RARS and the RTL) until ecall/ebreak or a jump to
itself, then writes the final registers as a .exp file the testbench reads.

    python3 scripts/iss.py sw/tests/test_all.hex            # print registers
    python3 scripts/iss.py sw/tests/test_all.hex --exp out.exp
"""
import sys

TEXT_BASE = 0x0040_0000
DATA_BASE = 0x1001_0000
MASK = 0xFFFF_FFFF


def sx(v, bits):
    """sign-extend the low `bits` of v"""
    v &= (1 << bits) - 1
    return v - (1 << bits) if v >> (bits - 1) else v


def s32(v):
    return sx(v, 32)


def run(words, max_steps=100_000):
    x = [0] * 32
    mem = {}                                   # byte address -> byte (data only)
    pc = TEXT_BASE

    def load(addr, n, signed):
        v = sum(mem.get(addr + i, 0) << (8 * i) for i in range(n))
        return sx(v, 8 * n) & MASK if signed else v

    def store(addr, n, v):
        for i in range(n):
            mem[addr + i] = (v >> (8 * i)) & 0xFF

    for step in range(max_steps):
        ins = words[(pc - TEXT_BASE) >> 2]
        op = ins & 0x7F
        rd = (ins >> 7) & 31
        f3 = (ins >> 12) & 7
        rs1 = (ins >> 15) & 31
        rs2 = (ins >> 20) & 31
        f7 = ins >> 25
        a, b = x[rs1], x[rs2]
        i_imm = sx(ins >> 20, 12)
        s_imm = sx(((ins >> 25) << 5) | ((ins >> 7) & 31), 12)
        b_imm = sx((((ins >> 31) & 1) << 12) | (((ins >> 7) & 1) << 11) |
                   (((ins >> 25) & 0x3F) << 5) | (((ins >> 8) & 0xF) << 1), 13)
        u_imm = ins & 0xFFFFF000
        j_imm = sx((((ins >> 31) & 1) << 20) | (((ins >> 12) & 0xFF) << 12) |
                   (((ins >> 20) & 1) << 11) | (((ins >> 21) & 0x3FF) << 1), 21)
        nxt = (pc + 4) & MASK
        res = None

        def alu(f3, f7b5, a, b, is_r):
            sh = b & 31
            if f3 == 0: return (a - b if (is_r and f7b5) else a + b) & MASK
            if f3 == 1: return (a << sh) & MASK
            if f3 == 2: return int(s32(a) < s32(b))
            if f3 == 3: return int(a < b)
            if f3 == 4: return a ^ b
            if f3 == 5: return (s32(a) >> sh) & MASK if f7b5 else a >> sh
            if f3 == 6: return a | b
            return a & b

        if op == 0x33:   res = alu(f3, (f7 >> 5) & 1, a, b, True)
        elif op == 0x13: res = alu(f3, (f7 >> 5) & 1 if f3 == 5 else 0, a, i_imm & MASK, False)
        elif op == 0x37: res = u_imm
        elif op == 0x17: res = (pc + u_imm) & MASK
        elif op == 0x6F: res, nxt = nxt, (pc + j_imm) & MASK
        elif op == 0x67: res, nxt = nxt, ((a + i_imm) & MASK) & ~1
        elif op == 0x63:
            take = {0: a == b, 1: a != b, 4: s32(a) < s32(b), 5: s32(a) >= s32(b),
                    6: a < b, 7: a >= b}[f3]
            if take: nxt = (pc + b_imm) & MASK
        elif op == 0x03:
            addr = (a + i_imm) & MASK
            res = {0: lambda: load(addr, 1, True), 1: lambda: load(addr, 2, True),
                   2: lambda: load(addr, 4, False), 4: lambda: load(addr, 1, False),
                   5: lambda: load(addr, 2, False)}[f3]()
        elif op == 0x23:
            store((a + s_imm) & MASK, {0: 1, 1: 2, 2: 4}[f3], b)
        elif op == 0x0F:
            pass                                 # fence: no-op
        elif op == 0x73:
            return x, step                       # ecall / ebreak: stop
        else:
            raise ValueError(f"illegal instruction 0x{ins:08x} at 0x{pc:08x}")

        if res is not None and rd:
            x[rd] = res & MASK
        if nxt == pc:
            return x, step + 1                   # jump to self: finished
        pc = nxt
    raise RuntimeError("did not finish")


def main():
    words = [int(l, 16) for l in open(sys.argv[1]) if l.strip()]
    x, steps = run(words)
    if "--exp" in sys.argv:
        out = sys.argv[sys.argv.index("--exp") + 1]
        with open(out, "w") as f:
            for i in range(1, 32):
                f.write(f"@{i:02x} {x[i]:08x}\n")
        print(f"wrote {out} ({steps} instructions)")
    else:
        for i in range(32):
            print(f"x{i:<2} = 0x{x[i]:08x} ({s32(x[i])})")


if __name__ == "__main__":
    main()
