#!/bin/sh
# build_riscv_tests.sh <path-to-riscv-tests>
# Builds the rv32ui tests with the minimal environment in sw/riscv-tests/env
# into sw/riscv-tests/hex/<test>.hex (code) and <test>_data.hex (data).
# Needs a host C preprocessor (cpp) and a RISC-V GNU assembler/linker.
set -e
RT="$1"; OUT=sw/riscv-tests/hex; ENV=sw/riscv-tests/env
SKIP="fence_i ma_data"          # self-modifying code / misaligned access: not supported
mkdir -p "$OUT"
for src in "$RT"/isa/rv32ui/*.S; do
    t=$(basename "$src" .S)
    case " $SKIP " in *" $t "*) continue;; esac
    cpp -P -D__riscv_xlen=32 -I "$ENV" -I "$RT/isa/macros/scalar" "$src" > /tmp/$t.s
    riscv64-unknown-elf-as -march=rv32i -mabi=ilp32 -o /tmp/$t.o /tmp/$t.s
    riscv64-unknown-elf-ld -m elf32lriscv -Ttext=0x00400000 -Tdata=0x10010000 -e _start -o /tmp/$t.elf /tmp/$t.o
    riscv64-unknown-elf-objcopy -O binary -j .text /tmp/$t.elf /tmp/$t.text.bin
    riscv64-unknown-elf-objcopy -O binary -j .data /tmp/$t.elf /tmp/$t.data.bin
    od -An -v -tx4 -w4 /tmp/$t.text.bin | tr -d ' ' > "$OUT/$t.hex"
    od -An -v -tx4 -w4 /tmp/$t.data.bin | tr -d ' ' > "$OUT/${t}_data.hex"
    [ -s "$OUT/${t}_data.hex" ] || echo 00000000 > "$OUT/${t}_data.hex"
    echo "built $t"
done
printf '@03 00000001\n' > "$OUT/pass.exp"
