# test_all.s - exercises every RV32I base instruction at least once.
# Results land in registers; scripts/iss.py produces the expected values.
# Ends with ecall.

        # ---- U-type ----
        lui   x1, 0x12345          # x1 = 0x12345000
        auipc x2, 0x1              # x2 = pc + 0x1000
        # ---- I-type ALU ----
        addi  x3, x0, -7           # x3 = -7
        slti  x4, x3, 0            # 1
        sltiu x5, x3, 5            # 0 (big unsigned)
        xori  x6, x3, 0x0ff
        ori   x7, x3, 0x100
        andi  x8, x3, 0x0f0
        slli  x9, x3, 4
        srli  x10, x3, 28          # 0xf
        srai  x11, x3, 1           # -4
        # ---- R-type ----
        addi  x12, x0, 9
        add   x13, x3, x12         # 2
        sub   x14, x3, x12         # -16
        sll   x15, x12, x12        # 9 << 9
        slt   x16, x3, x12         # 1
        sltu  x17, x3, x12         # 0
        xor   x18, x3, x12
        srl   x19, x3, x12
        sra   x20, x3, x12
        or    x21, x3, x12
        and   x22, x3, x12
        # ---- loads / stores ----
        lui   x23, 0x10010         # data base
        sw    x1, 0(x23)
        sh    x3, 4(x23)           # store low half of -7 = 0xfff9
        sb    x12, 7(x23)          # byte 7 = 9
        lw    x24, 0(x23)
        lh    x25, 4(x23)          # -7
        lhu   x26, 4(x23)          # 0xfff9
        lb    x27, 7(x23)          # 9
        lbu   x28, 4(x23)          # 0xf9
        # ---- branches: each one, taken path counts in x29 ----
        addi  x29, x0, 0
        beq   x12, x12, b1
        addi  x29, x29, 100        # skipped if beq works
b1:     addi  x29, x29, 1
        bne   x3, x12, b2
        addi  x29, x29, 100
b2:     addi  x29, x29, 1
        blt   x3, x12, b3          # -7 < 9 signed
        addi  x29, x29, 100
b3:     addi  x29, x29, 1
        bge   x12, x3, b4
        addi  x29, x29, 100
b4:     addi  x29, x29, 1
        bltu  x12, x3, b5          # 9 < 0xfffffff9 unsigned
        addi  x29, x29, 100
b5:     addi  x29, x29, 1
        bgeu  x3, x12, b6
        addi  x29, x29, 100
b6:     addi  x29, x29, 1          # x29 = 6 if all branches work
        # not-taken cases
        beq   x3, x12, bad
        bge   x3, x12, bad
        bltu  x3, x12, bad
        # ---- jumps ----
        jal   x30, func            # x30 = return address
        addi  x31, x31, 1          # runs after return: x31 = 43
        fence
        ecall
func:   addi  x31, x0, 42
        jalr  x0, x30, 0
bad:    addi  x29, x0, -1
        ecall
