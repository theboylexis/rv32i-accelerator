#!/usr/bin/env python3
"""gen_random.py - random ALU + memory test programs for the core.

Writes a .s file of random register-register, register-immediate and
load/store instructions, ending in ecall. Assemble it, run it on the ISS
for the expected values, then run it on the RTL and compare.

    python3 scripts/gen_random.py 1 sw/tests/rand1.s     # seed 1
"""
import random
import sys

R_OPS = ["add", "sub", "sll", "slt", "sltu", "xor", "srl", "sra", "or", "and"]
I_OPS = ["addi", "slti", "sltiu", "xori", "ori", "andi"]
SH_OPS = ["slli", "srli", "srai"]
LOADS = ["lb", "lh", "lw", "lbu", "lhu"]
STORES = ["sb", "sh", "sw"]


def main():
    seed, out = int(sys.argv[1]), sys.argv[2]
    rng = random.Random(seed)
    regs = lambda: f"x{rng.randint(1, 30)}"   # x31 holds the data base
    lines = ["        lui x31, 0x10010"]
    for r in range(1, 31):                     # random starting values
        lines.append(f"        li x{r}, {rng.randint(-2**31, 2**31 - 1)}")
    label = 0
    for _ in range(300):
        kind = rng.random()
        if kind < 0.06:                         # forward branch over 1-3 instructions
            br = rng.choice(["beq", "bne", "blt", "bge", "bltu", "bgeu"])
            skip = rng.randint(1, 3)
            lines.append(f"        {br} {regs()}, {regs()}, L{label}")
            for _ in range(skip):
                lines.append(f"        add {regs()}, {regs()}, {regs()}")
            lines.append(f"L{label}:")
            label += 1
        elif kind < 0.08:                       # jal forward, link in a random register
            lines.append(f"        jal {regs()}, L{label}")
            lines.append(f"        addi {regs()}, {regs()}, 1")
            lines.append(f"L{label}:")
            label += 1
        elif kind < 0.4:
            lines.append(f"        {rng.choice(R_OPS)} {regs()}, {regs()}, {regs()}")
        elif kind < 0.65:
            lines.append(f"        {rng.choice(I_OPS)} {regs()}, {regs()}, {rng.randint(-2048, 2047)}")
        elif kind < 0.75:
            lines.append(f"        {rng.choice(SH_OPS)} {regs()}, {regs()}, {rng.randint(0, 31)}")
        elif kind < 0.85:
            op = rng.choice(STORES)
            align = {"sb": 1, "sh": 2, "sw": 4}[op]
            lines.append(f"        {op} {regs()}, {rng.randrange(0, 256, align)}(x31)")
        else:
            op = rng.choice(LOADS)
            align = {"lb": 1, "lbu": 1, "lh": 2, "lhu": 2, "lw": 4}[op]
            lines.append(f"        {op} {regs()}, {rng.randrange(0, 256, align)}(x31)")
    lines.append("        ecall")
    open(out, "w").write("\n".join(lines) + "\n")
    print(f"wrote {out}")


if __name__ == "__main__":
    main()
