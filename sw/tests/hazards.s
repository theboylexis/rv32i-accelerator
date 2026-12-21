# hazards.s - targeted pipeline hazard cases (results checked by scripts/iss.py)
        lui  x31, 0x10010
        addi x1, x0, 10
        add  x2, x1, x1        # EX/MEM -> EX forward (x1 from previous instr)
        add  x3, x1, x2        # both operands forwarded (MEM and EX/MEM)
        add  x4, x3, x1        # forward from MEM/WB
        sw   x4, 0(x31)        # store data forwarded
        lw   x5, 0(x31)        # load ...
        add  x6, x5, x5        # ... load-use: 1-cycle stall
        lw   x7, 0(x31)
        sw   x7, 4(x31)        # load -> store data (stall)
        lw   x8, 4(x31)
        beq  x8, x4, ok1       # branch on a just-loaded value
        addi x9, x0, -1        # must be skipped
ok1:    addi x9, x0, 1
        auipc x10, 0
        addi x10, x10, 16      # x10 = address of 'tgt'
        jalr x11, x10, 0       # jalr on a forwarded register
        addi x12, x0, -1       # flushed
        addi x12, x0, -1       # flushed
tgt:    addi x12, x0, 7
        addi x13, x0, 0
        addi x14, x0, 5
loop:   addi x13, x13, 1       # backward branch, taken 4 times
        bne  x13, x14, loop
        add  x0, x13, x13      # writes to x0 must be ignored
        add  x15, x0, x13      # x15 = 5 (x0 still 0, no forwarding from x0)
        ecall
        addi x16, x0, -1       # must never execute
