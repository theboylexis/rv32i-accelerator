        addi x1, x0, 5
        addi x2, x0, 12
        add  x3, x1, x2      # 17
        sub  x4, x2, x1      # 7
        and  x5, x1, x2      # 4
        or   x6, x1, x2      # 13
        xor  x7, x1, x2      # 9
        slli x8, x1, 2       # 20
        slt  x9, x1, x2      # 1
        addi x10, x0, -3     # 0xFFFFFFFD
        srai x11, x10, 1     # -2 (0xFFFFFFFE)
        srli x12, x10, 28    # 15
end:    jal  x0, end
