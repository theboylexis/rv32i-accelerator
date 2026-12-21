@echo off
REM run_tests.bat - compile the core and run every test program (Windows, Icarus Verilog)
iverilog -g2012 -o sim.vvp tb\tb_core.v rtl\pc_reg.v rtl\imem.v rtl\regfile.v rtl\immgen.v rtl\alu.v rtl\branch_unit.v rtl\control.v rtl\dmem.v rtl\rv32i_single_cycle.v
if errorlevel 1 exit /b 1
for %%p in (prog1_alu prog2_mem prog3_loop_call test_all) do (
    echo ==== %%p
    vvp -n sim.vvp +HEX=sw\tests\%%p.hex +EXP=sw\tests\%%p.exp | findstr /R "finished MISMATCH PASS FAIL"
)
