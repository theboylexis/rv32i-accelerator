// riscv_test.h - minimal test environment for running the official
// riscv-tests (rv32ui, "p" style) on this core without CSRs or an OS.
//   * code starts at _start (linked at 0x00400000, like RARS)
//   * data is linked at 0x10010000 and preloaded into data memory
//   * pass: gp (x3) = 1, then ecall;  fail: gp = (test_number << 1) | 1, then ecall
#ifndef _ENV_MINIMAL_H
#define _ENV_MINIMAL_H

#define RVTEST_RV32U .macro init; .endm
#define RVTEST_RV64U RVTEST_RV32U
#define TESTNUM gp

#define RVTEST_CODE_BEGIN  .text; .globl _start; _start: init;
#define RVTEST_CODE_END    unimp

#define RVTEST_PASS  fence; li TESTNUM, 1; li a7, 93; li a0, 0; ecall
#define RVTEST_FAIL  fence; 1: beqz TESTNUM, 1b; sll TESTNUM, TESTNUM, 1; \
                     or TESTNUM, TESTNUM, 1; li a7, 93; addi a0, TESTNUM, 0; ecall

#define EXTRA_DATA
#define RVTEST_DATA_BEGIN  .data; .align 4; .global begin_signature; begin_signature:
#define RVTEST_DATA_END    .align 4; .global end_signature; end_signature:

#endif
