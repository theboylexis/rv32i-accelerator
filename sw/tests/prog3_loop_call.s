        addi x5, x0, 0       # sum = 0
        addi x6, x0, 1       # i = 1
        addi x7, x0, 11      # limit
loop:   add  x5, x5, x6      # sum += i
        addi x6, x6, 1       # i++
        blt  x6, x7, loop    # repeat while i < 11
        add  x10, x5, x0     # a0 = sum
        jal  x1, double      # call double(a0)
end:    jal  x0, end
double: add  x10, x10, x10   # a0 = a0 * 2
        add  x10, x10, x10
        jalr x0, x1, 0       # return