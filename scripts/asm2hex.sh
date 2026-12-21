#!/bin/sh
# asm2hex.sh prog.s  ->  prog.hex (one 32-bit word per line, like a RARS dump)
# Needs a RISC-V GNU assembler (riscv64-unknown-elf-as / -ld / -objcopy).
set -e
src="$1"; base="${src%.s}"
riscv64-unknown-elf-as -march=rv32i -mabi=ilp32 -o "$base.o" "$src"
riscv64-unknown-elf-ld -m elf32lriscv -Ttext=0x00400000 -e 0x00400000 -o "$base.elf" "$base.o"
riscv64-unknown-elf-objcopy -O binary -j .text "$base.elf" "$base.bin"
od -An -v -tx4 -w4 "$base.bin" | tr -d ' ' > "$base.hex"
rm -f "$base.o" "$base.elf" "$base.bin"
echo "wrote $base.hex"
