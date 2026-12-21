        lui  x5, 0x10010     # data base address (RARS default)
        addi x6, x0, 100
        sw   x6, 0(x5)
        addi x7, x0, -1
        sw   x7, 4(x5)
        lw   x8, 0(x5)       # 100
        lb   x9, 4(x5)       # -1   (sign-extended)
        lbu  x10, 4(x5)      # 255  (zero-extended)
        sb   x6, 8(x5)
        lw   x12, 8(x5)      # 100
end:    jal  x0, end
